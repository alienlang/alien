/* AlienOS Capstone V2.1 Ring-0 KeystoreCap Broker & Encrypted AOSKBLK1 CoW (kkeystore.c). */
#include "kkeystore.h"
#include "kcapstone.h"
#include "ktpm.h"

extern volatile u32 permit_lock;
extern int cap_dom_is_live_slot(unsigned s);
extern int cap_find_live_slot_by_dom_id(u32 dom_id);

/* Ring-0 bounce & PQ scratch buffers (zeroed on exit; DMA-protected). */
u8 g_ks_req_buf[4096] __attribute__((aligned(4096)));
u8 g_ks_rsp_buf[4096] __attribute__((aligned(4096)));
u8 cap_pq_scratch[65536] __attribute__((aligned(4096)));

/* --- Freestanding Typed Alien-S Keystore & AOSK Leaf Prototypes (capstone_ks{,2}_leaves.aln) --- */
extern i64 ks_leaf_ct_eq(const u8 *a, i64 alen, const u8 *b, i64 blen);
extern i64 ks_leaf_is_zero(const u8 *a, i64 alen);
extern i64 ks_zero_range(u8 *buf, i64 blen, i64 off, i64 n);
extern i64 ks_leaf_anchor_wellformed(const u8 *a, i64 alen);
extern i64 ks_leaf_anchor_step(const u8 *cur, i64 clen, u8 *nxt, i64 nlen, i64 ka1, i64 a0);
extern i64 ks_leaf_seal_prep(const u8 *inb, i64 ilen, const u8 *pt, i64 ptlen, u8 *out, i64 olen);
extern i64 ks_leaf_unseal_prep(const u8 *sec, i64 slen, const u8 *uuid, i64 ulen, u8 *out, i64 olen);
extern i64 ks_leaf_parse_manifest(const u8 *pt, i64 plen, i64 exp_gen, i64 is_man2, u8 *man, i64 mlen);
extern i64 ks_leaf_serialize_man2(const u8 *man, i64 mlen, u8 *pt, i64 plen);
extern i64 ks_leaf_cap_tree(u8 *caps, i64 clen, i64 op, i64 a0, i64 a1, i64 a2);
extern i64 ks_leaf_r3_on_blk_write(const u8 *sec, i64 slen, const u8 *sha, i64 shlen, u8 *wr, i64 wlen);
extern i64 ks_leaf_check_preloaded_blk(const u8 *sm, i64 slen, const u8 *db_sec, i64 dlen, i64 s);
extern i64 ks_leaf_cap_auth(u8 *caps, i64 clen, i64 ks_cap, i64 cdom, i64 cgen);
extern i64 ks_leaf_cap_init_root(u8 *caps, i64 clen, i64 mask);
extern i64 ks_leaf_cap_mint_direct(u8 *caps, i64 clen, const u8 *req, i64 rlen, i64 pinfo, i64 tgt_gen);
extern i64 ks_leaf_cap_revoke_op(u8 *caps, i64 clen, i64 mode, i64 a0, i64 a1);
extern i64 ks_leaf_pack_sig_args(const u8 *ents, i64 elen, const u8 *hdr, i64 hlen, u8 *out, i64 olen);
extern i64 ks_leaf_tx_seal_record(u8 *tx, i64 tlen, const u8 *sec, i64 slen, const u8 *sha_lba, i64 shlen);
extern i64 ks_leaf_aead_prep(u8 *ws, i64 wlen, const u8 *key, i64 klen, const u8 *nonce, i64 nlen);
extern i64 ks_leaf_check_user_range(i64 va, i64 blen, i64 u_lo, i64 u_hi);
extern i64 ks_leaf_preload_hdr_ok(const u8 *sec, i64 slen, const u8 *hdr, i64 hlen, i64 slot_idx);
extern i64 ks_leaf_r3_state_op(u8 *st, i64 slen, i64 op, i64 a0, i64 a1);
extern i64 ks_leaf_stage_check_st(const u8 *st, i64 slen, const u8 *req, i64 rlen, i64 cdom, i64 cgen);
extern i64 ks_leaf_stage_verify_r3(u8 *st, i64 slen, const u8 *sb_pt, i64 plen, const u8 *hdr, i64 hlen);
extern i64 ks2_sys_step(u8 *ctx, i64 clen, u8 *st, i64 slen);
extern i64 ks2_preload_step(u8 *pctx, i64 plen, u8 *st, i64 slen);
#ifdef CAPSTONE_W1_TESTS
extern i64 ks_test_leaf_step(u8 *ctx, i64 clen, u8 *st, i64 slen, const u8 *caps, i64 caplen);
extern i64 ks_test_leaf_query(u8 *st, i64 slen, i64 op, i64 arg);
#endif
extern i64 ks_aead_init(u8 *ws, i64 wlen);
extern i64 ks_aead_eval_tag(u8 *ws, i64 wlen, const u8 *aad, i64 alen, const u8 *msg, i64 mlen);
extern i64 ks_aead_ctr_run(u8 *ws, i64 wlen, const u8 *src, i64 slen, u8 *dst, i64 dlen);
extern i64 ks_aead_open_verify(u8 *ws, i64 wlen, const u8 *aad, i64 alen, u8 *pt, i64 plen);

/* --- Little-endian & constant-time helpers --- */
static void ks_zero(void *p, u64 n) { if (n > 0) (void)ks_zero_range((u8 *)p, (i64)n, 0, (i64)n); }
static void ks_cpy(void *dst, const void *src, u64 n) { if (n > 0) memcpy(dst, src, (size_t)n); }
static int ks_ct_eq(const u8 *a, const u8 *b, u64 n) { return ks_leaf_ct_eq(a, (i64)n, b, (i64)n) == 1; }
static int ks_is_zero(const u8 *a, u64 n) { return ks_leaf_is_zero(a, (i64)n) == 1; }
static inline u16 ks_le16(const u8 *p) { u16 v; __builtin_memcpy(&v, p, 2); return v; }
static inline u32 ks_le32(const u8 *p) { u32 v; __builtin_memcpy(&v, p, 4); return v; }
static inline u64 ks_le64(const u8 *p) { u64 v; __builtin_memcpy(&v, p, 8); return v; }
static inline void ks_wr_le32(u8 *p, u32 v) { __builtin_memcpy(p, &v, 4); }

/* --- Constant-Time AES-256-GCM-SIV + POLYVAL via Freestanding Typed Alien-S Leaves --- */
static int ks_aead_run(const u8 key[32], const u8 nonce[12], const u8 *aad, u64 aad_len,
                       const u8 *src, u64 len, u8 *dst, u8 *tag, int is_open) {
    if (!key || !nonce || !tag || len > (1ULL << 36) || aad_len > (1ULL << 36)) return -1;
    if ((aad_len > 0 && !aad) || (len > 0 && (!src || !dst))) return -1;
    u8 ws[2048];
    if (ks_leaf_aead_prep(ws, sizeof ws, key, 32, nonce, 12) != 0) return -1;
    if (is_open) ks_cpy(ws + 48, tag, 16);
    const u8 *ap = aad_len ? aad : ws, *sp = len ? src : ws;
    u8 *dp = len ? dst : ws;
    if (ks_aead_init(ws, sizeof ws) != 0) { ks_zero(ws, sizeof ws); return -1; }
    if (is_open) {
        if (ks_aead_ctr_run(ws, sizeof ws, sp, (i64)len, dp, (i64)len) != 0) { ks_zero(ws, sizeof ws); return -1; }
        return (int)ks_aead_open_verify(ws, sizeof ws, ap, (i64)aad_len, dp, (i64)len);
    }
    int rc = (ks_aead_eval_tag(ws, sizeof ws, ap, (i64)aad_len, sp, (i64)len) == 0 &&
              ks_aead_ctr_run(ws, sizeof ws, sp, (i64)len, dp, (i64)len) == 0) ? 0 : -1;
    if (rc == 0) ks_cpy(tag, ws + 1008, 16);
    ks_zero(ws, sizeof ws);
    return rc;
}

