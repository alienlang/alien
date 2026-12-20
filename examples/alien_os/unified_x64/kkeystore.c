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

/* --- Freestanding Typed Alien-S Keystore & AOSK Leaf Prototypes (capstone_ks_leaves.aln) --- */
extern i64 ks_leaf_ct_eq(const u8 *a, i64 alen, const u8 *b, i64 blen);
extern i64 ks_leaf_is_zero(const u8 *a, i64 alen);
extern i64 ks_zero_range(u8 *buf, i64 blen, i64 off, i64 n);
extern i64 ks_leaf_anchor_wellformed(const u8 *a, i64 alen);
extern i64 ks_leaf_encode_reconcile(const u8 *anc, i64 alen, u8 *out, i64 olen);
extern i64 ks_leaf_anchor_step(const u8 *cur, i64 clen, u8 *nxt, i64 nlen, i64 ka1, i64 a0);
extern i64 ks_leaf_seal_prep(const u8 *inb, i64 ilen, const u8 *pt, i64 ptlen, u8 *out, i64 olen);
extern i64 ks_leaf_unseal_prep(const u8 *sec, i64 slen, const u8 *uuid, i64 ulen, u8 *out, i64 olen);
extern i64 ks_leaf_parse_manifest(const u8 *pt, i64 plen, i64 exp_gen, i64 is_man2, u8 *man, i64 mlen);
extern i64 ks_leaf_serialize_man2(const u8 *man, i64 mlen, u8 *pt, i64 plen);
extern i64 ks_leaf_cap_tree(u8 *caps, i64 clen, i64 op, i64 a0, i64 a1, i64 a2);
extern i64 ks_leaf_r3_on_blk_write(const u8 *sec, i64 slen, const u8 *sha, i64 shlen, u8 *wr, i64 wlen);
extern i64 ks_leaf_manifest_lba_span(const u8 *man, i64 mlen);
extern i64 ks_leaf_check_preloaded_blk(const u8 *sm, i64 slen, const u8 *db_sec, i64 dlen, i64 s);
extern i64 ks_leaf_cap_auth(u8 *caps, i64 clen, i64 ks_cap, i64 cdom, i64 cgen);
extern i64 ks_leaf_cap_init_root(u8 *caps, i64 clen, i64 mask);
extern i64 ks_leaf_cap_mint_direct(u8 *caps, i64 clen, const u8 *req, i64 rlen, i64 pinfo, i64 tgt_gen);
extern i64 ks_leaf_cap_revoke_op(u8 *caps, i64 clen, i64 mode, i64 a0, i64 a1);
extern i64 ks_leaf_build_admit_args(const u8 *cap, i64 clen, const u8 *p, i64 plen, u8 *out, i64 olen);
extern i64 ks_leaf_pack_sig_args(const u8 *ents, i64 elen, const u8 *hdr, i64 hlen, u8 *out, i64 olen);
extern i64 ks_leaf_check_counter_adv(const u8 *req, i64 rlen, u8 *admit, i64 alen, i64 aosu1, i64 eff);
extern i64 ks_leaf_check_reserve_req(const u8 *req, i64 rlen, const u8 *anc, i64 alen);
extern i64 ks_leaf_tx_seal_check(u8 *tx, i64 tlen, const u8 *req, i64 rlen, i64 cdom, i64 cgen);
extern i64 ks_leaf_tx_seal_record(u8 *tx, i64 tlen, const u8 *sec, i64 slen, const u8 *sha_lba, i64 shlen);
extern i64 ks_leaf_check_mint_req(const u8 *req, i64 rlen, const u8 *cap, i64 clen, u8 *admit, i64 alen);
extern i64 ks_leaf_tx_check_owner(const u8 *tx, i64 tlen, const u8 *req, i64 rlen, i64 cdom, i64 cgen);
extern i64 ks_leaf_check_anchor_op(const u8 *anc, i64 alen, i64 op, i64 ngen);
extern i64 ks_leaf_pack_c8_args(i64 dgen, i64 agen, i64 flags, u8 *out, i64 olen);
extern i64 ks_leaf_aead_prep(u8 *ws, i64 wlen, const u8 *key, i64 klen, const u8 *nonce, i64 nlen);
extern i64 ks_leaf_op_spec(i64 op, i64 bm_rdy, i64 tx_act, i64 va_nz, i64 blen);
extern i64 ks_leaf_check_user_range(i64 va, i64 blen, i64 u_lo, i64 u_hi);
extern i64 ks_leaf_preload_hdr_ok(const u8 *sec, i64 slen, const u8 *hdr, i64 hlen, i64 slot_idx);
extern i64 ks_leaf_tx_stage_anchor(const u8 *anc, i64 alen, u8 *tx, i64 tlen, i64 ngen);
extern i64 ks_leaf_r3_state_op(u8 *st, i64 slen, i64 op, i64 a0, i64 a1);
extern i64 ks_leaf_stage_check_st(const u8 *st, i64 slen, const u8 *req, i64 rlen, i64 cdom, i64 cgen);
extern i64 ks_leaf_stage_verify_r3(u8 *st, i64 slen, const u8 *sb_pt, i64 plen, const u8 *hdr, i64 hlen);
extern i64 ks_leaf_reserve_commit_rsp(u8 *st, i64 slen, const u8 *nanc, i64 alen, u8 *rsp, i64 rlen);
extern i64 ks_leaf_unseal_member_st(const u8 *st, i64 slen, const u8 *meta, i64 mlen);
extern i64 ks_leaf_apply_tx_st(u8 *st, i64 slen, i64 mlba);
#ifdef CAPSTONE_W1_TESTS
extern i64 ks_test_leaf_step(u8 *ctx, i64 clen, u8 *st, i64 slen, const u8 *caps, i64 caplen);
extern i64 ks_test_leaf_query(u8 *st, i64 slen, i64 op, i64 arg);
#endif
_Static_assert(AOSK_PEND_NONE == 0u && AOSK_PEND_STAGED == 2u && ST_ND == 16 &&
                   AOS_EPERM == -1 && AOS_EFAULT == -14 && AOS_EBUSY == -16 && AOS_EINVAL == -22 &&
                   AOS_ESTALE == -117 && AOS_EREVOKED == -118 && AOS_EAOSK_STALE == -121 && AOS_EKEY_SEALED == -123,
               "AOSK/AOS constants ABI mismatch with capstone_ks*_leaves.aln");

/* --- Freestanding Typed Alien-S AES-256-GCM-SIV + POLYVAL Prototypes (capstone_ks_aead_leaves.aln) --- */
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
static inline void ks_wr_le64(u8 *p, u64 v) { __builtin_memcpy(p, &v, 8); }