int cap_aes256_gcm_siv_seal(const u8 key[32], const u8 nonce[12], const u8 *aad, u64 aad_len,
                            const u8 *pt, u64 pt_len, u8 *ct_out, u8 tag_out[16]) {
    return ks_aead_run(key, nonce, aad, aad_len, pt, pt_len, ct_out, tag_out, 0);
}

int cap_aes256_gcm_siv_open(const u8 key[32], const u8 nonce[12], const u8 *aad, u64 aad_len,
                            const u8 *ct, u64 ct_len, const u8 tag[16], u8 *pt_out) {
    return ks_aead_run(key, nonce, aad, aad_len, ct, ct_len, pt_out, (u8 *)tag, 1);
}

/* --- KeystoreCap Table & Unified Region-3 CoW State --- */
typedef struct {
    u64 boot_id;
    u32 owner_dom, owner_gen, slot_epoch, parent_slot, parent_epoch;
    u8  store_id[16];
    u32 op_mask, flags;
    u8  live, retired;
} KeystoreCapRecord;

#define CAP_R3_MANIFEST_SLOT_A 8208ULL
#define CAP_R3_MANIFEST_SLOT_B 8216ULL
#define AOSK_MANIFEST_BSEQ 0xFFFFFFu
static inline u64 aosk_manifest_disk_sec(u64 gen) {
    return (gen & 1ULL) ? CAP_R3_MANIFEST_SLOT_A : CAP_R3_MANIFEST_SLOT_B;
}

typedef struct {
    u64 seq_gen[256];
    u8  seq_lba[256];
    u32 seq_wctr[256];
    u8  seq_tag[256][16];
    u32 mirror_lba, _pad;
} AoskManifest;

typedef struct { u32 bseq, wctr; u8 tag[16], sha256[32]; } AoskTxSealRec;

typedef struct {
    u64 tx_seq, tx_token, tx_gen, owner_gen;
    u32 owner_dom, seal_open, next_wctr, limit_wctr, old_floor, seal_count;
    u64 sealed_mask[4];
    u8  sealed_lba[256];
    u32 sealed_wctr[256];
    u8  sealed_tag[256][16];
    AoskTxSealRec seal_log[64];
} AoskTxState;

typedef struct { u64 fgen, bgen; u32 bseq, wctr, plen; u16 flags, _pad; } AoskSecHdr;

typedef struct {
    u8  written, flushed;
    u32 bseq, wctr;
    u64 fgen, bgen;
    u8  tag[16], sha256[32];
} AoskTxWriteRec;

typedef struct {
    u64 live_bm[4], staged_bm[4], tx_alloc_bm[4];
    u8  disk_slot_valid[2], disk_slot_flushed[2], slot_blocks_verified[2];
    u8  bitmap_ready, write_frozen;
    u32 inflight_writes, _pad;
    u8  cur_anchor[112];
    AoskManifest cur_man, staged_man;
    AoskTxState  tx;
    AoskTxWriteRec tx_writes[256];
} KsR3State;

typedef struct {
    u8  admit_args[184];
    KeystoreCapRecord cap_snap;
    u8  anc0[112], anc1[112], anc2[112];
    u8  gen_root[32], manifest_root[32], got_root[32];
    AoskSecHdr sh;
    u8  c8_args[80], m_meta[72], hdr[104], req64[64], rsp64[64];
    u64 op, pc, cslot, cdom, cgen, buf_va, buf_len, bm_rdy;
    u64 frozen, dead, aosu1, eff_svn, slot;
    i64 last_rc;
    u64 req_z, rsp_z;
    i64 ret_rc;
    u64 ret_rdx, a0, a1, a2, a3, outcome, delta, burned;
    i64 free_lba;
    u64 stage_hi, sflags;
} KsSysCtx;

_Static_assert(AOSK_PEND_NONE == 0u && AOSK_PEND_STAGED == 2u && ST_ND == 16 && G_DMA_STAGE_LEN == 262144ULL &&
                   CAP_R3_MANIFEST_SLOT_A == 8208ULL && CAP_R3_MANIFEST_SLOT_B == 8216ULL &&
                   AOS_EPERM == -1 && AOS_ENOMEM == -12 && AOS_EFAULT == -14 && AOS_EBUSY == -16 &&
                   AOS_EINVAL == -22 && AOS_ESTALE == -117 && AOS_EREVOKED == -118 &&
                   AOS_ETPM_FAULT == -119 && AOS_ETPM_TAMPER == -120 &&
                   AOS_EAOSK_STALE == -121 && AOS_EKEY_SEALED == -123 &&
                   sizeof(KeystoreCapRecord) == 56 && sizeof(AoskManifest) == 7432 &&
                   sizeof(AoskTxSealRec) == 56 && sizeof(AoskTxState) == 9048 &&
                   sizeof(AoskSecHdr) == 32 && sizeof(AoskTxWriteRec) == 80 &&
                   sizeof(KsR3State) == 44616 && sizeof(KsSysCtx) == 1312 &&
                   offsetof(KsSysCtx, cap_snap) == 184 && offsetof(KsSysCtx, anc0) == 240 &&
                   offsetof(KsSysCtx, anc1) == 352 && offsetof(KsSysCtx, anc2) == 464 &&
                   offsetof(KsSysCtx, gen_root) == 576 && offsetof(KsSysCtx, manifest_root) == 608 &&
                   offsetof(KsSysCtx, sh) == 672 && offsetof(KsSysCtx, c8_args) == 704 &&
                   offsetof(KsSysCtx, m_meta) == 784 && offsetof(KsSysCtx, req64) == 960 &&
                   offsetof(KsSysCtx, rsp64) == 1024 && offsetof(KsSysCtx, op) == 1088 &&
                   offsetof(KsSysCtx, last_rc) == 1192 && offsetof(KsSysCtx, ret_rc) == 1216 &&
                   offsetof(KsSysCtx, a0) == 1232 &&
                   offsetof(KsR3State, cur_anchor) == 112 && offsetof(KsR3State, cur_man) == 224 &&
                   offsetof(KsR3State, staged_man) == 7656 && offsetof(KsR3State, tx) == 15088 &&
                   offsetof(KsR3State, tx_writes) == 24136,
               "KsR3State / KsSysCtx ABI mismatch with capstone_ks{,2,_test}_leaves.aln");

static volatile u32 g_ks_op_mutex = 0;
static KeystoreCapRecord g_ks_caps[32];
static u64 g_aosu1_svn = 1;
static const u8 STORE_REGION3[16] = { 'A','O','S','K','R','E','G','I','O','N','3',0,0,0,0,1 };
static u8 g_aosk_r3_key[32];
static u8 g_r3_disk_slot[2][4096];
static KsR3State g_ks;
static KsSysCtx g_ks_sys_ctx;
static u64 g_aosk_reap_pending_gen = 0;
static u64 g_dom_ks_dead_gen[16];

static i64 ks_st_op(i64 op, i64 a0, i64 a1) { return ks_leaf_r3_state_op((u8 *)&g_ks, sizeof g_ks, op, a0, a1); }
static int ks_is_dom_dead(u32 dom, u64 gen) {
    return (dom < 16u && gen <= __atomic_load_n(&g_dom_ks_dead_gen[dom], __ATOMIC_ACQUIRE));
}
static void aosk_gen1_empty_root(u8 out[32]) { ktpm_sha256_pub("AOSK-GEN1-EMPTY-V1", 18, out); }
static int ks_mutex_trylock(void) { return __atomic_exchange_n(&g_ks_op_mutex, 1u, __ATOMIC_ACQUIRE) == 0u; }
static void ks_mutex_unlock(void) { __atomic_store_n(&g_ks_op_mutex, 0u, __ATOMIC_RELEASE); }

/* --- Canonical 112-byte TPM_H_FRESH Anchor & AOSKBLK1 Framing via Typed Alien-S Leaves --- */
int aosk_anchor_wellformed(const u8 a[112]) { return ks_leaf_anchor_wellformed(a, 112) == 1; }

static i64 aosk_seal_sector(const u8 key[32], const u8 store_uuid[16],
                            u64 fresh_gen, u64 block_gen, u32 block_seq, u32 write_ctr,
                            u16 flags, u32 payload_len, const u8 pt[4032], u8 out4096[4096]) {
    u64 inb[6] = { 0, 0, fresh_gen, block_gen,
                   (u64)block_seq | ((u64)write_ctr << 32), (u64)payload_len | ((u64)flags << 32) };
    u8 prep[4150], tag[16];
    ks_cpy(inb, store_uuid, 16);
    if (ks_leaf_seal_prep((const u8 *)inb, 46, pt ? pt : (const u8 *)inb, (i64)payload_len, prep, sizeof prep) != 0)
        return AOS_EAOSK_STALE;
    ks_cpy(out4096, prep + 70, 48);
    int seal_rc = cap_aes256_gcm_siv_seal(key, prep, prep + 12, 58u, prep + 118, 4032u, out4096 + 0x40, tag);
    if (seal_rc == 0) ks_cpy(out4096 + 0x30, tag, 16);
    ks_zero(prep, sizeof prep);
    ks_zero(tag, sizeof tag);
    return seal_rc == 0 ? 0 : AOS_EAOSK_STALE;
}

static i64 aosk_unseal_sector(const u8 key[32], const u8 store_uuid[16],
                              const u8 in4096[4096], AoskSecHdr *hdr_out, u8 pt_out[4032]) {
    u8 prep[104];
    if (ks_leaf_unseal_prep(in4096, 4096, store_uuid, 16, prep, sizeof prep) != 0) return AOS_EAOSK_STALE;
    int open_rc = cap_aes256_gcm_siv_open(key, prep, prep + 12, 58u, in4096 + 0x40, 4032u, in4096 + 0x30, pt_out);
    if (open_rc == 0 && hdr_out) ks_cpy(hdr_out, prep + 72, sizeof *hdr_out);
    ks_zero(prep, sizeof prep);
    return open_rc == 0 ? 0 : AOS_EAOSK_STALE;
}

static int aosk_auth_parse_manifest_buf(const u8 sec[4096], u64 expected_gen, const u8 expected_root[32],
                                        AoskManifest *out_m) {
    static u8 pt[4032], got_root[32], sc[512];
    AoskSecHdr sh;
    int ok = (cap_sha256(sec, 4096, got_root, 32, sc, sizeof sc) == 0 && ks_ct_eq(got_root, expected_root, 32) &&
              aosk_unseal_sector(g_aosk_r3_key, STORE_REGION3, sec, &sh, pt) == 0 &&
              sh.fgen == expected_gen && sh.bgen == expected_gen && sh.flags == 1u &&
              (sh.bseq == 0u || sh.bseq == AOSK_MANIFEST_BSEQ))
                 ? (ks_leaf_parse_manifest(pt, (i64)sh.plen, (i64)expected_gen,
                                           sh.bseq == AOSK_MANIFEST_BSEQ ? 1 : 0, (u8 *)out_m, sizeof *out_m) == 1)
                 : 0;
    ks_zero(pt, sizeof pt);
    ks_zero(got_root, sizeof got_root);
    ks_zero(sc, sizeof sc);
    return ok;
}

void kkeystore_bind_init_gen(u64 init_gen) { g_ks_caps[0].owner_gen = (u32)init_gen; }

void kkeystore_stage1_preload_r3(void) {
    typedef struct { u64 pc, sl, s, mn, mx, bok, ok; i64 rc; u64 a0, a1; AoskSecHdr sh; AoskManifest sm; } KsPreCtx;
    _Static_assert(sizeof(KsPreCtx) == 7544 && offsetof(KsPreCtx, sh) == 80 && offsetof(KsPreCtx, sm) == 112,
                   "KsPreCtx ABI mismatch with capstone_ks2_leaves.aln");
    static KsPreCtx pc;
    static u8 pt[4032], db_sec[4096], db_pt[4032];
    ks_zero(&pc, sizeof pc);
    for (;;) {
        i64 act = ks2_preload_step((u8 *)&pc, sizeof pc, (u8 *)&g_ks, sizeof g_ks);
        if (act == 0) break;
        if (act == 1) {
            pc.rc = blk_kernel_read_timeout(pc.a0, pc.a1, 500);
            if (pc.rc == 0 && pc.pc == 1) {
                ks_cpy(g_r3_disk_slot[0], (const u8 *)(uintptr_t)G_DMA_STAGE, 4096);
                ks_cpy(g_r3_disk_slot[1], (const u8 *)(uintptr_t)(G_DMA_STAGE + 4096ULL), 4096);
            }
        } else if (act == 2) {
            pc.rc = blk_kernel_rw4k_timeout(pc.a0 == 0 ? CAP_R3_MANIFEST_SLOT_A : CAP_R3_MANIFEST_SLOT_B,
                                            g_r3_disk_slot[pc.a0], 0, 500);
        } else if (act == 3) {
            u64 si = pc.a0;
            pc.rc = (aosk_unseal_sector(g_aosk_r3_key, STORE_REGION3, g_r3_disk_slot[si], &pc.sh, pt) == 0 &&
                     ks_leaf_preload_hdr_ok(g_r3_disk_slot[si], 8, (const u8 *)&pc.sh, sizeof pc.sh, (i64)si) == 1 &&
                     ks_leaf_parse_manifest(pt, (i64)pc.sh.plen, (i64)pc.sh.fgen, 0, (u8 *)&pc.sm, sizeof pc.sm) == 1) ? 0 : -1;
        } else if (act == 4) {
            pc.rc = blk_kernel_rw4k_timeout(pc.a0, db_sec, 0, 500);
        } else if (act == 5) {
            u32 s = (u32)(pc.a1 & 0xFFFFu);
            if (pc.a0) ks_cpy(db_sec, (const u8 *)(uintptr_t)(G_DMA_STAGE + ((pc.a1 >> 16) << 12)), 4096);
            pc.rc = (aosk_unseal_sector(g_aosk_r3_key, STORE_REGION3, db_sec, NULL, db_pt) == 0 &&
                     ks_leaf_check_preloaded_blk((const u8 *)&pc.sm, sizeof pc.sm, db_sec, 64, (i64)s) == 1) ? 0 : -1;
        }
    }
    ks_zero(pt, sizeof pt);
    ks_zero(db_sec, sizeof db_sec);
    ks_zero(db_pt, sizeof db_pt);
    ks_zero(&pc, sizeof pc);
}