/* --- Constant-Time AES-256-GCM-SIV + POLYVAL via Freestanding Typed Alien-S Leaves --- */
static int ks_aead_run(const u8 key[32], const u8 nonce[12], const u8 *aad, u64 aad_len,
                       const u8 *src, u64 len, u8 *dst, u8 *tag, int is_open) {
    /* RFC 8452 Section 4: plaintext/ciphertext and AAD lengths must each be <= 2^36 bytes; reject NULL with nonzero length. */
    if (!key || !nonce || !tag || len > (1ULL << 36) || aad_len > (1ULL << 36)) return -1;
    if ((aad_len > 0 && !aad) || (len > 0 && (!src || !dst))) return -1;
    u8 ws[2048];
    if (ks_leaf_aead_prep(ws, sizeof ws, key, 32, nonce, 12) != 0) return -1;
    if (is_open) ks_cpy(ws + 48, tag, 16);
    const u8 *ap = aad_len ? aad : ws, *sp = len ? src : ws;
    u8 *dp = len ? dst : ws;
    if (ks_aead_init(ws, sizeof ws) != 0) {
        ks_zero(ws, sizeof ws);
        return -1;
    }
    if (is_open) {
        if (ks_aead_ctr_run(ws, sizeof ws, sp, (i64)len, dp, (i64)len) != 0) {
            ks_zero(ws, sizeof ws);
            return -1;
        }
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
    u32 owner_dom;
    u32 owner_gen;
    u32 slot_epoch;
    u32 parent_slot;
    u32 parent_epoch;
    u8  store_id[16];
    u32 op_mask;
    u32 flags;
    u8  live;
    u8  retired;
} KeystoreCapRecord;

#define CAP_R3_MANIFEST_SLOT_A 8208ULL /* Region-3 block 0 (odd generations) */
#define CAP_R3_MANIFEST_SLOT_B 8216ULL /* Region-3 block 1 (even generations) */
#define AOSK_MANIFEST_BSEQ 0xFFFFFFu   /* Disjoint from all data/SB block_seq [0..255] */
static inline u64 aosk_manifest_disk_sec(u64 gen) {
    return (gen & 1ULL) ? CAP_R3_MANIFEST_SLOT_A : CAP_R3_MANIFEST_SLOT_B;
}

typedef struct {
    u64 seq_gen[256];
    u8  seq_lba[256];
    u32 seq_wctr[256];
    u8  seq_tag[256][16];
    u32 mirror_lba;
    u32 _pad;
} AoskManifest;

typedef struct {
    u32 bseq;
    u32 wctr;
    u8  tag[16];
    u8  sha256[32];
} AoskTxSealRec;

typedef struct {
    u64 tx_seq;
    u64 tx_token;
    u64 tx_gen;
    u64 owner_gen;
    u32 owner_dom;
    u32 seal_open;
    u32 next_wctr;
    u32 limit_wctr;
    u32 old_floor;
    u32 seal_count;
    u64 sealed_mask[4];
    u8  sealed_lba[256];
    u32 sealed_wctr[256];
    u8  sealed_tag[256][16];
    AoskTxSealRec seal_log[64];
} AoskTxState;

typedef struct {
    u64 fgen;
    u64 bgen;
    u32 bseq;
    u32 wctr;
    u32 plen;
    u16 flags;
    u16 _pad;
} AoskSecHdr;

typedef struct {
    u8  written;
    u8  flushed;
    u32 bseq;
    u32 wctr;
    u64 fgen;
    u64 bgen;
    u8  tag[16];
    u8  sha256[32];
} AoskTxWriteRec;

/* Unified Region-3 CoW state operated on directly by Typed Alien-S leaves.
 * Authoritative per-sequence manifest (256 entries: generation + physical Region-3 LBA) is persisted across
 * alternating A/B AES-256-GCM-SIV sealed AOSKMAN1 sectors (NEVER overwriting cur_man before TPM_H_FRESH advances),
 * making COMMIT crash-safe at every cut; tx.seal_log (<= 64 blocks/reservation) preserves R9-01 binding. */
typedef struct {
    u64 live_bm[4];
    u64 staged_bm[4];
    u64 tx_alloc_bm[4];
    u8  disk_slot_valid[2];
    u8  disk_slot_flushed[2];
    u8  slot_blocks_verified[2];
    u8  bitmap_ready;
    u8  write_frozen;
    u32 inflight_writes;
    u32 _pad;
    u8  cur_anchor[112];
    AoskManifest cur_man;
    AoskManifest staged_man;
    AoskTxState  tx;
    AoskTxWriteRec tx_writes[256];
} KsR3State;

_Static_assert(AOSK_PEND_NONE == 0u && AOSK_PEND_STAGED == 2u,
               "AOSK_PEND constants ABI mismatch with capstone_ks_leaves.aln");
_Static_assert(sizeof(KeystoreCapRecord) == 56 && sizeof(AoskManifest) == 7432 &&
                   sizeof(AoskTxSealRec) == 56 && sizeof(AoskTxState) == 9048 &&
                   sizeof(AoskSecHdr) == 32 && sizeof(AoskTxWriteRec) == 80 &&
                   sizeof(KsR3State) == 44616 &&
                   offsetof(KsR3State, staged_bm) == 32 && offsetof(KsR3State, tx_alloc_bm) == 64 &&
                   offsetof(KsR3State, disk_slot_valid) == 96 && offsetof(KsR3State, disk_slot_flushed) == 98 &&
                   offsetof(KsR3State, slot_blocks_verified) == 100 && offsetof(KsR3State, bitmap_ready) == 102 &&
                   offsetof(KsR3State, write_frozen) == 103 && offsetof(KsR3State, inflight_writes) == 104 &&
                   offsetof(KsR3State, cur_anchor) == 112 && offsetof(KsR3State, cur_man) == 224 &&
                   offsetof(KsR3State, staged_man) == 7656 && offsetof(KsR3State, tx) == 15088 &&
                   offsetof(KsR3State, tx_writes) == 24136 &&
                   offsetof(AoskTxState, tx_token) == 8 && offsetof(AoskTxState, tx_gen) == 16 &&
                   offsetof(AoskTxState, owner_gen) == 24 && offsetof(AoskTxState, owner_dom) == 32 &&
                   offsetof(AoskTxState, seal_open) == 36 && offsetof(AoskTxState, next_wctr) == 40 &&
                   offsetof(AoskTxState, limit_wctr) == 44 && offsetof(AoskTxState, old_floor) == 48 &&
                   offsetof(AoskTxState, seal_count) == 52 && offsetof(AoskTxState, sealed_mask) == 56 &&
                   offsetof(AoskTxState, sealed_lba) == 88 && offsetof(AoskTxState, sealed_wctr) == 344 &&
                   offsetof(AoskTxState, sealed_tag) == 1368 && offsetof(AoskTxState, seal_log) == 5464 &&
                   offsetof(AoskSecHdr, fgen) == 0 && offsetof(AoskSecHdr, bgen) == 8 &&
                   offsetof(AoskSecHdr, bseq) == 16 && offsetof(AoskSecHdr, wctr) == 20 &&
                   offsetof(AoskSecHdr, plen) == 24 && offsetof(AoskSecHdr, flags) == 28,
               "KsR3State / Keystore struct ABI mismatch with capstone_ks*_leaves.aln");

static volatile u32 g_ks_op_mutex = 0;
static KeystoreCapRecord g_ks_caps[32];
static u64 g_aosu1_svn = 1;
static const u8 STORE_REGION3[16] = { 'A','O','S','K','R','E','G','I','O','N','3',0,0,0,0,1 };
static u8 g_aosk_r3_key[32];
static u8 g_r3_disk_slot[2][4096];
static KsR3State g_ks;
static u64 g_aosk_reap_pending_gen = 0;
static u64 g_dom_ks_dead_gen[16];

static i64 ks_st_op(i64 op, i64 a0, i64 a1) {
    return ks_leaf_r3_state_op((u8 *)&g_ks, sizeof g_ks, op, a0, a1);
}
static int ks_is_dom_dead(u32 dom, u64 gen) {
    return (dom < 16u && gen <= __atomic_load_n(&g_dom_ks_dead_gen[dom], __ATOMIC_ACQUIRE));
}
static void aosk_gen1_empty_root(u8 out[32]) { ktpm_sha256_pub("AOSK-GEN1-EMPTY-V1", 18, out); }
static int ks_mutex_trylock(void) { return __atomic_exchange_n(&g_ks_op_mutex, 1u, __ATOMIC_ACQUIRE) == 0u; }
static void ks_mutex_unlock(void) { __atomic_store_n(&g_ks_op_mutex, 0u, __ATOMIC_RELEASE); }

/* --- Canonical 112-byte TPM_H_FRESH Anchor & AOSKBLK1 Framing via Typed Alien-S Leaves --- */
int aosk_anchor_wellformed(const u8 a[112]) { return ks_leaf_anchor_wellformed(a, 112) == 1; }
static void aosk_anchor_next(const u8 cur[112], u8 nxt[112], u32 kind, u64 a0, u32 a1) {
    ks_leaf_anchor_step(cur, 112, nxt, 112, (i64)(((u64)kind << 32) | (u64)a1), (i64)a0);
}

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
    ks_zero(prep, sizeof prep); ks_zero(tag, sizeof tag);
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
    int ok = 0;
    AoskSecHdr sh;
    if (cap_sha256(sec, 4096, got_root, 32, sc, sizeof sc) == 0 && ks_ct_eq(got_root, expected_root, 32) &&
        aosk_unseal_sector(g_aosk_r3_key, STORE_REGION3, sec, &sh, pt) == 0 &&
        sh.fgen == expected_gen && sh.bgen == expected_gen && sh.flags == 1u &&
        (sh.bseq == 0u || sh.bseq == AOSK_MANIFEST_BSEQ)) {
        ok = ks_leaf_parse_manifest(pt, (i64)sh.plen, (i64)expected_gen, sh.bseq == AOSK_MANIFEST_BSEQ ? 1 : 0,
                                    (u8 *)out_m, sizeof *out_m) == 1;
    }
    ks_zero(pt, sizeof pt); ks_zero(got_root, sizeof got_root); ks_zero(sc, sizeof sc);
    return ok;
}