void kkeystore_r3_on_blk_write(u32 rel_lba, const u8 sec4k[4096]) {
    if (rel_lba >= 256u || !sec4k) return;
    u8 sha[32], sc[512];
    int has_sha = (cap_sha256(sec4k, 4096, sha, 32, sc, sizeof sc) == 0);
    if (!has_sha) ks_zero(sha, 32);
    AoskTxWriteRec tmp;
    (void)ks_leaf_r3_on_blk_write(sec4k, 4096, sha, 32, (u8 *)&tmp, sizeof tmp);
    if (!has_sha) tmp.written = 0u;
    u64 rf = spin_lock_irqsave(&frame_lock);
    if (rel_lba < 2u) {
        ks_cpy(g_r3_disk_slot[rel_lba], sec4k, 4096);
        g_ks.disk_slot_valid[rel_lba] = 1u;
        g_ks.disk_slot_flushed[rel_lba] = g_ks.slot_blocks_verified[rel_lba] = 0u;
    }
    g_ks.tx_writes[rel_lba] = tmp;
    spin_unlock_irqrestore(&frame_lock, rf);
    ks_zero(sha, sizeof sha);
    ks_zero(sc, sizeof sc);
}

void kkeystore_r3_on_blk_flush(void) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    (void)ks_st_op(7, 0, 0);
    spin_unlock_irqrestore(&frame_lock, rf);
}

void kkeystore_r3_invalidate_lba_locked(u32 rel_lba) { (void)ks_st_op(8, (i64)rel_lba, 0); }

static int aosk_persist_manifest_sector(u64 disk_sector, u64 gen, const AoskManifest *m,
                                        u32 wctr, u8 out_root[32]) {
    static u8 pt[4032], sec[4096], sc[512];
    i64 plen = ks_leaf_serialize_man2((const u8 *)m, sizeof *m, pt, sizeof pt);
    int ok = (plen > 0 &&
              aosk_seal_sector(g_aosk_r3_key, STORE_REGION3, gen, gen, AOSK_MANIFEST_BSEQ, wctr, 1u, (u32)plen, pt, sec) == 0 &&
              cap_sha256(sec, 4096, out_root, 32, sc, sizeof sc) == 0 &&
              blk_kernel_rw4k_timeout(disk_sector, sec, 1, 500) == 0);
    ks_zero(pt, sizeof pt);
    ks_zero(sec, sizeof sec);
    ks_zero(sc, sizeof sc);
    return ok;
}

static int aosk_verify_candidate_state(unsigned caller_slot, u64 gen, const u8 root[32], AoskManifest *out_m) {
    u8 gen1_empty[32];
    aosk_gen1_empty_root(gen1_empty);
    if (gen == 1ULL && ks_ct_eq(root, gen1_empty, 32)) {
        ks_zero(out_m, sizeof *out_m);
        return 1;
    }
    if (caller_slot >= ST_ND) {
        static u8 sec[4096];
        int ok = (blk_kernel_rw4k_timeout(aosk_manifest_disk_sec(gen), sec, 0, 500) == 0) &&
                 aosk_auth_parse_manifest_buf(sec, gen, root, out_m);
        ks_zero(sec, sizeof sec);
        return ok;
    }
    u32 slot_idx = (gen & 1ULL) ? 0u : 1u;
    return g_ks.disk_slot_valid[slot_idx] && g_ks.disk_slot_flushed[slot_idx] &&
           g_ks.slot_blocks_verified[slot_idx] &&
           aosk_auth_parse_manifest_buf(g_r3_disk_slot[slot_idx], gen, root, out_m);
}

void kkeystore_init_root(u64 aosu1_svn) {
    u64 prf = spin_lock_irqsave(&permit_lock);
    (void)ks_leaf_cap_init_root((u8 *)g_ks_caps, sizeof g_ks_caps, KS_OP_MASK_ALL);
    ks_zero(g_dom_ks_dead_gen, sizeof g_dom_ks_dead_gen);
    g_aosu1_svn = aosu1_svn;
    spin_unlock_irqrestore(&permit_lock, prf);
    u64 frf = spin_lock_irqsave(&frame_lock);
    (void)ks_st_op(0, 0, 0);
    spin_unlock_irqrestore(&frame_lock, frf);
    (void)ks_st_op(12, 0, 1);
    g_aosk_reap_pending_gen = 0;
    ktpm_hkdf_sha256_pub(g_tpm_kek_root, 32, "AOSK-R3-DATA-V1", g_aosk_r3_key);
}

/* --- Region-3 SYS_BLK_IO Write Admission & Drain (FrameLock) --- */
int kkeystore_r3_write_admit_locked(u32 lba) { return (int)ks_st_op(5, (i64)lba, 0); }
void kkeystore_r3_write_done_locked(void) { (void)ks_st_op(6, 0, 0); }

int kkeystore_r3_write_admit(u32 lba) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    int ok = kkeystore_r3_write_admit_locked(lba);
    spin_unlock_irqrestore(&frame_lock, rf);
    return ok;
}

void kkeystore_r3_write_done(void) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    kkeystore_r3_write_done_locked();
    spin_unlock_irqrestore(&frame_lock, rf);
}

u32 kkeystore_r3_inflight_count(void) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    u32 n = g_ks.inflight_writes;
    spin_unlock_irqrestore(&frame_lock, rf);
    return n;
}

/* --- Internal Pending-Transaction Cleanup & Domain Retirement Hooks --- */
static i64 aosk_internal_abort_pending(void) {
    u8 cur[112], next[112];
    int ok = (ktpm_fresh_read(cur) == 0 && aosk_anchor_wellformed(cur));
    const u8 *final_anc = cur;
    if (ok && ks_le64(cur + 56) != AOSK_PEND_NONE) {
        int settled = 0;
        ks_leaf_anchor_step(cur, 112, next, 112, (i64)(8ULL << 32), 0);
        ok = (ktpm_fresh_write_settled(cur, next, &settled) == 0);
        final_anc = next;
    }
    if (!ok) {
        g_tpm_frozen = 1;
        g_ks.tx.seal_open = 0;
        u64 rf = spin_lock_irqsave(&frame_lock);
        g_ks.write_frozen = 1;
        spin_unlock_irqrestore(&frame_lock, rf);
        return AOS_ETPM_FAULT;
    }
    ks_cpy(g_ks.cur_anchor, final_anc, 112);
    u64 rf = spin_lock_irqsave(&frame_lock);
    (void)ks_st_op(4, 0, 0);
    spin_unlock_irqrestore(&frame_lock, rf);
    (void)ks_st_op(12, 0, 0);
    return 0;
}

void kkeystore_on_dom_cut1(u32 dom, u64 dying_gen) {
    if (dom < 16u && dying_gen > g_dom_ks_dead_gen[dom])
        __atomic_store_n(&g_dom_ks_dead_gen[dom], dying_gen, __ATOMIC_RELEASE);
}

static int kkeystore_finish_files_cut2_locked(u64 dying_gen) {
    {
        u64 rf = spin_lock_irqsave(&frame_lock);
        g_ks.write_frozen = 1;
        int infl = (g_ks.inflight_writes != 0);
        spin_unlock_irqrestore(&frame_lock, rf);
        if (infl) return 0;
    }
    if (g_ks.tx.tx_token != 0 && g_ks.tx.owner_dom == 3u && g_ks.tx.owner_gen <= dying_gen) {
#ifdef CAPSTONE_W1_TESTS
        if (__atomic_load_n(&g_lifecycle_lock_owner, __ATOMIC_ACQUIRE) == (int)cpu_id())
            panic("M-3: lifecycle_lock held across TPM CRB abort");
#endif
        u64 rf_irq;
        __asm__ volatile("pushfq; pop %0" : "=r"(rf_irq));
        unsigned c0 = cpu_id();
        int prev_tmr = __atomic_exchange_n(&percpu[c0].timer_on, 0, __ATOMIC_ACQ_REL);
        if (!(rf_irq & 0x200ull)) __asm__ volatile("sti" ::: "memory");
        (void)aosk_internal_abort_pending();
        if (!(rf_irq & 0x200ull)) __asm__ volatile("cli" ::: "memory");
        __atomic_store_n(&percpu[c0].timer_on, prev_tmr, __ATOMIC_RELEASE);
    }
    u64 rf = spin_lock_irqsave(&frame_lock);
    g_ks.write_frozen = 1;
    int drained = (g_ks.inflight_writes == 0);
    if (drained) {
        (void)ks_st_op(1, 0, 0);
        g_ks.bitmap_ready = 0;
        if (!g_tpm_frozen) g_ks.write_frozen = 0;
    }
    spin_unlock_irqrestore(&frame_lock, rf);
    return drained ? 1 : 0;
}

int kkeystore_on_dom_cut2(u32 dom, u64 dying_gen) {
    u64 prf = spin_lock_irqsave(&permit_lock);
    (void)ks_leaf_cap_revoke_op((u8 *)g_ks_caps, sizeof g_ks_caps, 3, (i64)dom, (i64)dying_gen);
    spin_unlock_irqrestore(&permit_lock, prf);
    if (dom == 3u) {
        u64 cur = __atomic_load_n(&g_aosk_reap_pending_gen, __ATOMIC_ACQUIRE);
        while (dying_gen > cur &&
               !__atomic_compare_exchange_n(&g_aosk_reap_pending_gen, &cur, dying_gen, 0,
                                            __ATOMIC_ACQ_REL, __ATOMIC_ACQUIRE)) {
        }
        return 0;
    }
    return 1;
}

int kkeystore_reap_step(void) {
    u64 pend = __atomic_load_n(&g_aosk_reap_pending_gen, __ATOMIC_ACQUIRE);
    if (pend == 0ULL || !ks_mutex_trylock()) return pend ? 1 : 0;
    pend = __atomic_load_n(&g_aosk_reap_pending_gen, __ATOMIC_ACQUIRE);
    if (pend == 0ULL) { ks_mutex_unlock(); return 0; }
    int done = kkeystore_finish_files_cut2_locked(pend);
    if (done) {
        u64 cur = pend;
        (void)__atomic_compare_exchange_n(&g_aosk_reap_pending_gen, &cur, 0ULL, 0,
                                          __ATOMIC_ACQ_REL, __ATOMIC_ACQUIRE);
    }
    ks_mutex_unlock();
    return done ? 2 : 1;
}

/* --- Ring-3 safe copy-in and pinned physical copyout (C2, V2.1 §2.3) --- */
static int ks_copy_user(unsigned caller_slot, u32 caller_dom, u64 caller_gen,
                        u64 buf_va, void *kbuf, u64 len, int to_user) {
    if (buf_va == 0) return 0;
    if (caller_slot >= ST_ND) {
        if (to_user) ks_cpy((void *)buf_va, kbuf, len);
        else ks_cpy(kbuf, (const void *)buf_va, len);
        return 1;
    }
    if (ks_leaf_check_user_range((i64)buf_va, (i64)len, (i64)U_LO, (i64)U_HI) != 1) return 0;
    u64 frf = spin_lock_irqsave(&frame_lock);
    u64 prf = spin_lock_irqsave(&permit_lock);
    u64 srf = spin_lock_irqsave(&sched_lock);
    int ok = !ks_is_dom_dead(caller_dom, caller_gen) && cap_dom_is_live_slot(caller_slot) &&
             doms[caller_slot].dom_id == caller_dom && doms[caller_slot].dom_gen == caller_gen;
    u8 *pt = ok ? dom_pt(caller_slot) : 0;
    for (int pass = to_user ? 0 : 1; pass < 2 && ok; pass++) {
        for (u64 done = 0; ok && done < len;) {
            u64 cur_va = buf_va + done, pg = cur_va & ~(PG - 1ULL), off = cur_va & (PG - 1ULL);
            u64 chunk = (PG - off < len - done) ? (PG - off) : (len - done);
            i64 pa = upt_lookup(pt, PG, (i64)pg, to_user);
            if (pa < 0) { ok = 0; break; }
            if (pass == 1) {
                if (to_user) ks_cpy((u8 *)(u64)pa + off, (const u8 *)kbuf + done, chunk);
                else ks_cpy((u8 *)kbuf + done, (const u8 *)(u64)pa + off, chunk);
            }
            done += chunk;
        }
    }
    spin_unlock_irqrestore(&sched_lock, srf);
    spin_unlock_irqrestore(&permit_lock, prf);
    spin_unlock_irqrestore(&frame_lock, frf);
    if (!ok && !to_user) ks_zero(kbuf, len);
    return ok;
}

/* --- Stage-1 Signature Conjunction & Syscall Primitive Helpers --- */
i64 kkeystore_stage1_verify_sigs(int frame_ok, u64 n_entries, u64 thr_release,
                                 const u64 *entries_5x, int pq_mode) {
    if (n_entries > 16ULL) return 0;
    u8 args[24 + 16 * 40];
    u64 hdr[3] = { frame_ok ? 1ULL : 0ULL, n_entries, thr_release };
    i64 len = ks_leaf_pack_sig_args((const u8 *)entries_5x, (i64)(n_entries * 40ULL), (const u8 *)hdr, sizeof hdr,
                                    args, sizeof args);
    if (len < 0) return 0;
    return pq_mode ? cap_hybrid_sig_count(args, (u64)len) : cap_classical_sig_count(args, (u64)len);
}

static i64 ks_freeze_and_drain_r3(void) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    if (g_ks.write_frozen) { spin_unlock_irqrestore(&frame_lock, rf); return AOS_EAOSK_STALE; }
    g_ks.write_frozen = 1;
    int drained = (g_ks.inflight_writes == 0);
    spin_unlock_irqrestore(&frame_lock, rf);
    for (u32 spin = 0; !drained && spin < 100000u; spin++) {
        __asm__ volatile("pause");
        rf = spin_lock_irqsave(&frame_lock);
        drained = (g_ks.inflight_writes == 0);
        spin_unlock_irqrestore(&frame_lock, rf);
    }
    if (!drained) {
        rf = spin_lock_irqsave(&frame_lock);
        g_ks.write_frozen = 0;
        spin_unlock_irqrestore(&frame_lock, rf);
        return AOS_EBUSY;
    }
    return 0;
}