void kkeystore_bind_init_gen(u64 init_gen) { g_ks_caps[0].owner_gen = (u32)init_gen; }

void kkeystore_stage1_preload_r3(void) {
    (void)ks_st_op(14, 0, 0);
    static u8 pt[4032], db_sec[4096], db_pt[4032];
    static AoskManifest sm;
    if (blk_kernel_read_timeout(CAP_R3_MANIFEST_SLOT_A, 8192ULL, 500) == 0) {
        ks_cpy(g_r3_disk_slot[0], (const u8 *)(uintptr_t)G_DMA_STAGE, 4096);
        ks_cpy(g_r3_disk_slot[1], (const u8 *)(uintptr_t)(G_DMA_STAGE + 4096ULL), 4096);
        g_ks.disk_slot_valid[0] = g_ks.disk_slot_valid[1] = 1u;
        g_ks.disk_slot_flushed[0] = g_ks.disk_slot_flushed[1] = 1u;
    } else {
        for (u32 si = 0; si < 2u; si++) {
            u64 sec_no = (si == 0u) ? CAP_R3_MANIFEST_SLOT_A : CAP_R3_MANIFEST_SLOT_B;
            if (blk_kernel_rw4k_timeout(sec_no, g_r3_disk_slot[si], 0, 500) == 0)
                g_ks.disk_slot_valid[si] = g_ks.disk_slot_flushed[si] = 1u;
        }
    }
    for (u32 slot_idx = 0; slot_idx < 2u; slot_idx++) {
        AoskSecHdr sh;
        if (!g_ks.disk_slot_valid[slot_idx] ||
            aosk_unseal_sector(g_aosk_r3_key, STORE_REGION3, g_r3_disk_slot[slot_idx], &sh, pt) != 0 ||
            ks_leaf_preload_hdr_ok(g_r3_disk_slot[slot_idx], 8, (const u8 *)&sh, sizeof sh, (i64)slot_idx) != 1 ||
            ks_leaf_parse_manifest(pt, (i64)sh.plen, (i64)sh.fgen, 0, (u8 *)&sm, sizeof sm) != 1)
            continue;
        u64 span = (u64)ks_leaf_manifest_lba_span((const u8 *)&sm, sizeof sm);
        u32 live_cnt = (u32)(span >> 32), min_lba = (u32)((span >> 16) & 0xFFFFu), max_lba = (u32)(span & 0xFFFFu);
        int all_ok = 1, batch_ok = 0;
        if (live_cnt > 1u && max_lba >= min_lba &&
            ((u64)(max_lba - min_lba + 1u) * 4096ULL) <= G_DMA_STAGE_LEN &&
            blk_kernel_read_timeout(CAP_R3_MANIFEST_SLOT_A + (u64)min_lba * 8ULL,
                                    (u64)(max_lba - min_lba + 1u) * 4096ULL, 500) == 0)
            batch_ok = 1;
        for (u32 s = 1u; all_ok && s < 256u; s++) {
            if (sm.seq_gen[s] == 0ULL) continue;
            if (batch_ok)
                ks_cpy(db_sec, (const u8 *)(uintptr_t)(G_DMA_STAGE + (u64)(sm.seq_lba[s] - min_lba) * 4096ULL), 4096);
            else if (blk_kernel_rw4k_timeout(CAP_R3_MANIFEST_SLOT_A + (u64)sm.seq_lba[s] * 8ULL, db_sec, 0, 500) != 0) {
                all_ok = 0; break;
            }
            if (aosk_unseal_sector(g_aosk_r3_key, STORE_REGION3, db_sec, NULL, db_pt) != 0 ||
                ks_leaf_check_preloaded_blk((const u8 *)&sm, sizeof sm, db_sec, 64, (i64)s) != 1)
                all_ok = 0;
        }
        if (all_ok) g_ks.slot_blocks_verified[slot_idx] = 1u;
    }
    ks_zero(pt, sizeof pt); ks_zero(db_sec, sizeof db_sec); ks_zero(db_pt, sizeof db_pt);
    ks_zero(&sm, sizeof sm);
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
        g_ks.disk_slot_flushed[rel_lba] = 0u;
        g_ks.slot_blocks_verified[rel_lba] = 0u;
    }
    g_ks.tx_writes[rel_lba] = tmp;
    spin_unlock_irqrestore(&frame_lock, rf);
    ks_zero(sha, sizeof sha); ks_zero(sc, sizeof sc);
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
    int ok = 0;
    i64 plen = ks_leaf_serialize_man2((const u8 *)m, sizeof *m, pt, sizeof pt);
    if (plen > 0 &&
        aosk_seal_sector(g_aosk_r3_key, STORE_REGION3, gen, gen, AOSK_MANIFEST_BSEQ, wctr, 1u, (u32)plen, pt, sec) == 0 &&
        cap_sha256(sec, 4096, out_root, 32, sc, sizeof sc) == 0) {
        ok = (blk_kernel_rw4k_timeout(disk_sector, sec, 1, 500) == 0);
    }
    ks_zero(pt, sizeof pt); ks_zero(sec, sizeof sec); ks_zero(sc, sizeof sc);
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
        aosk_anchor_next(cur, next, 8u, 0, 0);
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

/* Called under SchedLock inside cut1_end_locked; monotonically tracks dying generation. */
void kkeystore_on_dom_cut1(u32 dom, u64 dying_gen) {
    if (dom < 16u && dying_gen > g_dom_ks_dead_gen[dom])
        __atomic_store_n(&g_dom_ks_dead_gen[dom], dying_gen, __ATOMIC_RELEASE);
}