static i64 ks_exec_cap_mint(unsigned caller_slot, u32 tgt_dom, const KsSysCtx *c) {
    u64 srf = spin_lock_irqsave(&sched_lock);
    int tslot = cap_find_live_slot_by_dom_id(tgt_dom);
    u64 tgt_gen = (tslot >= 0) ? doms[(unsigned)tslot].dom_gen : 0ULL;
    spin_unlock_irqrestore(&sched_lock, srf);
    if (tslot < 0) {
        if (caller_slot < ST_ND) return AOS_ESTALE;
        tgt_gen = 1ULL;
    }
    i64 minted = -1;
    int tgt_dead = 0;
    u64 prf = spin_lock_irqsave(&permit_lock);
    if (caller_slot < ST_ND) {
        u64 srf2 = spin_lock_irqsave(&sched_lock);
        int tslot2 = cap_find_live_slot_by_dom_id(tgt_dom);
        if (tslot2 < 0 || doms[(unsigned)tslot2].dom_gen != tgt_gen || ks_is_dom_dead(tgt_dom, tgt_gen))
            tgt_dead = 1;
        spin_unlock_irqrestore(&sched_lock, srf2);
    } else if (ks_is_dom_dead(tgt_dom, tgt_gen)) {
        tgt_dead = 1;
    }
    if (!tgt_dead)
        minted = ks_leaf_cap_mint_direct((u8 *)g_ks_caps, sizeof g_ks_caps, c->req64, 32,
                                         (i64)((c->slot << 32) | (u64)c->cap_snap.slot_epoch), (i64)tgt_gen);
    spin_unlock_irqrestore(&permit_lock, prf);
    if (minted == -2) return AOS_EREVOKED;
    return tgt_dead ? AOS_ESTALE : (minted < 0 ? AOS_ENOMEM : minted);
}

static void ks_exec_crypto_blk(unsigned caller_slot, KsSysCtx *c) {
    u8 sc[512];
    if (c->a0 == 0) {
        c->last_rc = aosk_verify_candidate_state(caller_slot, c->a1, c->a2 ? (c->anc0 + 72) : (c->anc0 + 16), &g_ks.staged_man);
    } else if (c->a0 == 1) {
        i64 rc = aosk_seal_sector(g_aosk_r3_key, STORE_REGION3, g_ks.tx.tx_gen, g_ks.tx.tx_gen,
                                  ks_le32(c->req64 + 8), (u32)c->a1, ks_le16(c->req64 + 12),
                                  ks_le32(c->req64 + 16), g_ks_req_buf + 24, g_ks_rsp_buf);
        if (rc == 0 && cap_sha256(g_ks_rsp_buf, 4096, c->m_meta, 32, sc, sizeof sc) != 0) rc = AOS_EAOSK_STALE;
        ks_zero(sc, sizeof sc);
        c->last_rc = rc;
    } else if (c->a0 == 2) {
        int sha_ok = (cap_sha256(g_ks_req_buf, 4096, c->m_meta + 40, 32, sc, sizeof sc) == 0);
        ks_zero(sc, sizeof sc);
        i64 rc = sha_ok ? aosk_unseal_sector(g_aosk_r3_key, STORE_REGION3, g_ks_req_buf, &c->sh, g_ks_rsp_buf + 32)
                        : AOS_EAOSK_STALE;
        if (rc == 0) {
            ks_cpy(c->m_meta + 24, g_ks_req_buf + 0x30, 16);
            ks_cpy(g_ks_rsp_buf, &c->sh, 32);
        }
        c->last_rc = rc;
    } else if (c->a0 == 3) {
        int ok = aosk_persist_manifest_sector(aosk_manifest_disk_sec(c->a1), c->a1, &g_ks.staged_man,
                                              (u32)c->a2, c->manifest_root);
        c->a1 = ok ? c->a1 : 0ULL;
        c->a2 = ((ok && !ks_is_zero(c->manifest_root, 32)) ? 1ULL : 0ULL) | (ok ? 2ULL : 0ULL);
    } else if (c->a0 == 4) {
        u32 si = (u32)c->a1;
        static u8 sb_pt[4032];
        int sb_ok = g_ks.disk_slot_valid[si] && g_ks.disk_slot_flushed[si] &&
                    cap_sha256(g_r3_disk_slot[si], 4096, c->got_root, 32, sc, sizeof sc) == 0;
        int rm = sb_ok && ks_ct_eq(c->got_root, c->req64 + 16, 32u);
        if (!rm || aosk_unseal_sector(g_aosk_r3_key, STORE_REGION3, g_r3_disk_slot[si], &c->sh, sb_pt) != 0) sb_ok = 0;
        if (sb_ok) {
            ks_cpy(c->hdr, g_r3_disk_slot[si], 64);
            ks_cpy(c->hdr + 64, c->got_root, 32);
            ks_wr_le32(c->hdr + 96, ks_le32(c->req64 + 48));
            ks_wr_le32(c->hdr + 100, c->sh.plen);
            sb_ok = ks_leaf_stage_verify_r3((u8 *)&g_ks, sizeof g_ks, sb_pt, (i64)c->sh.plen, c->hdr, sizeof c->hdr) == 1;
        }
        if (sb_ok) ks_cpy(c->manifest_root, c->got_root, 32u);
        c->a1 = sb_ok ? c->sh.fgen : 0ULL;
        c->a2 = (rm ? 1ULL : 0ULL) | (sb_ok ? 2ULL : 0ULL);
        ks_zero(sb_pt, sizeof sb_pt);
        ks_zero(sc, sizeof sc);
    } else if (c->a0 == 5) {
        (void)ks_leaf_tx_seal_record((u8 *)&g_ks.tx, sizeof g_ks.tx, g_ks_rsp_buf, 64, c->m_meta, 36);
    }
}

/* --- SYS_KEYSTORE_OP (27) Dispatcher (driven by ks2_sys_step) --- */
i64 kkeystore_syscall(unsigned caller_slot, u32 caller_dom, u64 caller_gen,
                      u64 ks_cap, u64 op, u64 arg1, u64 arg2,
                      u64 buf_va, u64 buf_len, u64 *rdx_out) {
    if (rdx_out) *rdx_out = BOOT_ERR_CLEAN;
    if (arg1 != 0 || arg2 != 0 || op < KS_OP_COUNTER_READ || op > KS_OP_AOSK_ATTACH_READ) return AOS_EINVAL;
    if (caller_dom != 2u && caller_dom != 3u) return AOS_EPERM;
    {
        u64 prf = spin_lock_irqsave(&permit_lock);
        i64 pre = ks_leaf_cap_auth((u8 *)g_ks_caps, sizeof g_ks_caps, (i64)ks_cap, (i64)caller_dom, (i64)caller_gen);
        spin_unlock_irqrestore(&permit_lock, prf);
        if (pre < 0) return (pre == -1) ? AOS_EREVOKED : AOS_EPERM;
    }
    if (!ks_mutex_trylock()) return AOS_EAGAIN;

    KsSysCtx *c = &g_ks_sys_ctx;
    c->pc = 0;
    c->req_z = 0;
    c->rsp_z = 0;
    c->outcome = 0;
    c->delta = 0;
    c->burned = 0;
    c->sflags = 0;
    i64 auth_slot;
    {
        u64 prf = spin_lock_irqsave(&permit_lock);
        auth_slot = ks_leaf_cap_auth((u8 *)g_ks_caps, sizeof g_ks_caps, (i64)ks_cap, (i64)caller_dom, (i64)caller_gen);
        if (auth_slot >= 0) c->cap_snap = g_ks_caps[auth_slot];
        spin_unlock_irqrestore(&permit_lock, prf);
    }
    if (auth_slot < 0) {
        ks_mutex_unlock();
        return (auth_slot == -1) ? AOS_EREVOKED : AOS_EPERM;
    }
    {
        u64 rf = spin_lock_irqsave(&frame_lock);
        c->bm_rdy = g_ks.bitmap_ready ? 1ULL : 0ULL;
        spin_unlock_irqrestore(&frame_lock, rf);
    }
    c->op = op;
    c->cslot = caller_slot;
    c->cdom = caller_dom;
    c->cgen = caller_gen;
    c->buf_va = buf_va;
    c->buf_len = buf_len;
    c->dead = ks_is_dom_dead(caller_dom, caller_gen) ? 1ULL : 0ULL;
    c->aosu1 = g_aosu1_svn;
    c->eff_svn = g_tpm_effective_svn;
    c->slot = (u64)auth_slot;

    for (;;) {
        c->frozen = g_tpm_frozen ? 1ULL : 0ULL;
        i64 act = ks2_sys_step((u8 *)c, sizeof *c, (u8 *)&g_ks, sizeof g_ks);
        if (act == 0) {
            i64 rc = c->ret_rc;
            u64 rdx = c->ret_rdx, rz = c->req_z, pz = c->rsp_z;
            if (rz) ks_zero(g_ks_req_buf, rz);
            if (pz) ks_zero(g_ks_rsp_buf, pz);
            if (op != KS_OP_COUNTER_READ) memset(c, 0, sizeof *c);
            if (rdx_out && rdx != ~0ULL) *rdx_out = rdx;
            ks_mutex_unlock();
            return rc;
        }
        if (act == 1) {
            void *kb = c->a2 ? (c->a0 ? (void *)g_ks_rsp_buf : (void *)g_ks_req_buf)
                             : (c->a0 ? (void *)c->rsp64 : (void *)c->req64);
            c->last_rc = ks_copy_user(caller_slot, caller_dom, caller_gen, buf_va, kb, c->a1, (int)c->a0);
            if (!c->a0 && c->a2 && c->last_rc && c->a1 >= 24) ks_cpy(c->req64, g_ks_req_buf, 24);
        } else if (act == 2) {
            c->last_rc = (c->a0 == 0) ? cap_ks_op_admit(c->admit_args, sizeof c->admit_args)
                                      : cap_aosk_fresh_admit(c->c8_args, sizeof c->c8_args);
        } else if (act == 3) {
            if (c->a0 == 0) {
                if (ktpm_fresh_read(c->anc0) != 0) {
                    g_tpm_frozen = 1;
                    c->last_rc = AOS_ETPM_FAULT;
                } else if (!aosk_anchor_wellformed(c->anc0)) {
                    g_tpm_frozen = 1;
                    c->last_rc = c->a1 ? AOS_ETPM_TAMPER : AOS_ETPM_FAULT;
                } else {
                    c->last_rc = 0;
                }
            } else if (c->a0 == 1) {
                int settled = 0;
                int ok = ktpm_fresh_write_settled(c->a1 ? c->anc1 : c->anc0, c->a1 ? c->anc2 : c->anc1, &settled) == 0;
                if (!ok) g_tpm_frozen = 1;
                c->last_rc = ok ? 1 : 0;
            } else if (c->a0 == 2) {
                i64 r = ktpm_ctr_svn_increment();
                if (r != 0)
                    g_tpm_frozen = 1;
                else
                    g_tpm_effective_svn++;
                c->last_rc = r;
            } else if (c->a0 == 3) {
                aosk_gen1_empty_root(c->gen_root);
                c->last_rc = 0;
            } else if (c->a0 == 4) {
                c->last_rc = aosk_internal_abort_pending();
            } else {
                c->last_rc = (ktpm_fresh_read(c->anc0) == 0 && aosk_anchor_wellformed(c->anc0)) ? 0 : -1;
            }
        } else if (act == 4) {
            if (c->a3 == 4) c->last_rc = ks_freeze_and_drain_r3();
            else {
                if (c->a3 == 2) g_tpm_frozen = 1;
                u64 rf = spin_lock_irqsave(&frame_lock);
                if (c->a3 == 3) {
                    c->last_rc = ks_leaf_stage_check_st((const u8 *)&g_ks, sizeof g_ks, c->req64, 56, (i64)caller_dom, (i64)caller_gen);
                } else if (c->a3 == 5) {
                    if (!g_tpm_frozen) g_ks.write_frozen = 0;
                    c->last_rc = 0;
                } else {
                    c->last_rc = ks_st_op((i64)c->a0, (i64)c->a1, (i64)c->a2);
                    if (c->a3 == 1) (void)ks_st_op(4, 1, 1);
                }
                spin_unlock_irqrestore(&frame_lock, rf);
            }
        } else if (act == 5) {
            if (c->a0 == 0) c->last_rc = cap_health_begin_advance();
            else if (c->a0 == 1) {
                cap_health_finish_advance((int)c->a1);
                c->last_rc = 0;
            } else if (c->a0 == 3) c->last_rc = ks_exec_cap_mint(caller_slot, (u32)c->a1, c);
            else {
                u64 prf = spin_lock_irqsave(&permit_lock);
                c->last_rc = (c->a0 == 2) ? ks_leaf_cap_tree((u8 *)g_ks_caps, sizeof g_ks_caps, 2, (i64)c->a1, 0, 0)
                                          : ks_leaf_cap_revoke_op((u8 *)g_ks_caps, sizeof g_ks_caps, (i64)c->a1, (i64)c->a2, (i64)c->a3);
                spin_unlock_irqrestore(&permit_lock, prf);
            }
        } else if (act == 6) {
            ks_exec_crypto_blk(caller_slot, c);
        }
    }
}

#ifdef CAPSTONE_W1_TESTS
typedef struct {
    u64 mode, pc;
    i64 last_rc;
    u64 last_rdx, rel_svn, eff_svn, nv_writes;
    u64 a0, a1, a2, a3, a4;
    u64 regs[16];
    u8  tag[32], io[4096], aux[1024], saved[8][4096];
} KsTestCtx;
_Static_assert(sizeof(KsTestCtx) == 38144 && offsetof(KsTestCtx, last_rc) == 16 &&
                   offsetof(KsTestCtx, a0) == 56 && offsetof(KsTestCtx, regs) == 96 &&
                   offsetof(KsTestCtx, tag) == 224 && offsetof(KsTestCtx, io) == 256 &&
                   offsetof(KsTestCtx, aux) == 4352 && offsetof(KsTestCtx, saved) == 5376,
               "KsTestCtx ABI mismatch with capstone_ks_test_leaves.aln");

static inline u64 ks_rdtsc_serialized(void) {
    u32 lo = 0, hi = 0;
    __asm__ volatile("lfence\n\trdtsc\n\tlfence" : "=a"(lo), "=d"(hi) :: "memory");
    return ((u64)hi << 32) | (u64)lo;
}

static void ks_test_halt(int pass, const char *tag) {
    print(pass ? "CAPSTONE_V21_TEST PASS " : "CAPSTONE_V21_TEST FAIL ");
    print(tag);
    print("\n");
    __asm__ volatile("outw %0, %1" :: "a"((u16)0x2000), "Nd"((u16)G_SHUTDOWN_PORT));
    for (;;) __asm__ volatile("hlt");
}