/* Freeze Region-3 writes and verify g_ks.inflight_writes == 0 BEFORE aborting the pending AOSK tx. */
static int kkeystore_finish_files_cut2_locked(u64 dying_gen) {
    {
        u64 rf = spin_lock_irqsave(&frame_lock);
        g_ks.write_frozen = 1;
        int infl = (g_ks.inflight_writes != 0);
        spin_unlock_irqrestore(&frame_lock, rf);
        if (infl) return 0;
    }
    if (g_ks.tx.tx_token != 0 && g_ks.tx.owner_dom == 3u && g_ks.tx.owner_gen <= dying_gen) {
        /* Opus M-3 invariant: current CPU MUST NEVER hold lifecycle_lock across TPM CRB I/O! */
#ifdef CAPSTONE_W1_TESTS
        if (__atomic_load_n(&g_lifecycle_lock_owner, __ATOMIC_ACQUIRE) == (int)cpu_id())
            panic("M-3: lifecycle_lock held across TPM CRB abort");
#endif
        /* L3: never hold IRQs off on BSP across TPM CRB waits during reaper! */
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
    if (pend == 0ULL) return 0;
    if (!ks_mutex_trylock()) return 1;
    pend = __atomic_load_n(&g_aosk_reap_pending_gen, __ATOMIC_ACQUIRE);
    if (pend == 0ULL) {
        ks_mutex_unlock();
        return 0;
    }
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
    /* Strict lock order (V2.1 §2.3): hold FrameLock -> PermitLock -> SchedLock across
     * Pass 0 (to_user: validate every destination page is mapped & writable BEFORE any store) and Pass 1. */
    u64 frf = spin_lock_irqsave(&frame_lock);
    u64 prf = spin_lock_irqsave(&permit_lock);
    u64 srf = spin_lock_irqsave(&sched_lock);
    int ok = !ks_is_dom_dead(caller_dom, caller_gen) && cap_dom_is_live_slot(caller_slot) &&
             doms[caller_slot].dom_id == caller_dom && doms[caller_slot].dom_gen == caller_gen;
    u8 *pt = ok ? dom_pt(caller_slot) : 0;
    for (int pass = to_user ? 0 : 1; pass < 2 && ok; pass++) {
        for (u64 done = 0; ok && done < len;) {
            u64 cur_va = buf_va + done;
            u64 pg = cur_va & ~(PG - 1ULL);
            u64 off = cur_va & (PG - 1ULL);
            u64 chunk = (PG - off < len - done) ? (PG - off) : (len - done);
            i64 pa = upt_lookup(pt, PG, (i64)pg, to_user);
            if (pa < 0) {
                ok = 0;
                break;
            }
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

/* --- Stage-1 Signature Conjunction & Syscall Helpers --- */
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

static int aosk_c8_fresh_admit(u64 disk_gen, u64 anchor_gen, int root_match, int blocks_valid) {
    u8 c8_args[80];
    i64 fl = (root_match ? 1 : 0) | (blocks_valid ? 2 : 0) | (g_tpm_frozen ? 4 : 0);
    return ks_leaf_pack_c8_args((i64)disk_gen, (i64)anchor_gen, fl, c8_args, sizeof c8_args) == 0 &&
           cap_aosk_fresh_admit(c8_args, sizeof c8_args) == 1;
}

static i64 ks_done(i64 rc, u64 req_z, u64 rsp_z, u64 *rdx_out, u64 out_code) {
    if (req_z) ks_zero(g_ks_req_buf, req_z);
    if (rsp_z) ks_zero(g_ks_rsp_buf, rsp_z);
    if (rdx_out && out_code != ~0ULL) *rdx_out = out_code;
    ks_mutex_unlock();
    return rc;
}

static i64 ks_freeze_fail(i64 rc, u64 req_z, u64 *rdx_out) {
    g_tpm_frozen = 1;
    u64 rf = spin_lock_irqsave(&frame_lock);
    (void)ks_st_op(10, 0, 0);
    spin_unlock_irqrestore(&frame_lock, rf);
    return ks_done(rc, req_z, 0, rdx_out, BOOT_ERR_INDET);
}

static i64 ks_read_anchor_checked(u8 anchor[112], int dist_tamper) {
    if (ktpm_fresh_read(anchor) != 0) {
        g_tpm_frozen = 1;
        return AOS_ETPM_FAULT;
    }
    if (!aosk_anchor_wellformed(anchor)) {
        g_tpm_frozen = 1;
        return dist_tamper ? AOS_ETPM_TAMPER : AOS_ETPM_FAULT;
    }
    return 0;
}

static int ks_write_anchor_checked(const u8 pre[112], const u8 post[112]) {
    int settled = 0;
    if (ktpm_fresh_write_settled(pre, post, &settled) != 0) {
        g_tpm_frozen = 1;
        return 0;
    }
    return 1;
}

static i64 ks_finish_out(unsigned caller_slot, u32 caller_dom, u64 caller_gen, u64 buf_va,
                         u64 req_z, u64 rsp_len, u64 *rdx_out, u64 ok_code, u64 fault_code) {
    if (!ks_copy_user(caller_slot, caller_dom, caller_gen, buf_va, g_ks_rsp_buf, rsp_len, 1))
        return ks_done(AOS_EFAULT, req_z, rsp_len, fault_code != ~0ULL ? rdx_out : 0, fault_code);
    return ks_done(0, req_z, rsp_len, rdx_out, ok_code);
}

static i64 ks_freeze_and_drain_r3(void) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    if (g_ks.write_frozen) {
        spin_unlock_irqrestore(&frame_lock, rf);
        return AOS_EAOSK_STALE;
    }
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

/* --- SYS_KEYSTORE_OP (27) Dispatcher --- */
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

    KeystoreCapRecord cap_snap;
    ks_zero(&cap_snap, sizeof cap_snap);
    i64 auth_slot;
    {
        u64 prf = spin_lock_irqsave(&permit_lock);
        auth_slot = ks_leaf_cap_auth((u8 *)g_ks_caps, sizeof g_ks_caps, (i64)ks_cap, (i64)caller_dom, (i64)caller_gen);
        if (auth_slot >= 0) cap_snap = g_ks_caps[auth_slot];
        spin_unlock_irqrestore(&permit_lock, prf);
    }
    if (auth_slot < 0) return ks_done((auth_slot == -1) ? AOS_EREVOKED : AOS_EPERM, 0, 0, 0, ~0ULL);
    u32 slot = (u32)auth_slot, bm_ready_snap = 0;
    {
        u64 rf = spin_lock_irqsave(&frame_lock);
        bm_ready_snap = g_ks.bitmap_ready;
        spin_unlock_irqrestore(&frame_lock, rf);
    }

    u8 admit_args[184];
    u64 ap[6] = {
        op, caller_dom, caller_gen, bm_ready_snap ? 1ULL : 0ULL, g_ks.tx.tx_token != 0 ? 1ULL : 0ULL,
        (g_tpm_frozen ? 1ULL : 0ULL) | (ks_is_dom_dead(caller_dom, caller_gen) ? 2ULL : 0ULL)
    };
    if (ks_leaf_build_admit_args((const u8 *)&cap_snap, sizeof cap_snap, (const u8 *)ap, sizeof ap,
                                 admit_args, sizeof admit_args) != 0)
        return ks_done(AOS_EPERM, 0, 0, 0, ~0ULL);

    i64 spec = ks_leaf_op_spec((i64)op, bm_ready_snap ? 1 : 0, g_ks.tx.tx_token != 0 ? 1 : 0, buf_va != 0 ? 1 : 0,
                               (i64)buf_len);
    if (spec < 0) return ks_done(spec == -1 ? AOS_EINVAL : AOS_EBUSY, 0, 0, 0, ~0ULL);
    if ((spec & 1) && cap_ks_op_admit(admit_args, sizeof admit_args) != 1)
        return ks_done(AOS_EPERM, 0, 0, 0, ~0ULL);
    if ((spec & 2) && bm_ready_snap != 1) return ks_done(AOS_EBUSY, 0, 0, 0, ~0ULL);
    u64 in_len = (u64)(spec >> 16);
    if (in_len > 0 && !ks_copy_user(caller_slot, caller_dom, caller_gen, buf_va, g_ks_req_buf, in_len, 0))
        return ks_done(AOS_EFAULT, 0, 0, 0, ~0ULL);

    if (op == KS_OP_COUNTER_READ) {
        ks_wr_le64(g_ks_rsp_buf, g_tpm_effective_svn);
        return ks_finish_out(caller_slot, caller_dom, caller_gen, buf_va, 0, 8, rdx_out, BOOT_OK, ~0ULL);
    }

    if (op == KS_OP_COUNTER_ADVANCE) {
        i64 delta = ks_leaf_check_counter_adv(g_ks_req_buf, 8, admit_args, sizeof admit_args,
                                              (i64)g_aosu1_svn, (i64)g_tpm_effective_svn);
        if (delta < 0 || cap_ks_op_admit(admit_args, sizeof admit_args) != 1)
            return ks_done(AOS_EPERM, 8, 0, 0, ~0ULL);
        if (delta == 0) {
            ks_wr_le64(g_ks_rsp_buf, g_tpm_effective_svn);
            return ks_finish_out(caller_slot, caller_dom, caller_gen, buf_va, 8, 8, rdx_out, BOOT_OK, ~0ULL);
        }
        if (!cap_health_begin_advance()) return ks_done(AOS_EPERM, 8, 0, 0, ~0ULL);
        int burned = 0;
        if (cap_snap.flags & KS_CAP_FLAG_ONESHOT) {
            u64 prf = spin_lock_irqsave(&permit_lock);
            (void)ks_leaf_cap_tree((u8 *)g_ks_caps, sizeof g_ks_caps, 2, slot, 0, 0);
            spin_unlock_irqrestore(&permit_lock, prf);
            burned = 1;
        }
        for (i64 i = 0; i < delta; i++) {
            if (ktpm_ctr_svn_increment() != 0) {
                g_tpm_frozen = 1;
                cap_health_finish_advance(0);
                return ks_done(AOS_ETPM_FAULT, 8, 0, rdx_out, BOOT_ERR_INDET);
            }
            g_tpm_effective_svn++;
        }
        cap_health_finish_advance(1);
        ks_wr_le64(g_ks_rsp_buf, g_tpm_effective_svn);
        return ks_finish_out(caller_slot, caller_dom, caller_gen, buf_va, 8, 8, rdx_out, BOOT_OK,
                             (delta > 0 || burned) ? BOOT_COMMITTED_REPAIR : ~0ULL);
    }

    if (op == KS_OP_CAP_MINT) {
        if (ks_leaf_check_mint_req(g_ks_req_buf, 32, (const u8 *)&cap_snap, sizeof cap_snap,
                                   admit_args, sizeof admit_args) != 0)
            return ks_done(AOS_EINVAL, 32, 0, 0, ~0ULL);
        u32 tgt_dom = ks_le32(g_ks_req_buf + 0), req_flags = ks_le32(g_ks_req_buf + 8);
        if (cap_ks_op_admit(admit_args, sizeof admit_args) != 1)
            return ks_done((req_flags & ~KS_CAP_FLAG_ONESHOT) ? AOS_EINVAL : AOS_EPERM, 32, 0, 0, ~0ULL);
        u64 srf = spin_lock_irqsave(&sched_lock);
        int tslot = cap_find_live_slot_by_dom_id(tgt_dom);
        u64 tgt_gen = (tslot >= 0) ? doms[(unsigned)tslot].dom_gen : 0ULL;
        spin_unlock_irqrestore(&sched_lock, srf);
        if (tslot < 0) {
            if (caller_slot < ST_ND) return ks_done(AOS_ESTALE, 32, 0, 0, ~0ULL);
            tgt_gen = 1ULL;
        }
        i64 minted = -1;
        int tgt_dead = 0;
        {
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
                minted = ks_leaf_cap_mint_direct((u8 *)g_ks_caps, sizeof g_ks_caps, g_ks_req_buf, 32,
                                                 (i64)(((u64)slot << 32) | (u64)cap_snap.slot_epoch), (i64)tgt_gen);
            spin_unlock_irqrestore(&permit_lock, prf);
        }
        if (minted == -2) return ks_done(AOS_EREVOKED, 32, 0, 0, ~0ULL);
        if (tgt_dead) return ks_done(AOS_ESTALE, 32, 0, 0, ~0ULL);
        if (minted < 0) return ks_done(AOS_ENOMEM, 32, 0, 0, ~0ULL);
        ks_wr_le64(g_ks_rsp_buf, (u64)minted);
        if (!ks_copy_user(caller_slot, caller_dom, caller_gen, buf_va, g_ks_rsp_buf, 8, 1)) {
            u64 prf = spin_lock_irqsave(&permit_lock);
            (void)ks_leaf_cap_revoke_op((u8 *)g_ks_caps, sizeof g_ks_caps, 2, minted, 0);
            spin_unlock_irqrestore(&permit_lock, prf);
            return ks_done(AOS_EFAULT, 32, 8, 0, ~0ULL);
        }
        return ks_done(0, 32, 8, rdx_out, BOOT_OK);
    }

    if (op == KS_OP_CAP_REVOKE) {
        u64 tgt_cap = ks_le64(g_ks_req_buf);
        i64 anc = (i64)(((u64)slot << 32) | (u64)cap_snap.slot_epoch);
        u64 prf = spin_lock_irqsave(&permit_lock);
        i64 desc = ks_leaf_cap_revoke_op((u8 *)g_ks_caps, sizeof g_ks_caps, 0, (i64)tgt_cap, anc);
        spin_unlock_irqrestore(&permit_lock, prf);
        if (desc < 0) return ks_done(AOS_EREVOKED, 8, 0, 0, ~0ULL);
        ks_wr_le64(admit_args + 136, desc == 1 ? 1ULL : 0ULL);
        if (cap_ks_op_admit(admit_args, sizeof admit_args) != 1) return ks_done(AOS_EPERM, 8, 0, 0, ~0ULL);
        prf = spin_lock_irqsave(&permit_lock);
        (void)ks_leaf_cap_revoke_op((u8 *)g_ks_caps, sizeof g_ks_caps, 1, (i64)tgt_cap, 0);
        spin_unlock_irqrestore(&permit_lock, prf);
        return ks_done(0, 8, 0, rdx_out, BOOT_OK);
    }

    if (op == KS_OP_AOSK_ATTACH_READ) {
        ks_leaf_encode_reconcile(g_ks.cur_anchor, 112, g_ks_rsp_buf, 56);
        return ks_finish_out(caller_slot, caller_dom, caller_gen, buf_va, 0, 56, rdx_out, BOOT_OK, ~0ULL);
    }

    if (op == KS_OP_AOSK_RECONCILE) {
        u8 anchor[112];
        i64 rarc = ks_read_anchor_checked(anchor, 1);
        if (rarc != 0) return ks_done(rarc, 0, 0, rdx_out, BOOT_ERR_INDET);
        u64 pstate = ks_le64(anchor + 56), outcome = BOOT_OK;
        if (anchor[0] == 0u) {
            if (pstate == AOSK_PEND_GENESIS_RESERVED) {
                u8 next[112];
                aosk_anchor_next(anchor, next, 0u, 0, 0);
                if (!ks_write_anchor_checked(anchor, next)) return ks_done(AOS_ETPM_FAULT, 0, 0, rdx_out, BOOT_ERR_INDET);
                ks_cpy(anchor, next, 112);
                outcome = BOOT_COMMITTED_REPAIR;
            }
            ks_cpy(g_ks.cur_anchor, anchor, 112);
        } else {
            static AoskManifest rec_man;
            u64 cur_gen = ks_le64(anchor + 8), pend_gen = ks_le64(anchor + 64);
            int promote_pend = (pstate == AOSK_PEND_STAGED &&
                                aosk_verify_candidate_state(caller_slot, pend_gen, anchor + 72, &rec_man) &&
                                aosk_c8_fresh_admit(pend_gen, pend_gen, 1, 1));
            int retain_cur = (!promote_pend &&
                              aosk_verify_candidate_state(caller_slot, cur_gen, anchor + 16, &rec_man) &&
                              aosk_c8_fresh_admit(cur_gen, cur_gen, 1, 1));
            if (!promote_pend && !retain_cur) {
                ks_zero(&rec_man, sizeof rec_man);
                return ks_freeze_fail(AOS_EAOSK_STALE, 0, rdx_out);
            }
            if (promote_pend || pstate == AOSK_PEND_RESERVED || pstate == AOSK_PEND_STAGED) {
                u8 next[112];
                aosk_anchor_next(anchor, next, promote_pend ? 1u : 2u, 0, 0);
                if (!ks_write_anchor_checked(anchor, next)) {
                    ks_zero(&rec_man, sizeof rec_man);
                    return ks_freeze_fail(AOS_ETPM_FAULT, 0, rdx_out);
                }
                ks_cpy(anchor, next, 112);
                outcome = BOOT_COMMITTED_REPAIR;
            }
            ks_cpy(g_ks.cur_anchor, anchor, 112);
            g_ks.cur_man = rec_man;
            ks_zero(&rec_man, sizeof rec_man);
            (void)ks_st_op(11, 0, 0);
            u64 active_gen = ks_le64(anchor + 8);
            i64 bm_mode = (caller_slot >= ST_ND && active_gen > 1ULL) ? 0 : 1;
            u64 rf = spin_lock_irqsave(&frame_lock);
            (void)ks_st_op(13, bm_mode | (2 << 2), (i64)active_gen);
            (void)ks_st_op(4, 1, 1);
            spin_unlock_irqrestore(&frame_lock, rf);
        }
        ks_leaf_encode_reconcile(g_ks.cur_anchor, 112, g_ks_rsp_buf, 56);
        return ks_finish_out(caller_slot, caller_dom, caller_gen, buf_va, 0, 56, rdx_out, outcome,
                             (outcome == BOOT_COMMITTED_REPAIR) ? BOOT_COMMITTED_REPAIR : BOOT_ERR_CLEAN);
    }

    if (op == KS_OP_AOSK_GENESIS) {
        u8 anchor[112], w1[112], w2[112], gen_root[32];
        if (ks_read_anchor_checked(anchor, 0) != 0) return ks_done(AOS_ETPM_FAULT, 0, 0, rdx_out, BOOT_ERR_INDET);
        i64 gchk = ks_leaf_check_anchor_op(anchor, 112, 2, 0);
        if (gchk != 0) return ks_done(gchk == -3 ? AOS_EPERM : AOS_EAOSK_STALE, 0, 0, 0, ~0ULL);
        aosk_anchor_next(anchor, w1, 3u, 0, 0);
        if (!ks_write_anchor_checked(anchor, w1)) return ks_done(AOS_ETPM_FAULT, 0, 0, rdx_out, BOOT_ERR_INDET);
        aosk_gen1_empty_root(gen_root);
        ks_cpy(w2 + 16, gen_root, 32);
        aosk_anchor_next(anchor, w2, 4u, 0, 0);
        if (!ks_write_anchor_checked(w1, w2)) return ks_done(AOS_ETPM_FAULT, 0, 0, rdx_out, BOOT_ERR_INDET);
        ks_cpy(g_ks.cur_anchor, w2, 112);
        ks_zero(&g_ks.cur_man, sizeof g_ks.cur_man);
        u64 rf = spin_lock_irqsave(&frame_lock);
        (void)ks_st_op(13, 1 | (2 << 2), 1);
        (void)ks_st_op(4, 1, 1);
        spin_unlock_irqrestore(&frame_lock, rf);
        ks_leaf_encode_reconcile(w2, 112, g_ks_rsp_buf, 56);
        return ks_finish_out(caller_slot, caller_dom, caller_gen, buf_va, 0, 48, rdx_out, BOOT_OK, BOOT_COMMITTED_REPAIR);
    }

    if (op == KS_OP_AOSK_RESERVE) {
        u64 next_gen = ks_le64(g_ks_req_buf + 0);
        u32 blk_cnt = ks_le32(g_ks_req_buf + 8), rsv = ks_le32(g_ks_req_buf + 12);
        if (rsv != 0u || blk_cnt < 1u || blk_cnt > 64u) return ks_done(AOS_EINVAL, 16, 0, 0, ~0ULL);
        u8 anchor[112], next[112];
        if (ks_read_anchor_checked(anchor, 0) != 0) return ks_done(AOS_ETPM_FAULT, 16, 0, rdx_out, BOOT_ERR_INDET);
        i64 rchk = ks_leaf_check_reserve_req(g_ks_req_buf, 16, anchor, 112);
        if (rchk != 0) return ks_done(rchk == -1 ? AOS_EINVAL : AOS_EAOSK_STALE, 16, 0, 0, ~0ULL);
        aosk_anchor_next(anchor, next, 5u, next_gen, blk_cnt);
        if (!ks_write_anchor_checked(anchor, next)) return ks_done(AOS_ETPM_FAULT, 16, 0, rdx_out, BOOT_ERR_INDET);
        ks_wr_le64(g_ks_rsp_buf + 0, caller_dom);
        ks_wr_le64(g_ks_rsp_buf + 8, caller_gen);
        (void)ks_leaf_reserve_commit_rsp((u8 *)&g_ks, sizeof g_ks, next, 112, g_ks_rsp_buf, 24);
        {
            u64 rf = spin_lock_irqsave(&frame_lock);
            (void)ks_st_op(1, 0, 0);
            spin_unlock_irqrestore(&frame_lock, rf);
        }
        if (!ks_copy_user(caller_slot, caller_dom, caller_gen, buf_va, g_ks_rsp_buf, 24, 1)) {
            i64 ab = aosk_internal_abort_pending();
            return ks_done(AOS_EFAULT, 16, 24, rdx_out, (ab == 0) ? BOOT_ERR_CLEAN : BOOT_ERR_INDET);
        }
        return ks_done(0, 16, 24, rdx_out, BOOT_OK);
    }

    if (op == KS_OP_AOSK_SEAL_BLOCK) {
        i64 wctr_i = ks_leaf_tx_seal_check((u8 *)&g_ks.tx, sizeof g_ks.tx, g_ks_req_buf, 24, (i64)caller_dom, (i64)caller_gen);
        if (wctr_i < 0) return ks_done(wctr_i == -1 ? AOS_EINVAL : AOS_EAOSK_STALE, 4056, 0, 0, ~0ULL);
        u32 bseq = ks_le32(g_ks_req_buf + 8), wctr = (u32)wctr_i, plen = ks_le32(g_ks_req_buf + 16);
        u16 fl = ks_le16(g_ks_req_buf + 12);
        i64 rc = aosk_seal_sector(g_aosk_r3_key, STORE_REGION3, g_ks.tx.tx_gen, g_ks.tx.tx_gen,
                                  bseq, wctr, fl, plen, g_ks_req_buf + 24, g_ks_rsp_buf);
        if (rc != 0) return ks_done(rc, 4056, 4096, 0, ~0ULL);
        u8 sha_lba[36], sc[512];
        if (cap_sha256(g_ks_rsp_buf, 4096, sha_lba, 32, sc, sizeof sc) != 0) {
            ks_zero(sha_lba, sizeof sha_lba); ks_zero(sc, sizeof sc);
            return ks_done(AOS_EAOSK_STALE, 4056, 4096, 0, ~0ULL);
        }
        ks_zero(sc, sizeof sc);
        int free_lba = -1;
        if (caller_slot >= ST_ND && bseq >= 1u) {
            u64 rf = spin_lock_irqsave(&frame_lock);
            free_lba = (int)ks_st_op(2, (i64)wctr, 0);
            spin_unlock_irqrestore(&frame_lock, rf);
            if (free_lba < 0) { ks_zero(sha_lba, sizeof sha_lba); return ks_done(AOS_ENOMEM, 4056, 4096, 0, ~0ULL); }
        }
        if (!ks_copy_user(caller_slot, caller_dom, caller_gen, buf_va, g_ks_rsp_buf, 4096, 1)) {
            if (free_lba >= 0) {
                u64 rf = spin_lock_irqsave(&frame_lock);
                (void)ks_st_op(3, free_lba, 0);
                spin_unlock_irqrestore(&frame_lock, rf);
            }
            ks_zero(sha_lba, sizeof sha_lba);
            return ks_done(AOS_EFAULT, 4056, 4096, 0, ~0ULL);
        }
        ks_wr_le32(sha_lba + 32, free_lba >= 0 ? (u32)free_lba : 256u);
        (void)ks_leaf_tx_seal_record((u8 *)&g_ks.tx, sizeof g_ks.tx, g_ks_rsp_buf, 64, sha_lba, sizeof sha_lba);
        ks_zero(sha_lba, sizeof sha_lba);
        return ks_done(0, 4056, 4096, rdx_out, BOOT_OK);
    }

    if (op == KS_OP_AOSK_UNSEAL_BLOCK) {
        u8 m_meta[72], sc[512];
        int sha_ok = (cap_sha256(g_ks_req_buf, 4096, m_meta + 40, 32, sc, sizeof sc) == 0);
        ks_zero(sc, sizeof sc);
        AoskSecHdr sh;
        i64 rc = sha_ok ? aosk_unseal_sector(g_aosk_r3_key, STORE_REGION3, g_ks_req_buf, &sh, g_ks_rsp_buf + 32)
                        : AOS_EAOSK_STALE;
        if (rc != 0) { ks_zero(m_meta, sizeof m_meta); return ks_done(rc, 4096, 4064, 0, ~0ULL); }
        ks_cpy(m_meta, &sh, 24);
        ks_cpy(m_meta + 24, g_ks_req_buf + 0x30, 16);
        int member_ok = ks_leaf_unseal_member_st((const u8 *)&g_ks, sizeof g_ks, m_meta, sizeof m_meta) == 1;
        ks_zero(m_meta, sizeof m_meta);
        if (!member_ok) return ks_done(AOS_EAOSK_STALE, 4096, 4064, 0, ~0ULL);
        ks_cpy(g_ks_rsp_buf, &sh, 32);
        return ks_finish_out(caller_slot, caller_dom, caller_gen, buf_va, 4096, 4064, rdx_out, BOOT_OK, ~0ULL);
    }

    if (op == KS_OP_AOSK_STAGE_ROOT) {
        u64 next_gen = ks_le64(g_ks_req_buf + 8);
        const u8 *pend_root = g_ks_req_buf + 16;
        u32 mirror_lba = ks_le32(g_ks_req_buf + 48);
        {
            u64 rf = spin_lock_irqsave(&frame_lock);
            i64 stchk = ks_leaf_stage_check_st((const u8 *)&g_ks, sizeof g_ks, g_ks_req_buf, 56,
                                               (i64)caller_dom, (i64)caller_gen);
            spin_unlock_irqrestore(&frame_lock, rf);
            if (stchk != 0) return ks_done(stchk == -1 ? AOS_EINVAL : AOS_EAOSK_STALE, 56, 0, 0, ~0ULL);
        }
        i64 drc = ks_freeze_and_drain_r3();
        if (drc != 0) return ks_done(drc, 56, 0, 0, ~0ULL);
        u8 anchor[112];
        i64 rarc = ks_read_anchor_checked(anchor, 1);
        if (rarc != 0) return ks_done(rarc, 56, 0, rdx_out, BOOT_ERR_INDET);
        i64 shi_i = ks_leaf_tx_stage_anchor(anchor, 112, (u8 *)&g_ks.tx, sizeof g_ks.tx, (i64)next_gen);
        if (shi_i < 0) {
            if (shi_i == -1) { (void)aosk_internal_abort_pending(); return ks_done(AOS_EINVAL, 56, 0, 0, ~0ULL); }
            if (shi_i == -2 && !g_tpm_frozen) {
                u64 rf = spin_lock_irqsave(&frame_lock);
                g_ks.write_frozen = 0;
                spin_unlock_irqrestore(&frame_lock, rf);
            }
            return ks_done(AOS_EAOSK_STALE, 56, 0, 0, ~0ULL);
        }
        u8 manifest_root[32];
        ks_zero(manifest_root, sizeof manifest_root);
        u64 verified_disk_gen = 0ULL;
        int verified_root_match = 0, verified_blocks_ok = 0;
        if (caller_slot >= ST_ND) {
            if (ks_leaf_apply_tx_st((u8 *)&g_ks, sizeof g_ks, (i64)mirror_lba) != 0)
                return ks_done(AOS_EAOSK_STALE, 56, 0, 0, ~0ULL);
            int persist_ok = aosk_persist_manifest_sector(aosk_manifest_disk_sec(next_gen), next_gen,
                                                          &g_ks.staged_man, (u32)shi_i - 1u, manifest_root);
            verified_disk_gen = persist_ok ? next_gen : 0ULL;
            verified_root_match = persist_ok && !ks_is_zero(manifest_root, 32);
            verified_blocks_ok = persist_ok;
        } else {
            u32 slot_idx = (next_gen & 1ULL) ? 0u : 1u;
            static u8 sb_pt[4032], got_root[32], sb_sc[512];
            int sb_ok = g_ks.disk_slot_valid[slot_idx] && g_ks.disk_slot_flushed[slot_idx] &&
                        cap_sha256(g_r3_disk_slot[slot_idx], 4096, got_root, 32, sb_sc, sizeof sb_sc) == 0;
            verified_root_match = sb_ok && ks_ct_eq(got_root, pend_root, 32u);
            AoskSecHdr sh;
            if (!verified_root_match ||
                aosk_unseal_sector(g_aosk_r3_key, STORE_REGION3, g_r3_disk_slot[slot_idx], &sh, sb_pt) != 0)
                sb_ok = 0;
            if (sb_ok) {
                u8 hdr[104];
                ks_cpy(hdr, g_r3_disk_slot[slot_idx], 64);
                ks_cpy(hdr + 64, got_root, 32);
                ks_wr_le32(hdr + 96, mirror_lba);
                ks_wr_le32(hdr + 100, sh.plen);
                sb_ok = ks_leaf_stage_verify_r3((u8 *)&g_ks, sizeof g_ks, sb_pt, (i64)sh.plen, hdr, sizeof hdr) == 1;
            }
            verified_disk_gen = sb_ok ? sh.fgen : 0ULL;
            verified_blocks_ok = sb_ok;
            if (sb_ok) ks_cpy(manifest_root, got_root, 32u);
            ks_zero(sb_pt, sizeof sb_pt); ks_zero(got_root, sizeof got_root); ks_zero(sb_sc, sizeof sb_sc);
        }
        g_ks.tx.limit_wctr = 0;
        if (!aosk_c8_fresh_admit(verified_disk_gen, ks_le64(anchor + 64), verified_root_match, verified_blocks_ok)) {
            (void)aosk_internal_abort_pending();
            return ks_done(AOS_EAOSK_STALE, 56, 0, 0, ~0ULL);
        }
        u64 rf = spin_lock_irqsave(&frame_lock);
        i64 vsl = (caller_slot < ST_ND) ? ((next_gen & 1ULL) ? 0 : 1) : 2;
        (void)ks_st_op(13, (caller_slot >= ST_ND ? 0 : 1) | 2 | (vsl << 2), (i64)next_gen);
        spin_unlock_irqrestore(&frame_lock, rf);

        u8 next[112];
        ks_cpy(next + 72, manifest_root, 32);
        aosk_anchor_next(anchor, next, 6u, 0, 0);
        if (!ks_write_anchor_checked(anchor, next)) return ks_done(AOS_ETPM_FAULT, 56, 0, rdx_out, BOOT_ERR_INDET);
        return ks_done(0, 56, 0, rdx_out, BOOT_OK);
    }

    if (op == KS_OP_AOSK_COMMIT) {
        u64 next_gen = ks_le64(g_ks_req_buf + 8);
        u8 anchor[112], next[112];
        if (ks_leaf_tx_check_owner((const u8 *)&g_ks.tx, sizeof g_ks.tx, g_ks_req_buf, 16, (i64)caller_dom, (i64)caller_gen) != 0 ||
            ktpm_fresh_read(anchor) != 0 || ks_leaf_check_anchor_op(anchor, 112, 0, (i64)next_gen) != 0)
            return ks_done(AOS_EAOSK_STALE, 16, 0, 0, ~0ULL);
        aosk_anchor_next(anchor, next, 7u, next_gen, 0);
        if (!ks_write_anchor_checked(anchor, next)) return ks_done(AOS_ETPM_FAULT, 16, 0, rdx_out, BOOT_ERR_INDET);
        ks_cpy(g_ks.cur_anchor, next, 112);
        (void)ks_st_op(9, 0, 0);
        u64 rf = spin_lock_irqsave(&frame_lock);
        (void)ks_st_op(4, 0, 1);
        spin_unlock_irqrestore(&frame_lock, rf);
        return ks_done(0, 16, 0, rdx_out, BOOT_OK);
    }

    if (op == KS_OP_AOSK_ABORT) {
        if (ks_leaf_tx_check_owner((const u8 *)&g_ks.tx, sizeof g_ks.tx, g_ks_req_buf, 16, (i64)caller_dom, (i64)caller_gen) < 0)
            return ks_done(AOS_EAOSK_STALE, 16, 0, 0, ~0ULL);
        i64 rc = aosk_internal_abort_pending();
        return ks_done(rc, 16, 0, rdx_out, (rc == 0) ? BOOT_OK : BOOT_ERR_INDET);
    }

    return ks_done(AOS_EINVAL, 0, 0, 0, ~0ULL);
}

#ifdef CAPSTONE_W1_TESTS
typedef struct {
    u64 mode, pc;
    i64 last_rc;
    u64 last_rdx, rel_svn, eff_svn, nv_writes;
    u64 a0, a1, a2, a3, a4;
    u64 regs[16];
    u8  tag[32];
    u8  io[4096];
    u8  aux[1024];
    u8  saved[8][4096];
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
    print(tag); print("\n");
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
            ctx.last_rc = cap_aes256_gcm_siv_seal(ctx.aux + 512, ctx.aux + 544, ctx.a0 ? ctx.aux + 560 : NULL,
                                                  ctx.a0, ctx.aux + 624, ctx.a1, ctx.aux + 752, ctx.aux + 880);
        } else if (act == 3) {
            ctx.last_rc = cap_aes256_gcm_siv_open(ctx.aux + 512, ctx.aux + 544, ctx.a0 ? ctx.aux + 560 : NULL,
                                                  ctx.a0, ctx.aux + 752, ctx.a1, ctx.aux + 880, ctx.aux + 896);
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
            kkeystore_on_dom_cut1((u32)ctx.a0, ctx.a1); ctx.last_rc = 0;
        } else if (act == 9) {
            ctx.last_rc = (i64)cap_test_set_health_state((u32)ctx.a0);
        } else if (act == 10) {
            __atomic_store_n(&g_ks_op_mutex, (u32)ctx.a0, __ATOMIC_RELEASE); ctx.last_rc = 0;
        } else if (act == 11) {
            ctx.last_rc = kkeystore_stage1_verify_sigs((int)ctx.a0, ctx.a1, ctx.a2, (const u64 *)ctx.io, (int)ctx.a3);
        } else if (act == 12) {
            ctx.last_rc = aosk_seal_sector(g_aosk_r3_key, STORE_REGION3, ctx.a0, ctx.a0, (u32)ctx.a1, (u32)ctx.a2,
                                           0u, (u32)ctx.a3, ctx.io, ctx.saved[7]);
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
        }
    }
}

void kkeystore_run_v21_test(u64 test_mode, u64 rel_svn) {
    if (test_mode != 105u) { ks_run_script(test_mode, rel_svn); return; }
    kkeystore_init_root(rel_svn);
    static u8 pt4k[4032], sec4k[4096];
    u8 ctr_out[8], anc[112];
    ks_zero(pt4k, sizeof pt4k);
    if (ktpm_fresh_read(anc) != 0) ks_test_halt(0, "cap_b4_bench");
    u64 sums[3] = {0, 0, 0}, root_cap = ((u64)1u << 32) | 0u, tmp_rdx = 0;
    for (int k = 0; k < 3; k++) {
        for (int i = 0; i < 18; i++) {
            u64 t0 = ks_rdtsc_serialized();
            i64 rc = (k == 0) ? kkeystore_syscall(ST_ND, 2u, 1ULL, root_cap, KS_OP_COUNTER_READ, 0, 0, (u64)ctr_out, 8, &tmp_rdx)
                   : (k == 1) ? aosk_seal_sector(g_aosk_r3_key, STORE_REGION3, 1ULL, 1ULL, (u32)i, (u32)i, 0u, 4032u, pt4k, sec4k)
                              : ktpm_fresh_write(anc);
            u64 t1 = ks_rdtsc_serialized();
            if (rc != 0) ks_test_halt(0, "cap_b4_bench");
            if (i >= 3) sums[k] += (t1 - t0);
        }
    }
    print("CAP_B4_CYCLES ctr_read="); num(sums[0] / 15ULL);
    print(" seal_4k="); num(sums[1] / 15ULL);
    print(" fresh_commit="); num(sums[2] / 15ULL); print("\n");
    ks_test_halt(1, "cap_b4_bench");
}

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
    ks_wr_le32(req + 0, 3u); ks_wr_le32(req + 4, KS_OP_MASK_R3); ks_cpy(req + 16, STORE_REGION3, 16u);
    u64 prf = spin_lock_irqsave(&permit_lock);
    i64 c = ks_leaf_cap_mint_direct((u8 *)g_ks_caps, sizeof g_ks_caps, req, sizeof req,
                                    (i64)(0xFFFFFFFFULL << 32), (i64)fgen);
    spin_unlock_irqrestore(&permit_lock, prf);
    return c >= 0 ? (u64)c : 0ULL;
}
#endif