static void ks_run_script(u64 mode, u64 rel_svn) {
    static KsTestCtx ctx;
    kkeystore_init_root(rel_svn);
    ks_zero(&ctx, sizeof ctx);
    ctx.mode = mode;
    ctx.rel_svn = rel_svn;
    for (;;) {
        ctx.eff_svn = g_tpm_effective_svn;
        ctx.nv_writes = g_tpm_nv_write_count;
        i64 act = ks_test_leaf_step((u8 *)&ctx, sizeof ctx, (u8 *)&g_ks, sizeof g_ks,
                                    (const u8 *)g_ks_caps, sizeof g_ks_caps);
        if (act == 0) ks_test_halt(1, (const char *)ctx.tag);
        if (act < 0) ks_test_halt(0, ctx.tag[0] ? (const char *)ctx.tag : "ks_script_fail");
        if (act == 1) {
            u64 va = (ctx.a4 == 0) ? (u64)ctx.io : (ctx.a4 == 1 ? (u64)g_aosk_r3_key : ctx.a4);
            ctx.last_rc = kkeystore_syscall((unsigned)ctx.a0, (u32)(ctx.a1 >> 32), 1ULL, ctx.a2,
                                            ctx.a1 & 0xFFFFFFFFULL, 0, 0, va, ctx.a3, &ctx.last_rdx);
        } else if (act == 2) {
            ctx.last_rc = cap_aes256_gcm_siv_seal(ctx.aux + 512, ctx.aux + 544, ctx.a0 ? ctx.aux + 560 : NULL, ctx.a0,
                                                  ctx.aux + 624, ctx.a1, ctx.aux + 752, ctx.aux + 880);
        } else if (act == 3) {
            ctx.last_rc = cap_aes256_gcm_siv_open(ctx.aux + 512, ctx.aux + 544, ctx.a0 ? ctx.aux + 560 : NULL, ctx.a0,
                                                  ctx.aux + 752, ctx.a1, ctx.aux + 880, ctx.aux + 896);
        } else if (act == 4) {
            ctx.last_rc = blk_kernel_rw4k_timeout(ctx.a0, ctx.io, (int)ctx.a1, 500);
        } else if (act == 5) {
            ctx.last_rc = kkeystore_r3_write_admit((u32)ctx.a0);
            if (ctx.a1 && ctx.last_rc) kkeystore_r3_write_done();
        } else if (act == 6) {
            ctx.last_rc = ktpm_try_unseal_post_stage1();
        } else if (act == 7) {
            ctx.last_rc = kkeystore_on_dom_cut2((u32)ctx.a0, ctx.a1);
            ctx.last_rdx = (u64)kkeystore_reap_step();
        } else if (act == 8) {
            kkeystore_on_dom_cut1((u32)ctx.a0, ctx.a1);
            ctx.last_rc = 0;
        } else if (act == 9) {
            ctx.last_rc = (i64)cap_test_set_health_state((u32)ctx.a0);
        } else if (act == 10) {
            __atomic_store_n(&g_ks_op_mutex, (u32)ctx.a0, __ATOMIC_RELEASE);
            ctx.last_rc = 0;
        } else if (act == 11) {
            ctx.last_rc = kkeystore_stage1_verify_sigs((int)ctx.a0, ctx.a1, ctx.a2, (const u64 *)ctx.io, (int)ctx.a3);
        } else if (act == 12) {
            ctx.last_rc = aosk_seal_sector(g_aosk_r3_key, STORE_REGION3, ctx.a0, ctx.a0, (u32)ctx.a1, (u32)ctx.a2, 0u, (u32)ctx.a3, ctx.io, ctx.saved[7]);
        } else if (act == 13) {
            ctx.last_rc = aosk_unseal_sector(g_aosk_r3_key, STORE_REGION3, ctx.saved[7], NULL, ctx.io);
        } else if (act == 14) {
            ctx.last_rc = aosk_anchor_wellformed(ctx.io);
        } else if (act == 15) {
            u64 rf = spin_lock_irqsave(&frame_lock);
            ctx.last_rc = ks_st_op(2, (i64)ctx.a0, 0);
            spin_unlock_irqrestore(&frame_lock, rf);
        } else if (act == 16) {
            ctx.last_rc = cap_sha256(ctx.aux + ctx.a0, (i64)ctx.a1, ctx.aux + ctx.a2, 32, ctx.aux, 512);
        } else if (act == 17) {
            if (ctx.a0 == 0) ctx.last_rc = ktpm_fresh_read(ctx.aux);
            else if (ctx.a0 == 4) {
                print("CAP_B4_CYCLES ctr_read=");
                num(ctx.a1 / 15ULL);
                print(" seal_4k=");
                num(ctx.a2 / 15ULL);
                print(" fresh_commit=");
                num(ctx.a3 / 15ULL);
                print("\n");
            } else {
                u64 t0 = ks_rdtsc_serialized(), tmp = 0;
                i64 rc = (ctx.a0 == 1) ? kkeystore_syscall(ST_ND, 2u, 1ULL, (1ULL << 32), KS_OP_COUNTER_READ, 0, 0, (u64)ctx.aux + 128, 8, &tmp)
                       : (ctx.a0 == 2) ? aosk_seal_sector(g_aosk_r3_key, STORE_REGION3, 1ULL, 1ULL, (u32)ctx.a1, (u32)ctx.a1, 0u, 4032u, ctx.io, ctx.saved[0])
                                       : ktpm_fresh_write(ctx.aux);
                ctx.last_rc = (rc == 0) ? (i64)(ks_rdtsc_serialized() - t0) : -1;
            }
        }
    }
}

void kkeystore_run_v21_test(u64 test_mode, u64 rel_svn) { ks_run_script(test_mode, rel_svn); }

void kkeystore_run_v21_genesis_crash_setup(u64 rel_svn) { ks_run_script(200u, rel_svn); }
void kkeystore_run_v21_gen1_sb_crash_setup(u64 rel_svn) { ks_run_script(201u, rel_svn); }

static i64 ks_t_q_locked(i64 op, i64 arg) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    i64 v = ks_test_leaf_query((u8 *)&g_ks, sizeof g_ks, op, arg);
    spin_unlock_irqrestore(&frame_lock, rf);
    return v;
}
int kkeystore_test_r3_tx_write_valid(u32 rel_lba) { return (int)ks_t_q_locked(0, (i64)rel_lba); }
int kkeystore_test_r3_disk_slot_valid(u32 slot_idx) { return (int)ks_t_q_locked(1, (i64)slot_idx); }
u64 kkeystore_test_cur_gen(void) { return (u64)ks_test_leaf_query((u8 *)&g_ks, sizeof g_ks, 2, 0); }
void kkeystore_test_reset_bitmap_ready(void) { (void)ks_t_q_locked(3, 0); }
u64 kkeystore_test_tx_token(void) { return (u64)ks_test_leaf_query((u8 *)&g_ks, sizeof g_ks, 4, 0); }
int kkeystore_test_bitmap_ready(void) { return (int)ks_t_q_locked(5, 0); }
u64 kkeystore_test_reap_pending(void) { return __atomic_load_n(&g_aosk_reap_pending_gen, __ATOMIC_ACQUIRE); }

u64 kkeystore_test_mint_files_cap(u64 fgen) {
    u8 req[32];
    ks_zero(req, sizeof req);
    ks_wr_le32(req + 0, 3u);
    ks_wr_le32(req + 4, KS_OP_MASK_R3);
    ks_cpy(req + 16, STORE_REGION3, 16u);
    u64 prf = spin_lock_irqsave(&permit_lock);
    i64 c = ks_leaf_cap_mint_direct((u8 *)g_ks_caps, sizeof g_ks_caps, req, sizeof req,
                                    (i64)(0xFFFFFFFFULL << 32), (i64)fgen);
    spin_unlock_irqrestore(&permit_lock, prf);
    return c >= 0 ? (u64)c : 0ULL;
}
#endif
