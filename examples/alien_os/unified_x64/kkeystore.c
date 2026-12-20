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
extern i64 ks_leaf_anchor_wellformed(const u8 *a, i64 alen);
extern i64 ks_leaf_encode_reconcile(const u8 *anc, i64 alen, u8 *out, i64 olen);
extern i64 ks_leaf_anchor_step(const u8 *cur, i64 clen, u8 *nxt, i64 nlen, i64 ka1, i64 a0);
extern i64 ks_leaf_seal_prep(const u8 *inb, i64 ilen, u8 *out, i64 olen);
extern i64 ks_leaf_unseal_prep(const u8 *sec, i64 slen, const u8 *uuid, i64 ulen, u8 *out, i64 olen);
extern i64 ks_leaf_parse_manifest(const u8 *pt, i64 plen, i64 exp_gen, i64 is_man2, u8 *man, i64 mlen);
extern i64 ks_leaf_serialize_man2(const u8 *man, i64 mlen, u8 *pt, i64 plen);
extern i64 ks_leaf_rebuild_bitmap(const u8 *man, i64 mlen, i64 gen, i64 mode, u8 *bm, i64 blen);
extern i64 ks_leaf_alloc_free_lba(u8 *bms, i64 blen, i64 hint);
extern i64 ks_leaf_check_unseal_member(const u8 *man, i64 mlen, const u8 *anc, i64 alen, const u8 *meta, i64 mtlen);
extern i64 ks_leaf_cap_tree(u8 *caps, i64 clen, i64 op, i64 a0, i64 a1, i64 a2);
extern i64 ks_leaf_tx_seal_log_has(const u8 *log, i64 llen, i64 cnt, const u8 *meta, i64 mlen);
extern i64 ks_leaf_r3_on_blk_write(const u8 *sec, i64 slen, const u8 *sha, i64 shlen, u8 *wr, i64 wlen);
extern i64 ks_leaf_r3_on_blk_flush(u8 *wrs, i64 wlen);
extern i64 ks_leaf_manifest_lba_span(const u8 *man, i64 mlen);
extern i64 ks_leaf_stage_check_retained(const u8 *sman, i64 slen, const u8 *cman, i64 clen, const u8 *p, i64 plen);
extern i64 ks_leaf_stage_check_writes(const u8 *sman, i64 slen, const u8 *wrs, i64 wlen, const u8 *spack, i64 spl);
extern i64 ks_leaf_apply_tx_to_manifest(const u8 *cman, i64 clen, const u8 *txp, i64 tlen, u8 *sman, i64 slen);
extern i64 ks_leaf_cap_slot_op(u8 *caps, i64 clen, i64 op, const u8 *p, i64 plen);
extern i64 ks_leaf_build_admit_args(const u8 *cap, i64 clen, const u8 *p, i64 plen, u8 *out, i64 olen);
extern i64 ks_leaf_pack_unseal_rsp(const u8 *prep, i64 plen, u8 *out, i64 olen);
extern i64 ks_leaf_pack_sig_args(const u8 *ents, i64 elen, const u8 *hdr, i64 hlen, u8 *out, i64 olen);
extern i64 ks_leaf_check_reserve_req(const u8 *req, i64 rlen, const u8 *anc, i64 alen);
extern i64 ks_leaf_check_seal_req(const u8 *req, i64 rlen, const u8 *st, i64 slen);
extern i64 ks_leaf_check_stage_req(const u8 *req, i64 rlen, const u8 *st, i64 slen);
extern i64 ks_leaf_check_mint_req(const u8 *req, i64 rlen, const u8 *cap, i64 clen, u8 *admit, i64 alen);
extern i64 ks_leaf_check_tx_op(const u8 *req, i64 rlen, const u8 *st, i64 slen, const u8 *anc, i64 alen);
extern i64 ks_leaf_pack_c8_args(i64 dgen, i64 agen, i64 flags, u8 *out, i64 olen);
extern i64 ks_leaf_check_stage_sb(const u8 *m, i64 mlen, u8 *rp, i64 rlen);
_Static_assert(AOSK_PEND_NONE == 0u && AOSK_PEND_STAGED == 2u,
               "AOSK_PEND constants ABI mismatch with capstone_ks_leaves.aln");

/* --- Freestanding Typed Alien-S AES-256-GCM-SIV + POLYVAL Prototypes (capstone_ks_aead_leaves.aln) --- */
extern i64 ks_aead_init(u8 *ws, i64 wlen);
extern i64 ks_aead_eval_tag(u8 *ws, i64 wlen, const u8 *aad, i64 alen, const u8 *msg, i64 mlen);
extern i64 ks_aead_ctr_run(u8 *ws, i64 wlen, const u8 *src, i64 slen, u8 *dst, i64 dlen);
extern i64 ks_aead_open_verify(u8 *ws, i64 wlen, const u8 *aad, i64 alen, u8 *pt, i64 plen);

/* --- Little-endian & constant-time helpers --- */
static void ks_zero(void *p, u64 n) {
    volatile u8 *b = (volatile u8 *)p;
    while (n > 0 && ((uintptr_t)b & 7u) != 0) { *b++ = 0; n--; }
    volatile u64 *w = (volatile u64 *)b;
    while (n >= 8u) { *w++ = 0ULL; n -= 8u; }
    b = (volatile u8 *)w;
    while (n > 0) { *b++ = 0; n--; }
}
static void ks_cpy(void *dst, const void *src, u64 n) { if (n > 0) memcpy(dst, src, (size_t)n); }
static int ks_ct_eq(const u8 *a, const u8 *b, u64 n) { return ks_leaf_ct_eq(a, (i64)n, b, (i64)n) == 1; }
static int ks_is_zero(const u8 *a, u64 n) { return ks_leaf_is_zero(a, (i64)n) == 1; }
static inline u16 ks_le16(const u8 *p) { u16 v; __builtin_memcpy(&v, p, 2); return v; }
static inline u32 ks_le32(const u8 *p) { u32 v; __builtin_memcpy(&v, p, 4); return v; }
static inline u64 ks_le64(const u8 *p) { u64 v; __builtin_memcpy(&v, p, 8); return v; }
static inline void ks_wr_le16(u8 *p, u16 v) { __builtin_memcpy(p, &v, 2); }
static inline void ks_wr_le32(u8 *p, u32 v) { __builtin_memcpy(p, &v, 4); }
static inline void ks_wr_le64(u8 *p, u64 v) { __builtin_memcpy(p, &v, 8); }

/* --- Constant-Time AES-256-GCM-SIV + POLYVAL via Freestanding Typed Alien-S Leaves --- */
int cap_aes256_gcm_siv_seal(const u8 key[32], const u8 nonce[12],
                            const u8 *aad, u64 aad_len,
                            const u8 *pt, u64 pt_len,
                            u8 *ct_out, u8 tag_out[16]) {
    /* RFC 8452 Section 4: plaintext and AAD lengths must each be <= 2^36 bytes; reject NULL with nonzero length. */
    if (!key || !nonce || !tag_out || pt_len > (1ULL << 36) || aad_len > (1ULL << 36)) return -1;
    if ((aad_len > 0 && !aad) || (pt_len > 0 && (!pt || !ct_out))) return -1;
    u8 ws[2048];
    ks_cpy(ws, key, 32);
    ks_cpy(ws + 32, nonce, 12);
    ks_zero(ws + 48, 16);
    const u8 *ap = aad_len ? aad : ws;
    const u8 *pp = pt_len ? pt : ws;
    u8 *cp = pt_len ? ct_out : ws;
    int rc = (ks_aead_init(ws, sizeof ws) == 0 &&
              ks_aead_eval_tag(ws, sizeof ws, ap, (i64)aad_len, pp, (i64)pt_len) == 0 &&
              ks_aead_ctr_run(ws, sizeof ws, pp, (i64)pt_len, cp, (i64)pt_len) == 0) ? 0 : -1;
    if (rc == 0) ks_cpy(tag_out, ws + 1008, 16);
    ks_zero(ws, sizeof ws);
    return rc;
}

int cap_aes256_gcm_siv_open(const u8 key[32], const u8 nonce[12],
                            const u8 *aad, u64 aad_len,
                            const u8 *ct, u64 ct_len,
                            const u8 tag[16], u8 *pt_out) {
    /* RFC 8452 Section 4: ciphertext and AAD lengths must each be <= 2^36 bytes; reject NULL with nonzero length. */
    if (!key || !nonce || !tag || ct_len > (1ULL << 36) || aad_len > (1ULL << 36)) return -1;
    if ((aad_len > 0 && !aad) || (ct_len > 0 && (!ct || !pt_out))) return -1;
    u8 ws[2048];
    ks_cpy(ws, key, 32);
    ks_cpy(ws + 32, nonce, 12);
    ks_cpy(ws + 48, tag, 16);
    const u8 *ap = aad_len ? aad : ws;
    const u8 *cp = ct_len ? ct : ws;
    u8 *pp = ct_len ? pt_out : ws;
    if (ks_aead_init(ws, sizeof ws) != 0 ||
        ks_aead_ctr_run(ws, sizeof ws, cp, (i64)ct_len, pp, (i64)ct_len) != 0) {
        ks_zero(ws, sizeof ws);
        return -1;
    }
    return (int)ks_aead_open_verify(ws, sizeof ws, ap, (i64)aad_len, pp, (i64)ct_len);
}

/* --- KeystoreCap Table & AOSK CoW State --- */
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

static volatile u32 g_ks_op_mutex = 0;
static KeystoreCapRecord g_ks_caps[32];
static u64 g_aosu1_svn = 1;
static const u8 STORE_REGION3[16] = { 'A','O','S','K','R','E','G','I','O','N','3',0,0,0,0,1 };

/* Region-3 CoW state (Section 2.4). */
static u8  g_aosk_cur_anchor[112];
static u8  g_aosk_r3_key[32];
static int g_r3_bitmap_ready = 0;
static int g_r3_write_frozen = 0;
static u32 g_r3_inflight_writes = 0;
static u64 g_r3_live_bitmap[4]; /* 256 sectors */
static u64 g_r3_staged_bitmap[4];

/* Authoritative per-sequence manifest (256 entries: generation + actual physical Region-3 LBA)
 * persisted across alternating A/B AES-256-GCM-SIV sealed AOSKMAN1 sectors on real VirtIO-Blk disk:
 *   odd gen  -> CAP_R3_MANIFEST_SLOT_A (LBA 8208, Region-3 block 0)
 *   even gen -> CAP_R3_MANIFEST_SLOT_B (LBA 8216, Region-3 block 1)
 * Because next_gen = cur_gen + 1 ALWAYS has opposite parity, STAGE_ROOT writes ONLY the inactive slot
 * (NEVER overwriting cur before TPM_H_FRESH advances!), making COMMIT 100% crash-safe at every cut! */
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
_Static_assert(sizeof(KeystoreCapRecord) == 56, "KeystoreCapRecord ABI mismatch with capstone_ks_leaves.aln");
_Static_assert(sizeof(AoskManifest) == 7432, "AoskManifest ABI mismatch with capstone_ks_leaves.aln");
static AoskManifest g_cur_man;
static AoskManifest g_staged_man;
static u64 g_tx_sealed_mask[4];
static u64 g_tx_alloc_bitmap[4];
static u8  g_tx_sealed_lba[256];
static u32 g_tx_sealed_wctr[256];
static u8  g_tx_sealed_tag[256][16];

/* Active-reservation seal log (<= 64 blocks per reservation) for R9-01 binding. */
typedef struct {
    u32 bseq;
    u32 wctr;
    u8  tag[16];
    u8  sha256[32];
} AoskTxSealRec;
_Static_assert(sizeof(AoskTxSealRec) == 56, "AoskTxSealRec ABI mismatch with capstone_ks_leaves.aln");
static AoskTxSealRec g_tx_seal_log[64];
static u32 g_tx_seal_count = 0;

/* Per-tx written+flushed Region-3 write log (snapshotted from kernel-owned G_DMA_R3_BOUNCE). */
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
_Static_assert(sizeof(AoskTxWriteRec) == 80, "AoskTxWriteRec ABI mismatch with capstone_ks_leaves.aln");
static AoskTxWriteRec g_r3_tx_writes[256];

static int aosk_alloc_free_lba(u32 hint_wctr) {
    u64 bms[12];
    ks_cpy(bms + 0, g_r3_live_bitmap, 32);
    ks_zero(bms + 4, 32);
    ks_cpy(bms + 8, g_tx_alloc_bitmap, 32);
    i64 lba = ks_leaf_alloc_free_lba((u8 *)bms, sizeof bms, (i64)hint_wctr);
    if (lba >= 0) ks_cpy(g_tx_alloc_bitmap, bms + 8, 32);
    return (int)lba;
}

static void aosk_zero_tx_meta(void) {
    ks_zero(&g_staged_man, sizeof g_staged_man);
    ks_zero(g_tx_sealed_lba, sizeof g_tx_sealed_lba);
    ks_zero(g_tx_sealed_wctr, sizeof g_tx_sealed_wctr);
    ks_zero(g_tx_sealed_tag, sizeof g_tx_sealed_tag);
    ks_zero(g_tx_seal_log, sizeof g_tx_seal_log);
    g_tx_seal_count = 0;
}

static u64 g_aosk_tx_seq = 0;
static u64 g_aosk_tx_token = 0;
static u64 g_aosk_tx_gen = 0;
static u32 g_aosk_owner_dom = 0;
static u64 g_aosk_owner_gen = 0;
static int g_aosk_seal_open = 0;
static u32 g_aosk_next_wctr = 0;
static u32 g_aosk_limit_wctr = 0;
static u32 g_aosk_old_floor = 0;
static u64 g_aosk_reap_pending_gen = 0;
static u64 g_dom_ks_dead_gen[16];

static int ks_is_dom_dead(u32 dom, u64 gen) {
    return (dom < 16u && gen <= __atomic_load_n(&g_dom_ks_dead_gen[dom], __ATOMIC_ACQUIRE));
}

static void aosk_gen1_empty_root(u8 out[32]) {
    ktpm_sha256_pub("AOSK-GEN1-EMPTY-V1", 18, out);
}

static int ks_mutex_trylock(void) {
    return __atomic_exchange_n(&g_ks_op_mutex, 1u, __ATOMIC_ACQUIRE) == 0u;
}
static void ks_mutex_unlock(void) {
    __atomic_store_n(&g_ks_op_mutex, 0u, __ATOMIC_RELEASE);
}

/* --- Canonical 112-byte TPM_H_FRESH Anchor & AOSKBLK1 Framing via Typed Alien-S Leaves --- */
int aosk_anchor_wellformed(const u8 a[112]) { return ks_leaf_anchor_wellformed(a, 112) == 1; }
static void encode_reconcile_out(const u8 anchor[112], u8 out56[56]) {
    ks_leaf_encode_reconcile(anchor, 112, out56, 56);
}
static void aosk_anchor_next(const u8 cur[112], u8 nxt[112], u32 kind, u64 a0, u32 a1) {
    ks_leaf_anchor_step(cur, 112, nxt, 112, (i64)(((u64)kind << 32) | (u64)a1), (i64)a0);
}

static i64 aosk_seal_sector(const u8 key[32], const u8 store_uuid[16],
                            u64 fresh_gen, u64 block_gen, u32 block_seq, u32 write_ctr,
                            u16 flags, u32 payload_len, const u8 pt[4032], u8 out4096[4096]) {
    u8 inb[46], prep[118], tag[16];
    ks_cpy(inb, store_uuid, 16);
    ks_wr_le64(inb + 16, fresh_gen); ks_wr_le64(inb + 24, block_gen);
    ks_wr_le32(inb + 32, block_seq); ks_wr_le32(inb + 36, write_ctr);
    ks_wr_le32(inb + 40, payload_len); ks_wr_le16(inb + 44, flags);
    if (ks_leaf_seal_prep(inb, sizeof inb, prep, sizeof prep) != 0) return AOS_EAOSK_STALE;
    u8 pt_pad[4032];
    const u8 *src_pt = pt;
    if (payload_len < 4032u) {
        ks_cpy(pt_pad, pt, payload_len);
        ks_zero(pt_pad + payload_len, 4032u - payload_len);
        src_pt = pt_pad;
    }
    ks_cpy(out4096, prep + 70, 48);
    int seal_rc = cap_aes256_gcm_siv_seal(key, prep, prep + 12, 58u, src_pt, 4032u, out4096 + 0x40, tag);
    if (payload_len < 4032u) ks_zero(pt_pad, payload_len);
    if (seal_rc == 0) ks_cpy(out4096 + 0x30, tag, 16);
    ks_zero(prep, sizeof prep); ks_zero(tag, sizeof tag);
    return seal_rc == 0 ? 0 : AOS_EAOSK_STALE;
}

static i64 aosk_unseal_sector(const u8 key[32], const u8 store_uuid[16],
                              const u8 in4096[4096], u64 *fresh_gen, u64 *block_gen,
                              u32 *block_seq, u32 *write_ctr, u32 *payload_len,
                              u16 *flags, u8 pt_out[4032]) {
    u8 prep[104];
    if (ks_leaf_unseal_prep(in4096, 4096, store_uuid, 16, prep, sizeof prep) != 0) return AOS_EAOSK_STALE;
    int open_rc = cap_aes256_gcm_siv_open(key, prep, prep + 12, 58u, in4096 + 0x40, 4032u, in4096 + 0x30, pt_out);
    if (open_rc == 0) {
        if (fresh_gen) *fresh_gen = ks_le64(prep + 72);
        if (block_gen) *block_gen = ks_le64(prep + 80);
        if (block_seq) *block_seq = ks_le32(prep + 88);
        if (write_ctr) *write_ctr = ks_le32(prep + 92);
        if (payload_len) *payload_len = ks_le32(prep + 96);
        if (flags) *flags = ks_le16(prep + 100);
    }
    ks_zero(prep, sizeof prep);
    return open_rc == 0 ? 0 : AOS_EAOSK_STALE;
}

#ifdef CAPSTONE_W1_TESTS
static void aosk_compute_manifest_root(u64 gen, const u8 sb_tag[16],
                                       const u8 *entries32, u32 n_entries, u8 out_root[32]) {
    u8 merkle[32];
    if (n_entries == 0u) {
        ktpm_sha256_pub("AOSKEMPTY1", 10, merkle);
    } else {
        u8 level[64][32];
        u32 n = n_entries > 64u ? 64u : n_entries;
        for (u32 i = 0; i < n; i++) {
            u8 leaf_in[33];
            leaf_in[0] = 0x00u;
            ks_cpy(leaf_in + 1, entries32 + i * 32u, 32u);
            ktpm_sha256_pub(leaf_in, 33u, level[i]);
        }
        while (n > 1u) {
            u32 next_n = (n + 1u) / 2u;
            for (u32 i = 0; i < next_n; i++) {
                u8 node_in[65];
                node_in[0] = 0x01u;
                ks_cpy(node_in + 1, level[i * 2u], 32u);
                ks_cpy(node_in + 33, level[(i * 2u + 1u < n) ? (i * 2u + 1u) : (i * 2u)], 32u);
                ktpm_sha256_pub(node_in, 65u, level[i]);
            }
            n = next_n;
        }
        ks_cpy(merkle, level[0], 32u);
    }
    u8 root_in[9 + 8 + 16 + 32];
    ks_cpy(root_in, "AOSKROOT1", 9);
    ks_wr_le64(root_in + 9, gen);
    ks_cpy(root_in + 17, sb_tag, 16);
    ks_cpy(root_in + 33, merkle, 32);
    ktpm_sha256_pub(root_in, sizeof root_in, out_root);
}
#endif

/* --- KeystoreCap Ancestry, Manifest & Bitmap Helpers via Typed Alien-S Leaves --- */
static int ks_ancestry_alive(u32 slot) { return ks_leaf_cap_tree((u8 *)g_ks_caps, sizeof g_ks_caps, 0, slot, 0, 0) == 1; }
static int ks_is_descendant(u32 anc_slot, u32 anc_epoch, u32 tgt_slot) {
    return ks_leaf_cap_tree((u8 *)g_ks_caps, sizeof g_ks_caps, 1, anc_slot, anc_epoch, tgt_slot) == 1;
}
static void ks_revoke_subtree(u32 slot) { (void)ks_leaf_cap_tree((u8 *)g_ks_caps, sizeof g_ks_caps, 2, slot, 0, 0); }

/* Preloaded / tracked alternating A/B Region-3 superblock slots (8208 = slot 0, 8216 = slot 1). */
static u8  g_r3_disk_slot[2][4096];
static u8  g_r3_disk_slot_valid[2];
static u8  g_r3_disk_slot_flushed[2];
static u8  g_r3_slot_blocks_verified[2];

static void aosk_rebuild_bitmap(const AoskManifest *m, u64 gen, int mode, u64 out_bm[4]) {
    (void)ks_leaf_rebuild_bitmap((const u8 *)m, sizeof *m, (i64)gen, mode, (u8 *)out_bm, 32);
}

static int aosk_auth_parse_manifest_buf(const u8 sec[4096], u64 expected_gen, const u8 expected_root[32],
                                        AoskManifest *out_m) {
    static u8 pt[4032], got_root[32], sc[512];
    int ok = 0;
    if (cap_sha256(sec, 4096, got_root, 32, sc, sizeof sc) == 0 && ks_ct_eq(got_root, expected_root, 32)) {
        u64 fgen = 0, bgen = 0; u32 bseq = 0, wctr = 0, plen = 0; u16 fl = 0;
        if (aosk_unseal_sector(g_aosk_r3_key, STORE_REGION3, sec, &fgen, &bgen, &bseq, &wctr, &plen, &fl, pt) == 0 &&
            fgen == expected_gen && bgen == expected_gen && fl == 1u) {
            if (bseq == 0u)
                ok = ks_leaf_parse_manifest(pt, (i64)plen, (i64)expected_gen, 0, (u8 *)out_m, sizeof *out_m) == 1;
            else if (bseq == AOSK_MANIFEST_BSEQ)
                ok = ks_leaf_parse_manifest(pt, (i64)plen, (i64)expected_gen, 1, (u8 *)out_m, sizeof *out_m) == 1;
        }
    }
    ks_zero(pt, sizeof pt); ks_zero(got_root, sizeof got_root); ks_zero(sc, sizeof sc);
    return ok;
}

void kkeystore_bind_init_gen(u64 init_gen) { g_ks_caps[0].owner_gen = (u32)init_gen; }

void kkeystore_stage1_preload_r3(void) {
    g_r3_disk_slot_valid[0] = g_r3_disk_slot_valid[1] = 0;
    g_r3_disk_slot_flushed[0] = g_r3_disk_slot_flushed[1] = 0;
    g_r3_slot_blocks_verified[0] = g_r3_slot_blocks_verified[1] = 0;
    ks_zero(g_r3_tx_writes, sizeof g_r3_tx_writes);
    static u8 pt[4032], db_sec[4096], db_pt[4032];
    static AoskManifest sm;
    if (blk_kernel_read_timeout(CAP_R3_MANIFEST_SLOT_A, 8192ULL, 500) == 0) {
        ks_cpy(g_r3_disk_slot[0], (const u8 *)(uintptr_t)G_DMA_STAGE, 4096);
        ks_cpy(g_r3_disk_slot[1], (const u8 *)(uintptr_t)(G_DMA_STAGE + 4096ULL), 4096);
        g_r3_disk_slot_valid[0] = g_r3_disk_slot_valid[1] = 1u;
        g_r3_disk_slot_flushed[0] = g_r3_disk_slot_flushed[1] = 1u;
    } else {
        for (u32 si = 0; si < 2u; si++) {
            u64 sec_no = (si == 0u) ? CAP_R3_MANIFEST_SLOT_A : CAP_R3_MANIFEST_SLOT_B;
            if (blk_kernel_rw4k_timeout(sec_no, g_r3_disk_slot[si], 0, 500) == 0) {
                g_r3_disk_slot_valid[si] = 1u;
                g_r3_disk_slot_flushed[si] = 1u;
            }
        }
    }
    for (u32 slot_idx = 0; slot_idx < 2u; slot_idx++) {
        if (!g_r3_disk_slot_valid[slot_idx] || !ks_ct_eq(g_r3_disk_slot[slot_idx], (const u8 *)"AOSKBLK1", 8)) continue;
        u64 fgen = 0, bgen = 0; u32 bseq = 0, wctr = 0, plen = 0; u16 fl = 0;
        if (aosk_unseal_sector(g_aosk_r3_key, STORE_REGION3, g_r3_disk_slot[slot_idx],
                               &fgen, &bgen, &bseq, &wctr, &plen, &fl, pt) == 0 &&
            bseq == 0u && fl == 1u && fgen == bgen && fgen >= 1ULL && (((fgen & 1ULL) ? 0u : 1u) == slot_idx) &&
            ks_leaf_parse_manifest(pt, (i64)plen, (i64)fgen, 0, (u8 *)&sm, sizeof sm) == 1) {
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
                u64 df = 0, db = 0; u32 ds = 0, dw = 0, dp = 0; u16 dfl = 0;
                if (aosk_unseal_sector(g_aosk_r3_key, STORE_REGION3, db_sec, &df, &db, &ds, &dw, &dp, &dfl, db_pt) != 0 ||
                    ds != s || db != sm.seq_gen[s] || df != sm.seq_gen[s] || dw != sm.seq_wctr[s] ||
                    !ks_ct_eq(db_sec + 0x30, sm.seq_tag[s], 16u))
                    all_ok = 0;
            }
            if (all_ok) g_r3_slot_blocks_verified[slot_idx] = 1u;
        }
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
        g_r3_disk_slot_valid[rel_lba] = 1u;
        g_r3_disk_slot_flushed[rel_lba] = 0u;
        g_r3_slot_blocks_verified[rel_lba] = 0u;
    }
    g_r3_tx_writes[rel_lba] = tmp;
    spin_unlock_irqrestore(&frame_lock, rf);
    ks_zero(sha, sizeof sha);
    ks_zero(sc, sizeof sc);
}

void kkeystore_r3_on_blk_flush(void) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    if (g_r3_disk_slot_valid[0]) g_r3_disk_slot_flushed[0] = 1u;
    if (g_r3_disk_slot_valid[1]) g_r3_disk_slot_flushed[1] = 1u;
    (void)ks_leaf_r3_on_blk_flush((u8 *)g_r3_tx_writes, sizeof g_r3_tx_writes);
    spin_unlock_irqrestore(&frame_lock, rf);
}

void kkeystore_r3_invalidate_lba_locked(u32 rel_lba) {
    if (rel_lba < 256u) {
        ks_zero(&g_r3_tx_writes[rel_lba], sizeof g_r3_tx_writes[rel_lba]);
    }
    if (rel_lba < 2u) {
        g_r3_disk_slot_valid[rel_lba] = 0u;
        g_r3_disk_slot_flushed[rel_lba] = 0u;
        g_r3_slot_blocks_verified[rel_lba] = 0u;
    }
}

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
    return g_r3_disk_slot_valid[slot_idx] && g_r3_disk_slot_flushed[slot_idx] &&
           g_r3_slot_blocks_verified[slot_idx] &&
           aosk_auth_parse_manifest_buf(g_r3_disk_slot[slot_idx], gen, root, out_m);
}

void kkeystore_init_root(u64 aosu1_svn) {
    u8 rp[48];
    ks_zero(rp, sizeof rp);
    ks_wr_le32(rp + 20, KS_OP_MASK_ALL);
    u64 prf = spin_lock_irqsave(&permit_lock);
    /* Slot 0: root KeystoreCap owned by init (dom=2, gen=1), STORE_ALL (0^16). */
    (void)ks_leaf_cap_slot_op((u8 *)g_ks_caps, sizeof g_ks_caps, 0, rp, sizeof rp);
    ks_zero(g_dom_ks_dead_gen, sizeof g_dom_ks_dead_gen);
    g_aosu1_svn = aosu1_svn;
    spin_unlock_irqrestore(&permit_lock, prf);

    u64 frf = spin_lock_irqsave(&frame_lock);
    g_r3_bitmap_ready = 0;
    g_r3_write_frozen = 0;
    g_r3_inflight_writes = 0;
    ks_zero(g_r3_live_bitmap, sizeof g_r3_live_bitmap);
    ks_zero(g_r3_staged_bitmap, sizeof g_r3_staged_bitmap);
    ks_zero(g_r3_tx_writes, sizeof g_r3_tx_writes);
    spin_unlock_irqrestore(&frame_lock, frf);

    ks_zero(&g_cur_man, sizeof g_cur_man);
    aosk_zero_tx_meta();
    g_aosk_tx_token = 0;
    g_aosk_owner_gen = 0;
    g_aosk_seal_open = 0;
    g_aosk_reap_pending_gen = 0;
    /* Derive Region-3 AES-256-GCM-SIV key from KEK_root (Ring 0 only). */
    ktpm_hkdf_sha256_pub(g_tpm_kek_root, 32, "AOSK-R3-DATA-V1", g_aosk_r3_key);
}

/* --- Region-3 SYS_BLK_IO Write Admission & Drain (FrameLock) --- */
int kkeystore_r3_write_admit_locked(u32 lba) {
    if (!g_r3_bitmap_ready || g_r3_write_frozen || lba >= 256u ||
        ((g_r3_live_bitmap[lba >> 6] >> (lba & 63u)) & 1ULL) != 0ULL) {
        return 0;
    }
    g_r3_inflight_writes++;
    return 1;
}

void kkeystore_r3_write_done_locked(void) {
    if (g_r3_inflight_writes > 0) g_r3_inflight_writes--;
}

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
    u32 n = g_r3_inflight_writes;
    spin_unlock_irqrestore(&frame_lock, rf);
    return n;
}

/* --- Internal Pending-Transaction Cleanup & Domain Retirement Hooks --- */
static void aosk_clear_tx_state_locked(void) {
    for (int bi = 0; bi < 4; bi++) {
        g_r3_staged_bitmap[bi] = 0ULL;
        g_tx_sealed_mask[bi] = 0ULL;
        g_tx_alloc_bitmap[bi] = 0ULL;
    }
    ks_zero(g_r3_tx_writes, sizeof g_r3_tx_writes);
}

static i64 aosk_internal_abort_pending(void) {
    u8 cur[112];
    if (ktpm_fresh_read(cur) != 0 || !aosk_anchor_wellformed(cur)) {
        g_tpm_frozen = 1;
        g_aosk_seal_open = 0;
        u64 rf = spin_lock_irqsave(&frame_lock);
        g_r3_write_frozen = 1;
        spin_unlock_irqrestore(&frame_lock, rf);
        return AOS_ETPM_FAULT;
    }
    u64 pstate = ks_le64(cur + 56);
    if (pstate == AOSK_PEND_NONE) {
        u64 rf = spin_lock_irqsave(&frame_lock);
        aosk_clear_tx_state_locked();
        g_r3_write_frozen = 0;
        spin_unlock_irqrestore(&frame_lock, rf);
        aosk_zero_tx_meta();
        g_aosk_seal_open = 0; g_aosk_tx_token = 0; g_aosk_owner_gen = 0;
        ks_cpy(g_aosk_cur_anchor, cur, 112);
        return 0;
    }
    u8 next[112];
    aosk_anchor_next(cur, next, 8u, 0, 0);
    int settled = 0;
    if (ktpm_fresh_write_settled(cur, next, &settled) != 0) {
        g_tpm_frozen = 1; g_aosk_seal_open = 0;
        u64 rf = spin_lock_irqsave(&frame_lock);
        g_r3_write_frozen = 1;
        spin_unlock_irqrestore(&frame_lock, rf);
        return AOS_ETPM_FAULT;
    }
    ks_cpy(g_aosk_cur_anchor, next, 112);
    {
        u64 rf = spin_lock_irqsave(&frame_lock);
        aosk_clear_tx_state_locked();
        g_r3_write_frozen = 0;
        spin_unlock_irqrestore(&frame_lock, rf);
    }
    aosk_zero_tx_meta();
    g_aosk_seal_open = 0; g_aosk_tx_token = 0; g_aosk_owner_gen = 0;
    return 0;
}

void kkeystore_on_dom_cut1(u32 dom, u64 dying_gen) {
    /* Called under SchedLock inside cut1_end_locked; monotonically tracks dying generation. */
    if (dom < 16u && dying_gen > g_dom_ks_dead_gen[dom])
        __atomic_store_n(&g_dom_ks_dead_gen[dom], dying_gen, __ATOMIC_RELEASE);
}

static int kkeystore_finish_files_cut2_locked(u64 dying_gen) {
    /* Freeze Region-3 writes and verify g_r3_inflight_writes == 0 BEFORE aborting the pending AOSK
     * transaction or clearing g_r3_bitmap_ready, returning 0 immediately so BSP yields to sti;hlt
     * for VirtIO-Blk IRQs without blocking in TPM CRB I/O while a DMA write is still in flight. */
    {
        u64 rf = spin_lock_irqsave(&frame_lock);
        g_r3_write_frozen = 1;
        int infl = (g_r3_inflight_writes != 0);
        spin_unlock_irqrestore(&frame_lock, rf);
        if (infl) return 0;
    }
    if (g_aosk_tx_token != 0 && g_aosk_owner_dom == 3u && g_aosk_owner_gen <= dying_gen) {
#ifdef CAPSTONE_W1_TESTS
        /* Opus M-3 invariant: current CPU MUST NEVER hold lifecycle_lock across TPM CRB I/O! */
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
    g_r3_write_frozen = 1;
    int drained = (g_r3_inflight_writes == 0);
    if (drained) {
        aosk_clear_tx_state_locked();
        g_r3_bitmap_ready = 0;
        if (!g_tpm_frozen) g_r3_write_frozen = 0;
    }
    spin_unlock_irqrestore(&frame_lock, rf);
    return drained ? 1 : 0;
}

int kkeystore_on_dom_cut2(u32 dom, u64 dying_gen) {
    /* Invalidate all KeystoreCap records owned by (dom, dying_gen) under PermitLock. */
    u64 prf = spin_lock_irqsave(&permit_lock);
    for (u32 i = 0; i < 32u; i++) {
        if (g_ks_caps[i].live && g_ks_caps[i].owner_dom == dom &&
            (u64)g_ks_caps[i].owner_gen == dying_gen) {
            ks_revoke_subtree(i);
        }
    }
    spin_unlock_irqrestore(&permit_lock, prf);
    if (dom == 3u) {
        /* Opus M-3: never perform TPM CRB I/O under lifecycle_lock; record pending reap gen
         * monotonically and let kkeystore_reap_step() complete outside lifecycle_lock! */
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
    if (buf_va < U_LO || len > (U_HI - U_LO) || buf_va > (U_HI - len)) return 0;
    /* Strict lock order (V2.1 §2.3): hold FrameLock -> PermitLock -> SchedLock across
     * liveness check, full page-table validation, AND <= 4 KiB physical copy! */
    u64 frf = spin_lock_irqsave(&frame_lock);
    u64 prf = spin_lock_irqsave(&permit_lock);
    u64 srf = spin_lock_irqsave(&sched_lock);
    int live_ok = !ks_is_dom_dead(caller_dom, caller_gen) &&
                  cap_dom_is_live_slot(caller_slot) &&
                  doms[caller_slot].dom_id == caller_dom &&
                  doms[caller_slot].dom_gen == caller_gen;
    int ok = live_ok;
    u8 *pt = live_ok ? dom_pt(caller_slot) : 0;
    if (to_user) {
        /* Pass 1: validate every destination page is mapped and writable BEFORE any store. */
        for (u64 done = 0; ok && done < len;) {
            u64 cur_va = buf_va + done, pg = cur_va & ~(PG - 1ULL), off = cur_va & (PG - 1ULL);
            u64 chunk = (PG - off < len - done) ? (PG - off) : (len - done);
            if (upt_lookup(pt, PG, (i64)pg, 1) < 0) ok = 0;
            done += chunk;
        }
    }
    for (u64 done = 0; ok && done < len;) {
        u64 cur_va = buf_va + done, pg = cur_va & ~(PG - 1ULL), off = cur_va & (PG - 1ULL);
        u64 chunk = (PG - off < len - done) ? (PG - off) : (len - done);
        i64 pa = upt_lookup(pt, PG, (i64)pg, to_user);
        if (pa < 0) {
            ok = 0;
            break;
        }
        if (to_user) ks_cpy((u8 *)(u64)pa + off, (const u8 *)kbuf + done, chunk);
        else ks_cpy((u8 *)kbuf + done, (const u8 *)(u64)pa + off, chunk);
        done += chunk;
    }
    spin_unlock_irqrestore(&sched_lock, srf);
    spin_unlock_irqrestore(&permit_lock, prf);
    spin_unlock_irqrestore(&frame_lock, frf);
    if (!ok && !to_user) ks_zero(kbuf, len);
    return ok;
}
static int ks_copy_in(unsigned caller_slot, u32 caller_dom, u64 caller_gen,
                      void *dst, u64 buf_va, u64 len) {
    return ks_copy_user(caller_slot, caller_dom, caller_gen, buf_va, dst, len, 0);
}
static int ks_copy_out(unsigned caller_slot, u32 caller_dom, u64 caller_gen,
                       u64 buf_va, const void *src, u64 len) {
    return ks_copy_user(caller_slot, caller_dom, caller_gen, buf_va, (void *)src, len, 1);
}

/* --- Stage-1 Signature Conjunction Helper (C10a / C10b) --- */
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

static int aosk_tx_seal_log_has(u32 bseq, u32 wctr, const u8 tag[16], const u8 sha256[32]) {
    AoskTxSealRec key = { bseq, wctr, {0}, {0} };
    ks_cpy(key.tag, tag, 16u);
    ks_cpy(key.sha256, sha256, 32u);
    u32 cnt = g_tx_seal_count < 64u ? g_tx_seal_count : 64u;
    return ks_leaf_tx_seal_log_has((const u8 *)g_tx_seal_log, sizeof g_tx_seal_log, (i64)cnt, (const u8 *)&key, sizeof key) == 1;
}

static int aosk_c8_fresh_admit(u64 disk_gen, u64 anchor_gen, int root_match, int blocks_valid) {
    u8 c8_args[80];
    i64 fl = (root_match ? 1 : 0) | (blocks_valid ? 2 : 0) | (g_tpm_frozen ? 4 : 0);
    if (ks_leaf_pack_c8_args((i64)disk_gen, (i64)anchor_gen, fl, c8_args, sizeof c8_args) != 0) return 0;
    return cap_aosk_fresh_admit(c8_args, sizeof c8_args) == 1;
}

static i64 ks_done(i64 rc, u64 req_z, u64 rsp_z, u64 *rdx_out, u64 out_code) {
    if (req_z) ks_zero(g_ks_req_buf, req_z);
    if (rsp_z) ks_zero(g_ks_rsp_buf, rsp_z);
    if (rdx_out && out_code != ~0ULL) *rdx_out = out_code;
    ks_mutex_unlock();
    return rc;
}

/* --- SYS_KEYSTORE_OP (27) Dispatcher --- */
i64 kkeystore_syscall(unsigned caller_slot, u32 caller_dom, u64 caller_gen,
                      u64 ks_cap, u64 op, u64 arg1, u64 arg2,
                      u64 buf_va, u64 buf_len, u64 *rdx_out) {
    if (rdx_out) *rdx_out = BOOT_ERR_CLEAN;
    if (arg1 != 0 || arg2 != 0) return AOS_EINVAL;
    if (op < KS_OP_COUNTER_READ || op > KS_OP_AOSK_ATTACH_READ) return AOS_EINVAL;
    /* Sol M1 / Neon H4: reject unauthorized callers & invalid/revoked caps BEFORE g_ks_op_mutex! */
    if (caller_dom != 2u && caller_dom != 3u) return AOS_EPERM;
    u32 slot = (u32)(ks_cap & 0xFFFFFFFFu);
    u32 req_ep = (u32)(ks_cap >> 32);
    {
        u64 prf = spin_lock_irqsave(&permit_lock);
        int pre_alive = (slot < 32u && g_ks_caps[slot].live &&
                         g_ks_caps[slot].slot_epoch == req_ep && ks_ancestry_alive(slot));
        int pre_owner = pre_alive && (g_ks_caps[slot].owner_dom == caller_dom &&
                                      (u64)g_ks_caps[slot].owner_gen == caller_gen);
        spin_unlock_irqrestore(&permit_lock, prf);
        if (!pre_alive) return AOS_EREVOKED;
        if (!pre_owner) return AOS_EPERM;
    }
    if (!ks_mutex_trylock()) return AOS_EAGAIN;

    /* Re-validate & snapshot cap record under PermitLock after acquiring g_ks_op_mutex. */
    KeystoreCapRecord cap_snap;
    ks_zero(&cap_snap, sizeof cap_snap);
    int cap_alive = 0, anc_ok = 0;
    {
        u64 prf = spin_lock_irqsave(&permit_lock);
        if (slot < 32u && g_ks_caps[slot].live && g_ks_caps[slot].slot_epoch == req_ep) {
            cap_snap = g_ks_caps[slot];
            anc_ok = ks_ancestry_alive(slot);
            cap_alive = anc_ok;
        }
        spin_unlock_irqrestore(&permit_lock, prf);
    }
    if (!cap_alive) {
        ks_mutex_unlock();
        return AOS_EREVOKED;
    }
    /* C1: Strictly authenticate caller identity against cap owner (never derive from cap). */
    if (cap_snap.owner_dom != caller_dom || (u64)cap_snap.owner_gen != caller_gen) {
        ks_mutex_unlock();
        return AOS_EPERM;
    }
    u32 bm_ready_snap = 0;
    {
        u64 rf = spin_lock_irqsave(&frame_lock);
        bm_ready_snap = g_r3_bitmap_ready;
        spin_unlock_irqrestore(&frame_lock, rf);
    }

    /* Call extracted Typed Alien-S admission leaf cap_ks_op_admit (C9). */
    u8 admit_args[184];
    u64 ap[11] = {
        op, caller_dom, caller_gen, anc_ok ? 1ULL : 0ULL, req_ep,
        ((op <= 4u) || ks_ct_eq(cap_snap.store_id, STORE_REGION3, 16)) ? 1ULL : 0ULL,
        bm_ready_snap ? 1ULL : 0ULL, g_aosk_tx_token != 0 ? 1ULL : 0ULL,
        g_tpm_frozen ? 1ULL : 0ULL, ks_is_dom_dead(caller_dom, caller_gen) ? 1ULL : 0ULL, 1ULL
    };
    if (ks_leaf_build_admit_args((const u8 *)&cap_snap, sizeof cap_snap, (const u8 *)ap, sizeof ap,
                                 admit_args, sizeof admit_args) != 0)
        return ks_done(AOS_EPERM, 0, 0, 0, ~0ULL);

    if (op == KS_OP_COUNTER_READ) {
        if (buf_len < 8u || buf_va == 0) return ks_done(AOS_EINVAL, 0, 0, 0, ~0ULL);
        if (cap_ks_op_admit(admit_args, sizeof admit_args) != 1) return ks_done(AOS_EPERM, 0, 0, 0, ~0ULL);
        ks_wr_le64(g_ks_rsp_buf, g_tpm_effective_svn);
        if (!ks_copy_out(caller_slot, caller_dom, caller_gen, buf_va, g_ks_rsp_buf, 8))
            return ks_done(AOS_EFAULT, 0, 8, 0, ~0ULL);
        return ks_done(0, 0, 8, rdx_out, BOOT_OK);
    }

    if (op == KS_OP_COUNTER_ADVANCE) {
        if (buf_len < 8u || buf_va == 0) return ks_done(AOS_EINVAL, 0, 0, 0, ~0ULL);
        if (!ks_copy_in(caller_slot, caller_dom, caller_gen, g_ks_req_buf, buf_va, 8))
            return ks_done(AOS_EFAULT, 0, 0, 0, ~0ULL);
        u64 target_svn = ks_le64(g_ks_req_buf);
        ks_wr_le64(admit_args + 112, target_svn);
        ks_wr_le64(admit_args + 120, g_aosu1_svn);
        ks_wr_le64(admit_args + 128, g_tpm_effective_svn);
        if (cap_ks_op_admit(admit_args, sizeof admit_args) != 1 ||
            target_svn != g_aosu1_svn || g_aosu1_svn < g_tpm_effective_svn ||
            (g_aosu1_svn - g_tpm_effective_svn) > 16ULL)
            return ks_done(AOS_EPERM, 8, 0, 0, ~0ULL);
        u64 delta = g_aosu1_svn - g_tpm_effective_svn;
        if (delta == 0ULL) {
            /* No advance happened: return success without transitioning HEALTH_LIVE -> HEALTH_COMMITTED. */
            ks_wr_le64(g_ks_rsp_buf, g_tpm_effective_svn);
            if (!ks_copy_out(caller_slot, caller_dom, caller_gen, buf_va, g_ks_rsp_buf, 8))
                return ks_done(AOS_EFAULT, 8, 8, 0, ~0ULL);
            return ks_done(0, 8, 8, rdx_out, BOOT_OK);
        }
        /* Enforce kernel critical-service health gate (HEALTH_LIVE -> HEALTH_ADVANCING) BEFORE burning
         * any oneshot cap or issuing TPM NV counter increments. */
        if (!cap_health_begin_advance()) return ks_done(AOS_EPERM, 8, 0, 0, ~0ULL);
        int burned_oneshot = 0;
        if (cap_snap.flags & KS_CAP_FLAG_ONESHOT) {
            u64 prf = spin_lock_irqsave(&permit_lock);
            ks_revoke_subtree(slot);
            spin_unlock_irqrestore(&permit_lock, prf);
            burned_oneshot = 1;
        }
        for (u64 i = 0; i < delta; i++) {
            if (ktpm_ctr_svn_increment() != 0) {
                g_tpm_frozen = 1;
                cap_health_finish_advance(0);
                return ks_done(AOS_ETPM_FAULT, 8, 0, rdx_out, BOOT_ERR_INDET);
            }
            g_tpm_effective_svn++;
        }
        cap_health_finish_advance(1);
        ks_wr_le64(g_ks_rsp_buf, g_tpm_effective_svn);
        if (!ks_copy_out(caller_slot, caller_dom, caller_gen, buf_va, g_ks_rsp_buf, 8))
            return ks_done(AOS_EFAULT, 8, 8, rdx_out, (delta > 0 || burned_oneshot) ? BOOT_COMMITTED_REPAIR : ~0ULL);
        return ks_done(0, 8, 8, rdx_out, BOOT_OK);
    }

    if (op == KS_OP_CAP_MINT) {
        if (buf_len < 32u || buf_va == 0) { ks_mutex_unlock(); return AOS_EINVAL; }
        if (!ks_copy_in(caller_slot, caller_dom, caller_gen, g_ks_req_buf, buf_va, 32)) {
            ks_mutex_unlock(); return AOS_EFAULT;
        }
        if (ks_leaf_check_mint_req(g_ks_req_buf, 32, (const u8 *)&cap_snap, sizeof cap_snap,
                                   admit_args, sizeof admit_args) != 0)
            return ks_done(AOS_EINVAL, 32, 0, 0, ~0ULL);
        u32 tgt_dom = ks_le32(g_ks_req_buf + 0);
        u32 req_mask = ks_le32(g_ks_req_buf + 4);
        u32 req_flags = ks_le32(g_ks_req_buf + 8);
        const u8 *req_store = g_ks_req_buf + 16;
        if (cap_ks_op_admit(admit_args, sizeof admit_args) != 1)
            return ks_done((req_flags & ~KS_CAP_FLAG_ONESHOT) ? AOS_EINVAL : AOS_EPERM, 32, 0, 0, ~0ULL);
        /* Capture real target domain generation under SchedLock. */
        u64 srf = spin_lock_irqsave(&sched_lock);
        int tslot = cap_find_live_slot_by_dom_id(tgt_dom);
        u64 tgt_gen = (tslot >= 0) ? doms[(unsigned)tslot].dom_gen : 0ULL;
        spin_unlock_irqrestore(&sched_lock, srf);
        if (tslot < 0) {
            if (caller_slot < ST_ND) {
                ks_zero(g_ks_req_buf, 32);
                ks_mutex_unlock();
                return AOS_ESTALE;
            }
            tgt_gen = 1ULL;
        }
        u32 free_slot = 32u;
        u32 new_ep = 0u;
        int tgt_dead = 0;
        int parent_dead = 0;
        {
            u64 prf = spin_lock_irqsave(&permit_lock);
            /* L6: recheck parent cap and target domain liveness under PermitLock (nested
             * SchedLock matches ks_copy_in/ks_copy_out lock order) so minting for an already-dead
             * domain cannot leak a table slot! */
            if (!g_ks_caps[slot].live || g_ks_caps[slot].slot_epoch != cap_snap.slot_epoch) {
                parent_dead = 1;
            } else if (caller_slot < ST_ND) {
                u64 srf2 = spin_lock_irqsave(&sched_lock);
                int tslot2 = cap_find_live_slot_by_dom_id(tgt_dom);
                if (tslot2 < 0 || doms[(unsigned)tslot2].dom_gen != tgt_gen ||
                    ks_is_dom_dead(tgt_dom, tgt_gen)) {
                    tgt_dead = 1;
                }
                spin_unlock_irqrestore(&sched_lock, srf2);
            } else if (ks_is_dom_dead(tgt_dom, tgt_gen)) {
                tgt_dead = 1;
            }
            if (!parent_dead && !tgt_dead) {
                free_slot = (u32)ks_leaf_cap_tree((u8 *)g_ks_caps, sizeof g_ks_caps, 3, 0, 0, 0);
                if (free_slot < 32u) {
                    u8 mp[48];
                    ks_zero(mp, sizeof mp);
                    ks_wr_le32(mp + 0, free_slot);
                    ks_wr_le32(mp + 4, tgt_dom);
                    ks_wr_le32(mp + 8, (u32)tgt_gen);
                    ks_wr_le32(mp + 12, slot);
                    ks_wr_le32(mp + 16, cap_snap.slot_epoch);
                    ks_wr_le32(mp + 20, cap_snap.op_mask & req_mask);
                    ks_wr_le32(mp + 24, req_flags);
                    ks_cpy(mp + 32, req_store, 16);
                    new_ep = (u32)ks_leaf_cap_slot_op((u8 *)g_ks_caps, sizeof g_ks_caps, 1, mp, sizeof mp);
                }
            }
            spin_unlock_irqrestore(&permit_lock, prf);
        }
        if (parent_dead) return ks_done(AOS_EREVOKED, 32, 0, 0, ~0ULL);
        if (tgt_dead) return ks_done(AOS_ESTALE, 32, 0, 0, ~0ULL);
        if (free_slot >= 32u) return ks_done(AOS_ENOMEM, 32, 0, 0, ~0ULL);
        ks_wr_le64(g_ks_rsp_buf, ((u64)new_ep << 32) | (u64)free_slot);
        if (!ks_copy_out(caller_slot, caller_dom, caller_gen, buf_va, g_ks_rsp_buf, 8)) {
            /* Roll back newly minted slot on copyout fault (preserving bumped slot_epoch). */
            u8 rb[48];
            ks_zero(rb, sizeof rb);
            ks_wr_le32(rb + 0, free_slot);
            ks_wr_le32(rb + 28, new_ep);
            u64 prf = spin_lock_irqsave(&permit_lock);
            (void)ks_leaf_cap_slot_op((u8 *)g_ks_caps, sizeof g_ks_caps, 2, rb, sizeof rb);
            spin_unlock_irqrestore(&permit_lock, prf);
            return ks_done(AOS_EFAULT, 32, 8, 0, ~0ULL);
        }
        return ks_done(0, 32, 8, rdx_out, BOOT_OK);
    }

    if (op == KS_OP_CAP_REVOKE) {
        if (buf_len < 8u || buf_va == 0) return ks_done(AOS_EINVAL, 0, 0, 0, ~0ULL);
        if (!ks_copy_in(caller_slot, caller_dom, caller_gen, g_ks_req_buf, buf_va, 8))
            return ks_done(AOS_EFAULT, 0, 0, 0, ~0ULL);
        u64 tgt_cap = ks_le64(g_ks_req_buf);
        u32 tslot = (u32)(tgt_cap & 0xFFFFFFFFu), treq_ep = (u32)(tgt_cap >> 32);
        int tgt_live = 0, is_desc = 0;
        {
            u64 prf = spin_lock_irqsave(&permit_lock);
            if (tslot < 32u && g_ks_caps[tslot].live && g_ks_caps[tslot].slot_epoch == treq_ep) {
                tgt_live = 1;
                is_desc = ks_is_descendant(slot, cap_snap.slot_epoch, tslot);
            }
            spin_unlock_irqrestore(&permit_lock, prf);
        }
        if (!tgt_live) return ks_done(AOS_EREVOKED, 8, 0, 0, ~0ULL);
        ks_wr_le64(admit_args + 136, is_desc ? 1ULL : 0ULL);
        if (cap_ks_op_admit(admit_args, sizeof admit_args) != 1) return ks_done(AOS_EPERM, 8, 0, 0, ~0ULL);
        {
            u64 prf = spin_lock_irqsave(&permit_lock);
            if (g_ks_caps[tslot].live && g_ks_caps[tslot].slot_epoch == treq_ep) ks_revoke_subtree(tslot);
            spin_unlock_irqrestore(&permit_lock, prf);
        }
        return ks_done(0, 8, 0, rdx_out, BOOT_OK);
    }

    if (op == KS_OP_AOSK_ATTACH_READ) {
        if (buf_len < 56u || buf_va == 0) return ks_done(AOS_EINVAL, 0, 0, 0, ~0ULL);
        if (bm_ready_snap == 0 || g_aosk_tx_token != 0) return ks_done(AOS_EBUSY, 0, 0, 0, ~0ULL);
        if (cap_ks_op_admit(admit_args, sizeof admit_args) != 1) return ks_done(AOS_EPERM, 0, 0, 0, ~0ULL);
        encode_reconcile_out(g_aosk_cur_anchor, g_ks_rsp_buf);
        if (!ks_copy_out(caller_slot, caller_dom, caller_gen, buf_va, g_ks_rsp_buf, 56))
            return ks_done(AOS_EFAULT, 0, 56, 0, ~0ULL);
        return ks_done(0, 0, 56, rdx_out, BOOT_OK);
    }

    if (op == KS_OP_AOSK_RECONCILE) {
        if (buf_len < 56u || buf_va == 0) return ks_done(AOS_EINVAL, 0, 0, 0, ~0ULL);
        if (bm_ready_snap != 0 || g_aosk_tx_token != 0) return ks_done(AOS_EBUSY, 0, 0, 0, ~0ULL);
        if (cap_ks_op_admit(admit_args, sizeof admit_args) != 1) return ks_done(AOS_EPERM, 0, 0, 0, ~0ULL);
        u8 anchor[112];
        if (ktpm_fresh_read(anchor) != 0) {
            g_tpm_frozen = 1;
            return ks_done(AOS_ETPM_FAULT, 0, 0, rdx_out, BOOT_ERR_INDET);
        }
        if (!aosk_anchor_wellformed(anchor)) {
            g_tpm_frozen = 1;
            return ks_done(AOS_ETPM_TAMPER, 0, 0, rdx_out, BOOT_ERR_INDET);
        }
        u8 gen_done = anchor[0];
        u64 pstate = ks_le64(anchor + 56);
        u64 outcome = BOOT_OK;
        if (gen_done == 0u) {
            if (pstate == AOSK_PEND_GENESIS_RESERVED) {
                u8 next[112];
                aosk_anchor_next(anchor, next, 0u, 0, 0);
                int settled = 0;
                if (ktpm_fresh_write_settled(anchor, next, &settled) != 0) {
                    g_tpm_frozen = 1;
                    return ks_done(AOS_ETPM_FAULT, 0, 0, rdx_out, BOOT_ERR_INDET);
                }
                ks_cpy(anchor, next, 112);
                outcome = BOOT_COMMITTED_REPAIR;
            }
            ks_cpy(g_aosk_cur_anchor, anchor, 112);
        } else {
            static AoskManifest rec_man;
            u64 cur_gen = ks_le64(anchor + 8);
            u64 pend_gen = ks_le64(anchor + 64);
            int promote_pend = 0;
            int retain_cur = 0;
            if (pstate == AOSK_PEND_STAGED &&
                aosk_verify_candidate_state(caller_slot, pend_gen, anchor + 72, &rec_man) &&
                aosk_c8_fresh_admit(pend_gen, pend_gen, 1, 1)) {
                promote_pend = 1;
            } else if (aosk_verify_candidate_state(caller_slot, cur_gen, anchor + 16, &rec_man) &&
                       aosk_c8_fresh_admit(cur_gen, cur_gen, 1, 1)) {
                retain_cur = 1;
            }
            if (!promote_pend && !retain_cur) {
                ks_zero(&rec_man, sizeof rec_man);
                g_tpm_frozen = 1;
                u64 rf = spin_lock_irqsave(&frame_lock);
                g_r3_write_frozen = 1;
                g_r3_bitmap_ready = 0;
                spin_unlock_irqrestore(&frame_lock, rf);
                return ks_done(AOS_EAOSK_STALE, 0, 0, rdx_out, BOOT_ERR_INDET);
            }
            if (promote_pend || pstate == AOSK_PEND_RESERVED || pstate == AOSK_PEND_STAGED) {
                u8 next[112];
                aosk_anchor_next(anchor, next, promote_pend ? 1u : 2u, 0, 0);
                int settled = 0;
                if (ktpm_fresh_write_settled(anchor, next, &settled) != 0) {
                    ks_zero(&rec_man, sizeof rec_man);
                    g_tpm_frozen = 1;
                    u64 rf = spin_lock_irqsave(&frame_lock);
                    g_r3_write_frozen = 1;
                    g_r3_bitmap_ready = 0;
                    spin_unlock_irqrestore(&frame_lock, rf);
                    return ks_done(AOS_ETPM_FAULT, 0, 0, rdx_out, BOOT_ERR_INDET);
                }
                ks_cpy(anchor, next, 112);
                outcome = BOOT_COMMITTED_REPAIR;
            }
            ks_cpy(g_aosk_cur_anchor, anchor, 112);
            g_cur_man = rec_man;
            ks_zero(&rec_man, sizeof rec_man);
            aosk_zero_tx_meta();
            u64 active_gen = ks_le64(anchor + 8);
            u64 rebuilt_bm[4];
            aosk_rebuild_bitmap(&g_cur_man, active_gen, (caller_slot >= ST_ND && active_gen > 1ULL) ? 0 : 1, rebuilt_bm);
            u64 rf = spin_lock_irqsave(&frame_lock);
            for (int bi = 0; bi < 4; bi++) g_r3_live_bitmap[bi] = rebuilt_bm[bi];
            aosk_clear_tx_state_locked();
            g_r3_write_frozen = 0;
            g_r3_bitmap_ready = 1;
            spin_unlock_irqrestore(&frame_lock, rf);
        }
        encode_reconcile_out(g_aosk_cur_anchor, g_ks_rsp_buf);
        if (!ks_copy_out(caller_slot, caller_dom, caller_gen, buf_va, g_ks_rsp_buf, 56))
            return ks_done(AOS_EFAULT, 0, 56, rdx_out, (outcome == BOOT_COMMITTED_REPAIR) ? BOOT_COMMITTED_REPAIR : BOOT_ERR_CLEAN);
        return ks_done(0, 0, 56, rdx_out, outcome);
    }

    if (op == KS_OP_AOSK_GENESIS) {
        if (buf_len < 48u || buf_va == 0) return ks_done(AOS_EINVAL, 0, 0, 0, ~0ULL);
        if (cap_ks_op_admit(admit_args, sizeof admit_args) != 1) return ks_done(AOS_EPERM, 0, 0, 0, ~0ULL);
        u8 anchor[112];
        if (ktpm_fresh_read(anchor) != 0 || !aosk_anchor_wellformed(anchor)) {
            g_tpm_frozen = 1;
            return ks_done(AOS_ETPM_FAULT, 0, 0, rdx_out, BOOT_ERR_INDET);
        }
        u64 gst[7] = {2, 0, 0, 0, 0, 0, 0};
        i64 gchk = ks_leaf_check_tx_op(anchor, 16, (const u8 *)gst, sizeof gst, anchor, 112);
        if (gchk != 0) return ks_done(gchk == -3 ? AOS_EPERM : AOS_EAOSK_STALE, 0, 0, 0, ~0ULL);
        u64 old_floor = ks_le64(anchor + 48);
        /* Write 1: reserve-before-seal (PEND_GENESIS_RESERVED), then Write 2: gen=1 empty root. */
        u8 w1[112], w2[112], gen_root[32];
        aosk_anchor_next(anchor, w1, 3u, 0, 0);
        int settled1 = 0, settled2 = 0;
        if (ktpm_fresh_write_settled(anchor, w1, &settled1) != 0) {
            g_tpm_frozen = 1;
            return ks_done(AOS_ETPM_FAULT, 0, 0, rdx_out, BOOT_ERR_INDET);
        }
        aosk_gen1_empty_root(gen_root);
        ks_cpy(w2 + 16, gen_root, 32);
        aosk_anchor_next(anchor, w2, 4u, 0, 0);
        if (ktpm_fresh_write_settled(w1, w2, &settled2) != 0) {
            g_tpm_frozen = 1;
            return ks_done(AOS_ETPM_FAULT, 0, 0, rdx_out, BOOT_ERR_INDET);
        }
        ks_cpy(g_aosk_cur_anchor, w2, 112);
        ks_zero(&g_cur_man, sizeof g_cur_man);
        u64 rebuilt_bm[4];
        aosk_rebuild_bitmap(&g_cur_man, 1ULL, 1, rebuilt_bm);
        {
            u64 rf = spin_lock_irqsave(&frame_lock);
            for (int bi = 0; bi < 4; bi++) g_r3_live_bitmap[bi] = rebuilt_bm[bi];
            aosk_clear_tx_state_locked();
            g_r3_write_frozen = 0;
            g_r3_bitmap_ready = 1;
            spin_unlock_irqrestore(&frame_lock, rf);
        }
        ks_wr_le64(g_ks_rsp_buf + 0, 1ULL);
        ks_wr_le64(g_ks_rsp_buf + 8, old_floor + 3ULL);
        ks_cpy(g_ks_rsp_buf + 16, gen_root, 32);
        if (!ks_copy_out(caller_slot, caller_dom, caller_gen, buf_va, g_ks_rsp_buf, 48))
            return ks_done(AOS_EFAULT, 0, 48, rdx_out, BOOT_COMMITTED_REPAIR);
        return ks_done(0, 0, 48, rdx_out, BOOT_OK);
    }

    if (op == KS_OP_AOSK_RESERVE) {
        if (buf_len < 24u || buf_va == 0) return ks_done(AOS_EINVAL, 0, 0, 0, ~0ULL);
        if (bm_ready_snap != 1 || g_aosk_tx_token != 0) return ks_done(AOS_EBUSY, 0, 0, 0, ~0ULL);
        if (cap_ks_op_admit(admit_args, sizeof admit_args) != 1) return ks_done(AOS_EPERM, 0, 0, 0, ~0ULL);
        if (!ks_copy_in(caller_slot, caller_dom, caller_gen, g_ks_req_buf, buf_va, 16))
            return ks_done(AOS_EFAULT, 0, 0, 0, ~0ULL);
        u64 next_gen = ks_le64(g_ks_req_buf + 0);
        u32 blk_cnt = ks_le32(g_ks_req_buf + 8);
        u32 rsv = ks_le32(g_ks_req_buf + 12);
        if (rsv != 0u || blk_cnt < 1u || blk_cnt > 64u) return ks_done(AOS_EINVAL, 16, 0, 0, ~0ULL);
        u8 anchor[112];
        if (ktpm_fresh_read(anchor) != 0 || !aosk_anchor_wellformed(anchor)) {
            g_tpm_frozen = 1;
            return ks_done(AOS_ETPM_FAULT, 16, 0, rdx_out, BOOT_ERR_INDET);
        }
        i64 rchk = ks_leaf_check_reserve_req(g_ks_req_buf, 16, anchor, 112);
        if (rchk != 0) return ks_done(rchk == -1 ? AOS_EINVAL : AOS_EAOSK_STALE, 16, 0, 0, ~0ULL);
        u64 cur_floor = ks_le64(anchor + 48);
        u8 next[112];
        aosk_anchor_next(anchor, next, 5u, next_gen, blk_cnt);
        int settled = 0;
        if (ktpm_fresh_write_settled(anchor, next, &settled) != 0) {
            g_tpm_frozen = 1;
            return ks_done(AOS_ETPM_FAULT, 16, 0, rdx_out, BOOT_ERR_INDET);
        }
        g_aosk_tx_token = ++g_aosk_tx_seq;
        g_aosk_tx_gen = next_gen;
        g_aosk_owner_dom = caller_dom;
        g_aosk_owner_gen = caller_gen;
        g_aosk_seal_open = 1;
        g_aosk_old_floor = (u32)cur_floor;
        g_aosk_next_wctr = (u32)cur_floor;
        g_aosk_limit_wctr = (u32)(cur_floor + blk_cnt);
        {
            u64 rf = spin_lock_irqsave(&frame_lock);
            aosk_clear_tx_state_locked();
            spin_unlock_irqrestore(&frame_lock, rf);
        }
        ks_zero(g_tx_sealed_lba, sizeof g_tx_sealed_lba);
        ks_zero(g_tx_sealed_wctr, sizeof g_tx_sealed_wctr);
        ks_zero(g_tx_sealed_tag, sizeof g_tx_sealed_tag);
        ks_zero(g_tx_seal_log, sizeof g_tx_seal_log);
        g_tx_seal_count = 0;
        ks_wr_le64(g_ks_rsp_buf + 0, g_aosk_tx_token);
        ks_wr_le64(g_ks_rsp_buf + 8, cur_floor);
        ks_wr_le64(g_ks_rsp_buf + 16, cur_floor + blk_cnt);
        if (!ks_copy_out(caller_slot, caller_dom, caller_gen, buf_va, g_ks_rsp_buf, 24)) {
            /* Abort reservation on copyout fault so tx_token is never leaked or wedged. */
            i64 ab = aosk_internal_abort_pending();
            return ks_done(AOS_EFAULT, 16, 24, rdx_out, (ab == 0) ? BOOT_ERR_CLEAN : BOOT_ERR_INDET);
        }
        return ks_done(0, 16, 24, rdx_out, BOOT_OK);
    }

    if (op == KS_OP_AOSK_SEAL_BLOCK) {
        if (buf_len < 4096u || buf_va == 0) return ks_done(AOS_EINVAL, 0, 0, 0, ~0ULL);
        if (cap_ks_op_admit(admit_args, sizeof admit_args) != 1) return ks_done(AOS_EPERM, 0, 0, 0, ~0ULL);
        if (!ks_copy_in(caller_slot, caller_dom, caller_gen, g_ks_req_buf, buf_va, 4056))
            return ks_done(AOS_EFAULT, 0, 0, 0, ~0ULL);
        u32 bseq = ks_le32(g_ks_req_buf + 8);
        u16 fl = ks_le16(g_ks_req_buf + 12);
        u32 plen = ks_le32(g_ks_req_buf + 16);
        u64 sst[13] = {
            g_aosk_tx_token, caller_dom, g_aosk_owner_dom, caller_gen, g_aosk_owner_gen,
            (u64)g_aosk_seal_open, g_aosk_next_wctr, g_aosk_limit_wctr, g_tx_seal_count,
            g_tx_sealed_mask[0], g_tx_sealed_mask[1], g_tx_sealed_mask[2], g_tx_sealed_mask[3]
        };
        i64 schk = ks_leaf_check_seal_req(g_ks_req_buf, 24, (const u8 *)sst, sizeof sst);
        if (schk != 0) return ks_done(schk == -1 ? AOS_EINVAL : AOS_EAOSK_STALE, 4056, 0, 0, ~0ULL);
        u32 wctr = g_aosk_next_wctr++;
        i64 rc = aosk_seal_sector(g_aosk_r3_key, STORE_REGION3, g_aosk_tx_gen, g_aosk_tx_gen,
                                  bseq, wctr, fl, plen, g_ks_req_buf + 24, g_ks_rsp_buf);
        if (rc != 0) return ks_done(rc, 4056, 4096, 0, ~0ULL);
        u8 sec_sha[32], sc[512];
        if (cap_sha256(g_ks_rsp_buf, 4096, sec_sha, 32, sc, sizeof sc) != 0) {
            ks_zero(sec_sha, sizeof sec_sha); ks_zero(sc, sizeof sc);
            return ks_done(AOS_EAOSK_STALE, 4056, 4096, 0, ~0ULL);
        }
        ks_zero(sc, sizeof sc);
        int free_lba = -1;
        if (caller_slot >= ST_ND && bseq >= 1u) {
            u64 rf = spin_lock_irqsave(&frame_lock);
            free_lba = aosk_alloc_free_lba(wctr);
            spin_unlock_irqrestore(&frame_lock, rf);
            if (free_lba < 0) {
                ks_zero(sec_sha, sizeof sec_sha);
                return ks_done(AOS_ENOMEM, 4056, 4096, 0, ~0ULL);
            }
        }
        if (!ks_copy_out(caller_slot, caller_dom, caller_gen, buf_va, g_ks_rsp_buf, 4096)) {
            if (free_lba >= 0) {
                u64 rf = spin_lock_irqsave(&frame_lock);
                g_tx_alloc_bitmap[(u32)free_lba >> 6] &= ~(1ULL << ((u32)free_lba & 63u));
                spin_unlock_irqrestore(&frame_lock, rf);
            }
            ks_zero(sec_sha, sizeof sec_sha);
            return ks_done(AOS_EFAULT, 4056, 4096, 0, ~0ULL);
        }
        AoskTxSealRec *sr = &g_tx_seal_log[g_tx_seal_count++];
        sr->bseq = bseq;
        sr->wctr = wctr;
        ks_cpy(sr->tag, g_ks_rsp_buf + 0x30, 16u);
        ks_cpy(sr->sha256, sec_sha, 32u);
        ks_zero(sec_sha, sizeof sec_sha);
        g_tx_sealed_mask[bseq >> 6] |= (1ULL << (bseq & 63u));
        if (free_lba >= 0) g_tx_sealed_lba[bseq] = (u8)free_lba;
        g_tx_sealed_wctr[bseq] = wctr;
        ks_cpy(g_tx_sealed_tag[bseq], g_ks_rsp_buf + 0x30, 16u);
        return ks_done(0, 4056, 4096, rdx_out, BOOT_OK);
    }

    if (op == KS_OP_AOSK_UNSEAL_BLOCK) {
        if (buf_len < 4096u || buf_va == 0) return ks_done(AOS_EINVAL, 0, 0, 0, ~0ULL);
        if (cap_ks_op_admit(admit_args, sizeof admit_args) != 1) return ks_done(AOS_EPERM, 0, 0, 0, ~0ULL);
        /* Require reconciled live manifest before unsealing any Region-3 block. */
        if (bm_ready_snap != 1) return ks_done(AOS_EBUSY, 0, 0, 0, ~0ULL);
        if (!ks_copy_in(caller_slot, caller_dom, caller_gen, g_ks_req_buf, buf_va, 4096))
            return ks_done(AOS_EFAULT, 0, 0, 0, ~0ULL);
        u8 sec_sha[32], sc[512], sec_tag[16];
        int sha_ok = (cap_sha256(g_ks_req_buf, 4096, sec_sha, 32, sc, sizeof sc) == 0);
        ks_cpy(sec_tag, g_ks_req_buf + 0x30, 16u);
        u64 fgen = 0, bgen = 0; u32 bseq = 0, wctr = 0, plen = 0; u16 fl = 0;
        i64 rc = sha_ok ? aosk_unseal_sector(g_aosk_r3_key, STORE_REGION3, g_ks_req_buf,
                                             &fgen, &bgen, &bseq, &wctr, &plen, &fl, g_ks_rsp_buf + 32)
                        : AOS_EAOSK_STALE;
        ks_zero(sc, sizeof sc);
        if (rc != 0) {
            ks_zero(sec_sha, sizeof sec_sha); ks_zero(sec_tag, sizeof sec_tag);
            return ks_done(rc, 4096, 4064, 0, ~0ULL);
        }
        u8 m_meta[72];
        ks_wr_le64(m_meta + 0, fgen); ks_wr_le64(m_meta + 8, bgen);
        ks_wr_le32(m_meta + 16, bseq); ks_wr_le32(m_meta + 20, wctr);
        ks_cpy(m_meta + 24, sec_tag, 16); ks_cpy(m_meta + 40, sec_sha, 32);
        int member_ok = ks_leaf_check_unseal_member((const u8 *)&g_cur_man, sizeof g_cur_man,
                                                    g_aosk_cur_anchor, 112, m_meta, sizeof m_meta) == 1;
        ks_zero(m_meta, sizeof m_meta);
        ks_zero(sec_sha, sizeof sec_sha);
        ks_zero(sec_tag, sizeof sec_tag);
        if (!member_ok) return ks_done(AOS_EAOSK_STALE, 4096, 4064, 0, ~0ULL);
        u8 uprep[104];
        if (ks_leaf_unseal_prep(g_ks_req_buf, 4096, STORE_REGION3, 16, uprep, sizeof uprep) != 0 ||
            ks_leaf_pack_unseal_rsp(uprep, sizeof uprep, g_ks_rsp_buf, 32) != 0) {
            ks_zero(uprep, sizeof uprep);
            return ks_done(AOS_EAOSK_STALE, 4096, 4064, 0, ~0ULL);
        }
        ks_zero(uprep, sizeof uprep);
        if (!ks_copy_out(caller_slot, caller_dom, caller_gen, buf_va, g_ks_rsp_buf, 4064))
            return ks_done(AOS_EFAULT, 4096, 4064, 0, ~0ULL);
        return ks_done(0, 4096, 4064, rdx_out, BOOT_OK);
    }

    if (op == KS_OP_AOSK_STAGE_ROOT) {
        if (buf_len < 56u || buf_va == 0) return ks_done(AOS_EINVAL, 0, 0, 0, ~0ULL);
        if (cap_ks_op_admit(admit_args, sizeof admit_args) != 1) return ks_done(AOS_EPERM, 0, 0, 0, ~0ULL);
        if (!ks_copy_in(caller_slot, caller_dom, caller_gen, g_ks_req_buf, buf_va, 56))
            return ks_done(AOS_EFAULT, 0, 0, 0, ~0ULL);
        u64 next_gen = ks_le64(g_ks_req_buf + 8);
        const u8 *pend_root = g_ks_req_buf + 16;
        u32 mirror_lba = ks_le32(g_ks_req_buf + 48);
        u64 live_bm_snap[4], alloc_bm_snap[4];
        {
            u64 rf = spin_lock_irqsave(&frame_lock);
            for (int bi = 0; bi < 4; bi++) {
                live_bm_snap[bi] = g_r3_live_bitmap[bi];
                alloc_bm_snap[bi] = g_tx_alloc_bitmap[bi];
            }
            spin_unlock_irqrestore(&frame_lock, rf);
        }
        u64 sr_st[15] = {
            g_aosk_tx_token, g_aosk_tx_gen, caller_dom, g_aosk_owner_dom, caller_gen, g_aosk_owner_gen,
            (u64)g_aosk_seal_open, live_bm_snap[0], live_bm_snap[1], live_bm_snap[2], live_bm_snap[3],
            alloc_bm_snap[0], alloc_bm_snap[1], alloc_bm_snap[2], alloc_bm_snap[3]
        };
        i64 stchk = ks_leaf_check_stage_req(g_ks_req_buf, 56, (const u8 *)sr_st, sizeof sr_st);
        if (stchk != 0) return ks_done(stchk == -1 ? AOS_EINVAL : AOS_EAOSK_STALE, 56, 0, 0, ~0ULL);
        /* Freeze writes under FrameLock and drain g_r3_inflight_writes == 0. */
        u64 rf = spin_lock_irqsave(&frame_lock);
        if (g_r3_write_frozen) {
            spin_unlock_irqrestore(&frame_lock, rf);
            return ks_done(AOS_EAOSK_STALE, 56, 0, 0, ~0ULL);
        }
        g_r3_write_frozen = 1;
        int drained = (g_r3_inflight_writes == 0);
        spin_unlock_irqrestore(&frame_lock, rf);
        for (u32 spin = 0; !drained && spin < 100000u; spin++) {
            __asm__ volatile("pause");
            rf = spin_lock_irqsave(&frame_lock);
            drained = (g_r3_inflight_writes == 0);
            spin_unlock_irqrestore(&frame_lock, rf);
        }
        if (!drained) {
            rf = spin_lock_irqsave(&frame_lock);
            g_r3_write_frozen = 0;
            spin_unlock_irqrestore(&frame_lock, rf);
            return ks_done(AOS_EBUSY, 56, 0, 0, ~0ULL);
        }
        u8 anchor[112];
        if (ktpm_fresh_read(anchor) != 0) {
            g_tpm_frozen = 1;
            return ks_done(AOS_ETPM_FAULT, 56, 0, rdx_out, BOOT_ERR_INDET);
        }
        if (!aosk_anchor_wellformed(anchor)) {
            g_tpm_frozen = 1;
            return ks_done(AOS_ETPM_TAMPER, 56, 0, rdx_out, BOOT_ERR_INDET);
        }
        if (ks_le64(anchor + 56) != AOSK_PEND_RESERVED || ks_le64(anchor + 64) != next_gen) {
            if (ks_le64(anchor + 56) != AOSK_PEND_STAGED && !g_tpm_frozen) {
                rf = spin_lock_irqsave(&frame_lock);
                g_r3_write_frozen = 0;
                spin_unlock_irqrestore(&frame_lock, rf);
            }
            return ks_done(AOS_EAOSK_STALE, 56, 0, 0, ~0ULL);
        }
        u32 stage_lo = g_aosk_old_floor;
        u32 stage_hi = g_aosk_limit_wctr;
        if (stage_hi <= stage_lo || (stage_hi - stage_lo) > 64u) {
            (void)aosk_internal_abort_pending();
            return ks_done(AOS_EINVAL, 56, 0, 0, ~0ULL);
        }
        g_aosk_seal_open = 0;
        g_aosk_next_wctr = 0;
        g_aosk_limit_wctr = 0;

        u8 manifest_root[32];
        ks_zero(manifest_root, sizeof manifest_root);
        u64 verified_disk_gen = 0ULL;
        int verified_root_match = 0;
        int verified_blocks_ok = 0;
        if (caller_slot >= ST_ND) {
            static u8 txp[5420];
            ks_cpy(txp + 0, g_tx_sealed_mask, 32);
            ks_cpy(txp + 32, g_tx_sealed_lba, 256);
            ks_cpy(txp + 288, g_tx_sealed_wctr, 1024);
            ks_cpy(txp + 1312, g_tx_sealed_tag, 4096);
            ks_wr_le64(txp + 5408, next_gen);
            ks_wr_le32(txp + 5416, mirror_lba);
            if (ks_leaf_apply_tx_to_manifest((const u8 *)&g_cur_man, sizeof g_cur_man, txp, sizeof txp,
                                             (u8 *)&g_staged_man, sizeof g_staged_man) != 0) {
                ks_zero(txp, sizeof txp);
                return ks_done(AOS_EAOSK_STALE, 56, 0, 0, ~0ULL);
            }
            ks_zero(txp, sizeof txp);
            int persist_ok = aosk_persist_manifest_sector(aosk_manifest_disk_sec(next_gen), next_gen,
                                                          &g_staged_man, stage_hi - 1u, manifest_root);
            verified_disk_gen = persist_ok ? next_gen : 0ULL;
            verified_root_match = persist_ok && !ks_is_zero(manifest_root, 32);
            verified_blocks_ok = persist_ok;
        } else {
            u32 slot_idx = (next_gen & 1ULL) ? 0u : 1u;
            static u8 sb_pt[4032], got_root[32], sb_sc[512], spack[3600];
            int sb_ok = g_r3_disk_slot_valid[slot_idx] && g_r3_disk_slot_flushed[slot_idx];
            if (sb_ok && cap_sha256(g_r3_disk_slot[slot_idx], 4096, got_root, 32, sb_sc, sizeof sb_sc) != 0)
                sb_ok = 0;
            verified_root_match = sb_ok && ks_ct_eq(got_root, pend_root, 32u);
            if (!verified_root_match) sb_ok = 0;
            u64 s_fgen = 0, s_bgen = 0; u32 s_bseq = 0, s_wctr = 0, s_plen = 0; u16 s_fl = 0;
            if (sb_ok && aosk_unseal_sector(g_aosk_r3_key, STORE_REGION3, g_r3_disk_slot[slot_idx],
                                            &s_fgen, &s_bgen, &s_bseq, &s_wctr, &s_plen, &s_fl, sb_pt) != 0)
                sb_ok = 0;
            u8 sbm[48], rp[56];
            ks_wr_le64(sbm + 0, s_fgen);
            ks_wr_le64(sbm + 8, s_bgen);
            ks_wr_le64(sbm + 16, next_gen);
            ks_wr_le32(sbm + 24, s_bseq);
            ks_wr_le32(sbm + 28, s_fl);
            ks_wr_le32(sbm + 32, s_wctr);
            ks_wr_le32(sbm + 36, stage_lo);
            ks_wr_le32(sbm + 40, stage_hi);
            ks_wr_le32(sbm + 44, mirror_lba);
            ks_cpy(rp + 24, live_bm_snap, 32);
            if (sb_ok && (ks_leaf_check_stage_sb(sbm, sizeof sbm, rp, sizeof rp) != 1 ||
                          !aosk_tx_seal_log_has(0u, s_wctr, g_r3_disk_slot[slot_idx] + 0x30, got_root) ||
                          ks_leaf_parse_manifest(sb_pt, (i64)s_plen, (i64)next_gen, 0,
                                                 (u8 *)&g_staged_man, sizeof g_staged_man) != 1))
                sb_ok = 0;
            if (sb_ok) {
                ks_cpy(spack, g_tx_seal_log, sizeof g_tx_seal_log);
                ks_wr_le64(spack + 3584, next_gen);
                ks_wr_le32(spack + 3592, g_tx_seal_count < 64u ? g_tx_seal_count : 64u);
                sb_ok = (ks_leaf_stage_check_retained((const u8 *)&g_staged_man, sizeof g_staged_man,
                                                      (const u8 *)&g_cur_man, sizeof g_cur_man, rp, sizeof rp) == 1 &&
                         ks_leaf_stage_check_writes((const u8 *)&g_staged_man, sizeof g_staged_man,
                                                    (const u8 *)g_r3_tx_writes, sizeof g_r3_tx_writes,
                                                    spack, sizeof spack) == 1);
                ks_zero(spack, sizeof spack);
            }
            verified_disk_gen = sb_ok ? s_fgen : 0ULL;
            verified_blocks_ok = sb_ok;
            if (sb_ok) ks_cpy(manifest_root, got_root, 32u);
            ks_zero(sb_pt, sizeof sb_pt); ks_zero(got_root, sizeof got_root); ks_zero(sb_sc, sizeof sb_sc);
        }
        /* Pass REAL verified booleans into extracted C8 leaf cap_aosk_fresh_admit(mode=1). */
        if (!aosk_c8_fresh_admit(verified_disk_gen, ks_le64(anchor + 64),
                                 verified_root_match, verified_blocks_ok)) {
            (void)aosk_internal_abort_pending();
            return ks_done(AOS_EAOSK_STALE, 56, 0, 0, ~0ULL);
        }
        rf = spin_lock_irqsave(&frame_lock);
        if (caller_slot >= ST_ND) {
            aosk_rebuild_bitmap(&g_staged_man, next_gen, 0, g_r3_staged_bitmap);
        } else {
            g_r3_slot_blocks_verified[(next_gen & 1ULL) ? 0u : 1u] = 1u;
            aosk_rebuild_bitmap(&g_staged_man, next_gen, 1, g_r3_staged_bitmap);
        }
        spin_unlock_irqrestore(&frame_lock, rf);

        u8 next[112];
        ks_cpy(next + 72, manifest_root, 32);
        aosk_anchor_next(anchor, next, 6u, 0, 0);
        int settled = 0;
        if (ktpm_fresh_write_settled(anchor, next, &settled) != 0) {
            g_tpm_frozen = 1;
            return ks_done(AOS_ETPM_FAULT, 56, 0, rdx_out, BOOT_ERR_INDET);
        }
        return ks_done(0, 56, 0, rdx_out, BOOT_OK);
    }

    if (op == KS_OP_AOSK_COMMIT) {
        if (buf_len < 16u || buf_va == 0) return ks_done(AOS_EINVAL, 0, 0, 0, ~0ULL);
        if (cap_ks_op_admit(admit_args, sizeof admit_args) != 1) return ks_done(AOS_EPERM, 0, 0, 0, ~0ULL);
        if (!ks_copy_in(caller_slot, caller_dom, caller_gen, g_ks_req_buf, buf_va, 16))
            return ks_done(AOS_EFAULT, 0, 0, 0, ~0ULL);
        u64 next_gen = ks_le64(g_ks_req_buf + 8);
        u8 anchor[112], next[112];
        u64 cst[7] = {3, g_aosk_tx_token, g_aosk_tx_gen, caller_dom, g_aosk_owner_dom, caller_gen, g_aosk_owner_gen};
        if (ks_leaf_check_tx_op(g_ks_req_buf, 16, (const u8 *)cst, sizeof cst, g_aosk_cur_anchor, 112) != 0)
            return ks_done(AOS_EAOSK_STALE, 16, 0, 0, ~0ULL);
        cst[0] = 0;
        if (ktpm_fresh_read(anchor) != 0 ||
            ks_leaf_check_tx_op(g_ks_req_buf, 16, (const u8 *)cst, sizeof cst, anchor, 112) != 0)
            return ks_done(AOS_EAOSK_STALE, 16, 0, 0, ~0ULL);
        aosk_anchor_next(anchor, next, 7u, next_gen, 0);
        int settled = 0;
        if (ktpm_fresh_write_settled(anchor, next, &settled) != 0) {
            g_tpm_frozen = 1;
            return ks_done(AOS_ETPM_FAULT, 16, 0, rdx_out, BOOT_ERR_INDET);
        }
        ks_cpy(g_aosk_cur_anchor, next, 112);
        g_cur_man = g_staged_man;
        aosk_zero_tx_meta();
        u64 rf = spin_lock_irqsave(&frame_lock);
        for (int bi = 0; bi < 4; bi++) g_r3_live_bitmap[bi] = g_r3_staged_bitmap[bi];
        aosk_clear_tx_state_locked();
        g_r3_write_frozen = 0;
        spin_unlock_irqrestore(&frame_lock, rf);
        g_aosk_tx_token = 0;
        g_aosk_owner_gen = 0;
        return ks_done(0, 16, 0, rdx_out, BOOT_OK);
    }

    if (op == KS_OP_AOSK_ABORT) {
        if (buf_len < 16u || buf_va == 0) return ks_done(AOS_EINVAL, 0, 0, 0, ~0ULL);
        if (cap_ks_op_admit(admit_args, sizeof admit_args) != 1) return ks_done(AOS_EPERM, 0, 0, 0, ~0ULL);
        if (!ks_copy_in(caller_slot, caller_dom, caller_gen, g_ks_req_buf, buf_va, 16))
            return ks_done(AOS_EFAULT, 0, 0, 0, ~0ULL);
        u64 ast[7] = {1, g_aosk_tx_token, g_aosk_tx_gen, caller_dom, g_aosk_owner_dom, caller_gen, g_aosk_owner_gen};
        if (ks_leaf_check_tx_op(g_ks_req_buf, 16, (const u8 *)ast, sizeof ast, g_aosk_cur_anchor, 112) != 0)
            return ks_done(AOS_EAOSK_STALE, 16, 0, 0, ~0ULL);
        i64 rc = aosk_internal_abort_pending();
        return ks_done(rc, 16, 0, rdx_out, (rc == 0) ? BOOT_OK : BOOT_ERR_INDET);
    }

    return ks_done(AOS_EINVAL, 0, 0, 0, ~0ULL);
}

#ifdef CAPSTONE_W1_TESTS
static void ks_print_dec(u64 v) { num(v); }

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

static u64 ks_t_mint(u64 root_cap, u32 dom, u32 mask, u32 flags, const u8 *store, const char *fail_tag) {
    u8 mb[32];
    u64 rdx = 0;
    ks_zero(mb, 32);
    ks_wr_le32(mb, dom);
    ks_wr_le32(mb + 4, mask);
    ks_wr_le32(mb + 8, flags);
    if (store) ks_cpy(mb + 16, store, 16);
    if (kkeystore_syscall(ST_ND, 2u, 1ULL, root_cap, KS_OP_CAP_MINT, 0, 0, (u64)mb, 32, &rdx) != 0)
        ks_test_halt(0, fail_tag);
    return ks_le64(mb);
}
static i64 ks_t_res(u64 cap, u64 gen, u32 cnt, u64 *tok_out, u64 *floor_out) {
    u8 b[24];
    u64 rdx = 0;
    ks_wr_le64(b, gen);
    ks_wr_le32(b + 8, cnt);
    ks_wr_le32(b + 12, 0u);
    i64 rc = kkeystore_syscall(ST_ND, 3u, 1ULL, cap, KS_OP_AOSK_RESERVE, 0, 0, (u64)b, 24, &rdx);
    if (rc == 0 && tok_out) *tok_out = ks_le64(b);
    if (rc == 0 && floor_out) *floor_out = ks_le64(b + 16);
    return rc;
}
static i64 ks_t_seal(u64 cap, u64 tok, u32 bseq, u16 fl, const void *pt, u32 plen, u8 buf[4096]) {
    u64 rdx = 0;
    ks_zero(buf, 4096);
    ks_wr_le64(buf, tok);
    ks_wr_le32(buf + 8, bseq);
    ks_wr_le16(buf + 12, fl);
    ks_wr_le32(buf + 16, plen);
    if (pt && plen) ks_cpy(buf + 24, pt, plen);
    return kkeystore_syscall(ST_ND, 3u, 1ULL, cap, KS_OP_AOSK_SEAL_BLOCK, 0, 0, (u64)buf, 4096, &rdx);
}
static i64 ks_t_stage(u64 cap, u64 tok, u64 gen, const u8 *tag16, u32 mlba) {
    u8 b[56];
    u64 rdx = 0;
    ks_zero(b, 56);
    ks_wr_le64(b, tok);
    ks_wr_le64(b + 8, gen);
    aosk_compute_manifest_root(gen, tag16, NULL, 0u, b + 16);
    ks_wr_le32(b + 48, mlba);
    return kkeystore_syscall(ST_ND, 3u, 1ULL, cap, KS_OP_AOSK_STAGE_ROOT, 0, 0, (u64)b, 56, &rdx);
}
static i64 ks_t_op16(u64 cap, u64 op, u64 tok, u64 gen) {
    u8 b[16];
    u64 rdx = 0;
    ks_wr_le64(b, tok);
    ks_wr_le64(b + 8, gen);
    return kkeystore_syscall(ST_ND, 3u, 1ULL, cap, op, 0, 0, (u64)b, 16, &rdx);
}
static void ks_t_wipe_ram(int clear_tx) {
    ks_zero(g_r3_live_bitmap, sizeof g_r3_live_bitmap);
    ks_zero(g_r3_staged_bitmap, sizeof g_r3_staged_bitmap);
    ks_zero(&g_cur_man, sizeof g_cur_man);
    ks_zero(&g_staged_man, sizeof g_staged_man);
    if (clear_tx) {
        g_aosk_tx_token = 0;
        g_r3_write_frozen = 0;
    }
    g_r3_bitmap_ready = 0;
}

void kkeystore_run_v21_test(u64 test_mode, u64 rel_svn) {
    kkeystore_init_root(rel_svn);
    u64 root_cap = ((u64)1u << 32) | 0u;
    u64 rdx = 0;
    u64 files_cap = ks_t_mint(root_cap, 3u, KS_OP_MASK_R3, 0u, STORE_REGION3, "mint_files_cap");

    if (test_mode == 100u) {
        /* RFC 8452 Appendix C.2 AES-256-GCM-SIV KAT #1 (empty AAD, 8-byte PT). */
        static const u8 k[32] = { 0x01 };
        static const u8 n[12] = { 0x03 };
        static const u8 pt[8] = { 0x01 };
        static const u8 exp_ct[8] = { 0xc2,0xef,0x32,0x8e,0x5c,0x71,0xc8,0x3b };
        static const u8 exp_tag[16] = { 0x84,0x31,0x22,0x13,0x0f,0x73,0x64,0xb7,0x61,0xe0,0xb9,0x74,0x27,0xe3,0xdf,0x28 };
        u8 ct[8], tag[16], dec[8];
        cap_aes256_gcm_siv_seal(k, n, NULL, 0, pt, 8, ct, tag);
        if (!ks_ct_eq(ct, exp_ct, 8) || !ks_ct_eq(tag, exp_tag, 16)) ks_test_halt(0, "rfc8452_kat_seal");
        if (cap_aes256_gcm_siv_open(k, n, NULL, 0, ct, 8, tag, dec) != 0 || !ks_ct_eq(dec, pt, 8))
            ks_test_halt(0, "rfc8452_kat_open");
        /* Differential 64-byte PT + 18-byte AAD KAT vs lib/crypto_safe.aln (exercises 4-block CTR + POLYVAL). */
        u8 k2[32], n2[12], aad2[18], pt2[64], ct2[64], dec2[64], tag2[16];
        for (u32 i = 0; i < 64u; i++) {
            if (i < 32u) k2[i] = (u8)(1u + i);
            if (i < 12u) n2[i] = (u8)(3u + i);
            if (i < 18u) aad2[i] = (u8)(1u + i);
            pt2[i] = (u8)(2u + i);
        }
        static const u8 exp_ct2[64] = {
            0x2c,0x1b,0xaf,0x73,0x8f,0x3d,0xc4,0xd5,0x63,0xf3,0x39,0x94,0xa0,0x0c,0xa0,0x18,
            0xb7,0x5a,0x6d,0x9b,0x73,0x46,0x3f,0xea,0x36,0x82,0x34,0x71,0x35,0xee,0x1e,0x4f,
            0x0f,0x6f,0x28,0x81,0xa9,0x62,0xf5,0x55,0xc8,0x65,0x83,0xe7,0x9f,0x39,0x2b,0x34,
            0x56,0xc4,0x03,0x1d,0xd4,0x35,0x85,0x92,0x04,0x80,0x8f,0x68,0xd4,0x64,0x72,0x09
        };
        static const u8 exp_tag2[16] = { 0x01,0xcb,0x98,0x50,0xa2,0xcc,0x0e,0x9b,0x3a,0xa4,0xdb,0x9b,0x02,0xdd,0xf4,0x93 };
        cap_aes256_gcm_siv_seal(k2, n2, aad2, 18, pt2, 64, ct2, tag2);
        if (!ks_ct_eq(ct2, exp_ct2, 64) || !ks_ct_eq(tag2, exp_tag2, 16)) ks_test_halt(0, "rfc8452_kat2_seal");
        if (cap_aes256_gcm_siv_open(k2, n2, aad2, 18, ct2, 64, tag2, dec2) != 0 || !ks_ct_eq(dec2, pt2, 64))
            ks_test_halt(0, "rfc8452_kat2_open");
        /* Clean RECONCILE -> GENESIS -> RESERVE -> SEAL -> STAGE_ROOT -> COMMIT -> UNSEAL -> ATTACH_READ */
        u8 rec[56], gen_out[48];
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_RECONCILE, 0, 0, (u64)rec, 56, &rdx) != 0 ||
            rdx != BOOT_OK || rec[52] != 0u) ks_test_halt(0, "w2_pre_reconcile");
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_GENESIS, 0, 0, (u64)gen_out, 48, &rdx) != 0 ||
            rdx != BOOT_OK || ks_le64(gen_out) != 1ULL) ks_test_halt(0, "w2_genesis");
        u64 tok = 0, tok3 = 0, tok4 = 0, tok_ab = 0, tok5 = 0;
        static u8 blk_buf[4096], old_b5[4096], new_b5[4096], b6[4096], ab_b9[4096], dup_b9[4096], b7[4096], b0g5[4096];
        if (ks_t_res(files_cap, 2ULL, 2u, &tok, NULL) != 0) ks_test_halt(0, "w2_reserve");
        if (ks_t_seal(files_cap, tok, 1u, 0u, "export.log:1", 12u, blk_buf) != 0) ks_test_halt(0, "w2_seal");
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_UNSEAL_BLOCK, 0, 0, (u64)blk_buf, 4096, &rdx) != AOS_EAOSK_STALE)
            ks_test_halt(0, "w2_unseal_future_reject");
        if (ks_t_stage(files_cap, tok, 2ULL, blk_buf + 0x30, 250u) != 0) ks_test_halt(0, "w2_stage");
        if (ks_t_op16(files_cap, KS_OP_AOSK_COMMIT, tok, 2ULL) != 0) ks_test_halt(0, "w2_commit");
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_UNSEAL_BLOCK, 0, 0, (u64)blk_buf, 4096, &rdx) != 0 ||
            !ks_ct_eq(blk_buf + 32, (const u8 *)"export.log:1", 12)) ks_test_halt(0, "w2_unseal");
        u64 nv_before = g_tpm_nv_write_count;
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_ATTACH_READ, 0, 0, (u64)rec, 56, &rdx) != 0 ||
            g_tpm_nv_write_count != nv_before || ks_le64(rec) != 2ULL) ks_test_halt(0, "w2_attach_read");

        /* Opus R3 regressions */
        if (ks_t_res(files_cap, 3ULL, 2u, &tok3, NULL) != 0) ks_test_halt(0, "w2_r3_res3");
        if (ks_t_seal(files_cap, tok3, 5u, 0u, "v3b5", 4u, old_b5) != 0) ks_test_halt(0, "w2_r3_seal3");
        if (ks_t_stage(files_cap, tok3, 3ULL, old_b5 + 0x30, 300u) != AOS_EINVAL) ks_test_halt(0, "w2_r3_bogus_mirror_lba");
        if (ks_t_stage(files_cap, tok3, 3ULL, old_b5 + 0x30, 1u) != AOS_EINVAL) ks_test_halt(0, "w2_r3_reserved_mirror_lba");
        if (ks_t_stage(files_cap, tok3, 3ULL, old_b5 + 0x30, g_tx_sealed_lba[5]) != AOS_EINVAL) ks_test_halt(0, "w2_r3_sealed_mirror_lba");
        if (ks_t_stage(files_cap, tok3, 3ULL, old_b5 + 0x30, 251u) != 0) ks_test_halt(0, "w2_r3_stage3");
        if (ks_t_op16(files_cap, KS_OP_AOSK_COMMIT, tok3, 3ULL) != 0) ks_test_halt(0, "w2_r3_commit3");

        if (ks_t_res(files_cap, 4ULL, 3u, &tok4, NULL) != 0) ks_test_halt(0, "w2_r3_res4");
        if (ks_t_seal(files_cap, tok4, 6u, 0u, "v4b6", 4u, b6) != 0) ks_test_halt(0, "w2_r3_seal4_b6");
        if (ks_t_seal(files_cap, tok4, 5u, 0u, "v4b5", 4u, new_b5) != 0) ks_test_halt(0, "w2_r3_seal4_b5");
        if (ks_t_stage(files_cap, tok4, 4ULL, new_b5 + 0x30, 252u) != 0) ks_test_halt(0, "w2_r3_stage4");
        if (ks_t_op16(files_cap, KS_OP_AOSK_COMMIT, tok4, 4ULL) != 0) ks_test_halt(0, "w2_r3_commit4");

        u32 lba_b1 = g_cur_man.seq_lba[1], lba_b5 = g_cur_man.seq_lba[5], lba_b6 = g_cur_man.seq_lba[6];
        if (lba_b1 < 3u || lba_b5 < 3u || lba_b6 < 3u || lba_b1 == lba_b5 || lba_b5 == lba_b6 || lba_b1 == lba_b6)
            ks_test_halt(0, "w2_r3_distinct_lbas");
        if (kkeystore_r3_write_admit(lba_b1) != 0 || kkeystore_r3_write_admit(lba_b5) != 0 || kkeystore_r3_write_admit(lba_b6) != 0)
            ks_test_halt(0, "w2_r3_retained_protected");
        int non_col = aosk_alloc_free_lba(lba_b1 - 3u);
        if (non_col < 3 || (u32)non_col == lba_b1 || (u32)non_col == lba_b5 || (u32)non_col == lba_b6)
            ks_test_halt(0, "w2_r3_wrap_collision");
        g_tx_alloc_bitmap[non_col >> 6] &= ~(1ULL << (non_col & 63u));
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_UNSEAL_BLOCK, 0, 0, (u64)old_b5, 4096, &rdx) != AOS_EAOSK_STALE)
            ks_test_halt(0, "w2_r3_unseal_stale_seq");
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_UNSEAL_BLOCK, 0, 0, (u64)new_b5, 4096, &rdx) != 0 ||
            !ks_ct_eq(new_b5 + 32, (const u8 *)"v4b5", 4)) ks_test_halt(0, "w2_r3_unseal_fresh_seq");
        ks_t_wipe_ram(0);
        /* R239: before RECONCILE (bitmap_ready==0), RESERVE and UNSEAL must fail AOS_EBUSY. */
        if (ks_t_res(files_cap, 5ULL, 2u, NULL, NULL) != AOS_EBUSY) ks_test_halt(0, "w2_r239_reserve_before_reconcile");
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_UNSEAL_BLOCK, 0, 0, (u64)old_b5, 4096, &rdx) != AOS_EBUSY)
            ks_test_halt(0, "w2_r239_unseal_before_reconcile");
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_RECONCILE, 0, 0, (u64)rec, 56, &rdx) != 0 ||
            ks_le64(rec) != 4ULL) ks_test_halt(0, "w2_r3_reboot_reconcile");
        if (g_cur_man.seq_lba[1] != lba_b1 || g_cur_man.seq_lba[5] != lba_b5 || g_cur_man.seq_lba[6] != lba_b6)
            ks_test_halt(0, "w2_r3_reboot_lba_match");
        if (kkeystore_r3_write_admit(lba_b1) != 0 || kkeystore_r3_write_admit(lba_b5) != 0 || kkeystore_r3_write_admit(lba_b6) != 0)
            ks_test_halt(0, "w2_r3_reboot_protected");
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_UNSEAL_BLOCK, 0, 0, (u64)old_b5, 4096, &rdx) != AOS_EAOSK_STALE)
            ks_test_halt(0, "w2_r3_reboot_unseal_stale");

        /* R239: duplicate bseq in one tx rejects EINVAL; aborted bseq=9 stays rejected after later commits. */
        if (ks_t_res(files_cap, 5ULL, 2u, &tok_ab, NULL) != 0) ks_test_halt(0, "w2_r239_res_ab");
        if (ks_t_seal(files_cap, tok_ab, 9u, 0u, "ab9!", 4u, ab_b9) != 0) ks_test_halt(0, "w2_r239_seal_ab9");
        if (ks_t_seal(files_cap, tok_ab, 9u, 0u, "dup9", 4u, dup_b9) != AOS_EINVAL) ks_test_halt(0, "w2_r239_dup_bseq_reject");
        if (ks_t_op16(files_cap, KS_OP_AOSK_ABORT, tok_ab, 5ULL) != 0) ks_test_halt(0, "w2_r239_abort_ab9");

        if (ks_t_res(files_cap, 5ULL, 2u, &tok5, NULL) != 0) ks_test_halt(0, "w2_r3_res5");
        if (ks_t_seal(files_cap, tok5, 7u, 0u, "v5b7", 4u, b7) != 0) ks_test_halt(0, "w2_r3_seal5");
        u32 lba_b7 = g_tx_sealed_lba[7];
        /* R426: seal bseq=0 at last window slot to pin AOSK_MANIFEST_BSEQ domain separation; R239: repeat STAGE stays frozen. */
        if (ks_t_seal(files_cap, tok5, 0u, 0u, "v5b0", 4u, b0g5) != 0) ks_test_halt(0, "w2_r426_seal5_b0");
        if (ks_t_stage(files_cap, tok5, 5ULL, b7 + 0x30, 253u) != 0) ks_test_halt(0, "w2_r3_stage5");
        if (ks_t_stage(files_cap, tok5, 5ULL, b7 + 0x30, 253u) != AOS_EAOSK_STALE ||
            !g_r3_write_frozen || kkeystore_r3_write_admit(200u) != 0) ks_test_halt(0, "w2_r239_repeat_stage_unfreeze");
        ks_t_wipe_ram(1);
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_RECONCILE, 0, 0, (u64)rec, 56, &rdx) != 0 ||
            rdx != BOOT_COMMITTED_REPAIR || ks_le64(rec) != 5ULL) ks_test_halt(0, "w2_r3_staged_crash_promote");
        if (g_cur_man.seq_lba[7] != lba_b7 || kkeystore_r3_write_admit(lba_b7) != 0 || kkeystore_r3_write_admit(lba_b5) != 0)
            ks_test_halt(0, "w2_r3_staged_promote_protected");
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_UNSEAL_BLOCK, 0, 0, (u64)ab_b9, 4096, &rdx) != AOS_EAOSK_STALE)
            ks_test_halt(0, "w2_r239_unseal_aborted_bseq");
        static u8 man_sec[4096];
        if (blk_kernel_rw4k_timeout(aosk_manifest_disk_sec(5ULL), man_sec, 0, 500) != 0) ks_test_halt(0, "w2_r239_man_read");
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_UNSEAL_BLOCK, 0, 0, (u64)man_sec, 4096, &rdx) != AOS_EAOSK_STALE)
            ks_test_halt(0, "w2_r239_unseal_manifest_sector");

        {
            static u8 c1[4096], c2[4096], c1b[4096];
            u64 tok6a = 0, tok6b = 0;
            if (ks_t_res(files_cap, 6ULL, 2u, &tok6a, NULL) != 0) ks_test_halt(0, "w2_r426_res6a");
            if (ks_t_seal(files_cap, tok6a, 9u, 0u, "OLD!", 4u, c1) != 0) ks_test_halt(0, "w2_r426_seal6a");
            if (ks_t_op16(files_cap, KS_OP_AOSK_ABORT, tok6a, 6ULL) != 0) ks_test_halt(0, "w2_r426_abort6a");
            if (ks_t_res(files_cap, 6ULL, 2u, &tok6b, NULL) != 0) ks_test_halt(0, "w2_r426_res6b");
            if (ks_t_seal(files_cap, tok6b, 9u, 0u, "NEW!", 4u, c2) != 0) ks_test_halt(0, "w2_r426_seal6b");
            if (ks_t_stage(files_cap, tok6b, 6ULL, c2 + 0x30, 250u) != 0) ks_test_halt(0, "w2_r426_stage6");
            if (ks_t_op16(files_cap, KS_OP_AOSK_COMMIT, tok6b, 6ULL) != 0) ks_test_halt(0, "w2_r426_commit6");
            ks_cpy(c1b, c1, 4096);
            if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_UNSEAL_BLOCK, 0, 0, (u64)c1, 4096, &rdx) != AOS_EAOSK_STALE)
                ks_test_halt(0, "w2_r426_unseal_aborted_same_gen");
            ks_zero(&g_cur_man, sizeof g_cur_man);
            g_r3_bitmap_ready = 0;
            if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_RECONCILE, 0, 0, (u64)rec, 56, &rdx) != 0 || ks_le64(rec) != 6ULL)
                ks_test_halt(0, "w2_r426_reconcile6");
            if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_UNSEAL_BLOCK, 0, 0, (u64)c1b, 4096, &rdx) != AOS_EAOSK_STALE)
                ks_test_halt(0, "w2_r426_unseal_aborted_after_reconcile");
            if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_UNSEAL_BLOCK, 0, 0, (u64)c2, 4096, &rdx) != 0 ||
                !ks_ct_eq(c2 + 32, (const u8 *)"NEW!", 4)) ks_test_halt(0, "w2_r426_unseal_committed_after_reconcile");
        }

        static u8 tam_sec[4096];
        if (blk_kernel_rw4k_timeout(aosk_manifest_disk_sec(6ULL), tam_sec, 0, 500) != 0) ks_test_halt(0, "w2_r3_tamper_read");
        tam_sec[100] ^= 0xffu;
        if (blk_kernel_rw4k_timeout(aosk_manifest_disk_sec(6ULL), tam_sec, 1, 500) != 0) ks_test_halt(0, "w2_r3_tamper_write");
        g_r3_bitmap_ready = 0;
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_RECONCILE, 0, 0, (u64)rec, 56, &rdx) != AOS_EAOSK_STALE ||
            g_r3_bitmap_ready != 0 || !g_r3_write_frozen) ks_test_halt(0, "w2_r3_tamper_fail_closed");
        ks_test_halt(1, "w2_aead_and_cow_lifecycle");
    }

    if (test_mode == 101u) {
        u8 gen_out[48], rec[56], rev_in[8];
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_GENESIS, 0, 0, (u64)gen_out, 48, &rdx) != 0) ks_test_halt(0, "neg10b_genesis");
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_RECONCILE, 0, 0, (u64)rec, 56, &rdx) != AOS_EBUSY) ks_test_halt(0, "neg10b_reconcile_live_busy");
        u64 tok = 0;
        if (ks_t_res(files_cap, 2ULL, 2u, &tok, NULL) != 0) ks_test_halt(0, "neg10b_reserve");
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_ATTACH_READ, 0, 0, (u64)rec, 56, &rdx) != AOS_EBUSY) ks_test_halt(0, "neg10b_attach_busy");
        if (ks_t_op16(files_cap, KS_OP_AOSK_ABORT, tok, 2ULL) != 0) ks_test_halt(0, "neg10b_abort");
        static u8 blk_buf[4096];
        if (ks_t_seal(files_cap, tok, 0u, 0u, NULL, 0u, blk_buf) != AOS_EAOSK_STALE) ks_test_halt(0, "neg10b_post_abort_seal");
        ks_wr_le64(rev_in, files_cap);
        if (kkeystore_syscall(ST_ND, 2u, 1ULL, root_cap, KS_OP_CAP_REVOKE, 0, 0, (u64)rev_in, 8, &rdx) != 0) ks_test_halt(0, "neg10b_revoke");
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_ATTACH_READ, 0, 0, (u64)rec, 56, &rdx) != AOS_EREVOKED) ks_test_halt(0, "neg10b_attach_revoked");
        u64 files_cap2 = ks_t_mint(root_cap, 3u, KS_OP_MASK_R3, 0u, STORE_REGION3, "neg10b_remint");
        ks_wr_le64(rev_in, files_cap);
        if (kkeystore_syscall(ST_ND, 2u, 1ULL, root_cap, KS_OP_CAP_REVOKE, 0, 0, (u64)rev_in, 8, &rdx) == 0) ks_test_halt(0, "neg10b_r239_aba_revoke_stale");
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap2, KS_OP_AOSK_ATTACH_READ, 0, 0, (u64)rec, 56, &rdx) != 0) ks_test_halt(0, "neg10b_r239_new_cap_alive");
        if (kkeystore_on_dom_cut2(3u, 1ULL) != 0 || kkeystore_reap_step() != 2 || g_r3_bitmap_ready != 0) ks_test_halt(0, "neg10b_cut2_clear");
        ks_test_halt(1, "neg10b_all");
    }

    if (test_mode == 102u) {
        /* NEG-11 & NEG-11b: pre-bitmap write disable, post-genesis re-genesis forbidden,
         * committed LBA write rejected, malformed anchors rejected, 1-byte AEAD flip rejected. */
        if (kkeystore_r3_write_admit(0u) != 0) ks_test_halt(0, "neg11_pre_bitmap_write");
        u8 bad_a[112];
        ks_zero(bad_a, 112);
        ks_wr_le64(bad_a + 48, 1ULL); /* pre-genesis floor=1 (% 3 != 0) */
        if (aosk_anchor_wellformed(bad_a) != 0) ks_test_halt(0, "neg11_bad_pre_floor");
        ks_zero(bad_a, 112); bad_a[0] = 1u; ks_wr_le64(bad_a + 8, 1ULL);
        bad_a[16] = 1u; ks_wr_le64(bad_a + 48, 2ULL); /* post-genesis floor < 3 */
        if (aosk_anchor_wellformed(bad_a) != 0) ks_test_halt(0, "neg11_bad_post_floor");
        u8 gen_out[48];
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_GENESIS, 0, 0, (u64)gen_out, 48, &rdx) != 0)
            ks_test_halt(0, "neg11_genesis");
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_GENESIS, 0, 0, (u64)gen_out, 48, &rdx) != AOS_EPERM)
            ks_test_halt(0, "neg11_regenesis_forbidden");
        if (kkeystore_r3_write_admit(0u) != 0) ks_test_halt(0, "neg11_committed_lba_write");
        if (kkeystore_r3_write_admit(10u) == 0) ks_test_halt(0, "neg11_free_lba_write");
        kkeystore_r3_write_done();
        /* 1-byte AEAD flip reject */
        static u8 sec[4096], pt[4032];
        ks_zero(pt, 4032); ks_cpy(pt, "secret", 6);
        aosk_seal_sector(g_aosk_r3_key, STORE_REGION3, 1ULL, 1ULL, 0u, 0u, 0u, 6u, pt, sec);
        sec[0x40] ^= 0x01u;
        if (aosk_unseal_sector(g_aosk_r3_key, STORE_REGION3, sec, NULL, NULL, NULL, NULL, NULL, NULL, pt) != AOS_EAOSK_STALE)
            ks_test_halt(0, "neg11b_aead_flip");
        ks_test_halt(1, "neg11_neg11b_all");
    }

    if (test_mode == 103u) {
        /* NEG-12: post-PCR-12 TPM2_Unseal rejected (AOS_EKEY_SEALED), C1 root cap spoofing,
         * C2 kernel pointer buf_va, non-init mint, unknown flags, ONESHOT on mount,
         * omitted bit 13, target_svn mismatch. */
        if (ktpm_try_unseal_post_stage1() != AOS_EKEY_SEALED)
            ks_test_halt(0, "neg12_post_pcr12_unseal");
        /* C1 negative test: unprivileged dom 6 passing root_cap = (1<<32)|0 must fail AOS_EPERM. */
        u8 c1_buf[8]; ks_zero(c1_buf, 8);
        if (kkeystore_syscall(ST_ND, 6u, 1ULL, root_cap, KS_OP_COUNTER_READ, 0, 0, (u64)c1_buf, 8, &rdx) != AOS_EPERM)
            ks_test_halt(0, "neg12_c1_root_cap_spoof");
        /* C2 negative test: Ring-3 caller passing kernel address as buf_va must fail AOS_EFAULT. */
        if (kkeystore_syscall(0u, 2u, 1ULL, root_cap, KS_OP_COUNTER_READ, 0, 0, (u64)g_aosk_r3_key, 8, &rdx) != AOS_EFAULT)
            ks_test_halt(0, "neg12_c2_kern_buf_out");
        if (kkeystore_syscall(0u, 2u, 1ULL, root_cap, KS_OP_COUNTER_ADVANCE, 0, 0, 0x100000ULL, 8, &rdx) != AOS_EFAULT)
            ks_test_halt(0, "neg12_c2_kern_buf_in");
        u8 bad_mint[32]; ks_zero(bad_mint, 32);
        ks_wr_le32(bad_mint + 0, 6u); ks_wr_le32(bad_mint + 4, KS_OP_MASK_R3);
        ks_cpy(bad_mint + 16, STORE_REGION3, 16);
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_CAP_MINT, 0, 0, (u64)bad_mint, 32, &rdx) != AOS_EPERM)
            ks_test_halt(0, "neg12_non_init_mint");
        /* ONESHOT on mount cap rejected */
        ks_wr_le32(bad_mint + 8, KS_CAP_FLAG_ONESHOT);
        if (kkeystore_syscall(ST_ND, 2u, 1ULL, root_cap, KS_OP_CAP_MINT, 0, 0, (u64)bad_mint, 32, &rdx) != AOS_EPERM)
            ks_test_halt(0, "neg12_oneshot_mount");
        /* Omitted bit 13 on mount cap rejected */
        ks_wr_le32(bad_mint + 8, 0u);
        ks_wr_le32(bad_mint + 4, KS_OP_MASK_R3 & ~(1u << 13));
        if (kkeystore_syscall(ST_ND, 2u, 1ULL, root_cap, KS_OP_CAP_MINT, 0, 0, (u64)bad_mint, 32, &rdx) != AOS_EPERM)
            ks_test_halt(0, "neg12_omit_attach_read");
        /* target_svn != g_aosu1_svn rejected */
        u8 adv[8]; ks_wr_le64(adv, rel_svn + 5ULL);
        if (kkeystore_syscall(ST_ND, 2u, 1ULL, root_cap, KS_OP_COUNTER_ADVANCE, 0, 0, (u64)adv, 8, &rdx) != AOS_EPERM)
            ks_test_halt(0, "neg12_svn_mismatch");
        /* Neon H4: degraded health (HEALTH_NOT_READY / HEALTH_INVALIDATED) MUST reject KS_OP_COUNTER_ADVANCE
         * BEFORE burning a oneshot cap or advancing TPM_H_CTR_SVN! */
        {
            u8 os_mint[32];
            ks_zero(os_mint, 32);
            ks_wr_le32(os_mint + 0, 2u);
            ks_wr_le32(os_mint + 4, (1u << KS_OP_COUNTER_READ) | (1u << KS_OP_COUNTER_ADVANCE));
            ks_wr_le32(os_mint + 8, KS_CAP_FLAG_ONESHOT);
            if (kkeystore_syscall(ST_ND, 2u, 1ULL, root_cap, KS_OP_CAP_MINT, 0, 0, (u64)os_mint, 32, &rdx) != 0)
                ks_test_halt(0, "neg12_h4_mint_oneshot");
            u64 os_cap = ks_le64(os_mint);
            u64 svn_before = g_tpm_effective_svn;
            u32 prev_h = cap_test_set_health_state(HEALTH_NOT_READY);
            ks_wr_le64(adv, rel_svn);
            if (kkeystore_syscall(ST_ND, 2u, 1ULL, os_cap, KS_OP_COUNTER_ADVANCE, 0, 0, (u64)adv, 8, &rdx) != AOS_EPERM ||
                g_tpm_effective_svn != svn_before)
                ks_test_halt(0, "neg12_h4_not_ready");
            /* Oneshot cap MUST still be live (not burned) when health gate rejected advance! */
            u8 rd8[8]; ks_zero(rd8, 8);
            if (kkeystore_syscall(ST_ND, 2u, 1ULL, os_cap, KS_OP_COUNTER_READ, 0, 0, (u64)rd8, 8, &rdx) != 0 ||
                ks_le64(rd8) != svn_before)
                ks_test_halt(0, "neg12_h4_oneshot_burned");
            (void)cap_test_set_health_state(HEALTH_INVALIDATED);
            ks_wr_le64(adv, rel_svn);
            if (kkeystore_syscall(ST_ND, 2u, 1ULL, os_cap, KS_OP_COUNTER_ADVANCE, 0, 0, (u64)adv, 8, &rdx) != AOS_EPERM ||
                g_tpm_effective_svn != svn_before)
                ks_test_halt(0, "neg12_h4_invalidated");
            (void)cap_test_set_health_state(prev_h);
        }
        ks_test_halt(1, "neg12_all");
    }

    if (test_mode == 104u) {
        /* NEG-13: C-PQ1 hybrid & classical signature conjunction leaves (C10a/C10b). */
        u64 good2[10] = { 1,1,1,1,1,  2,1,1,1,1 };
        u64 pq_fail[10] = { 1,1,1,1,1,  2,1,1,1,0 };
        u64 dup_id[10] = { 2,1,1,1,1,  2,1,1,1,1 };
        if (kkeystore_stage1_verify_sigs(1, 2, 2, good2, 1) != 1) ks_test_halt(0, "neg13_hyb_good");
        if (kkeystore_stage1_verify_sigs(1, 2, 2, pq_fail, 1) != 0) ks_test_halt(0, "neg13_hyb_pq_fail");
        if (kkeystore_stage1_verify_sigs(1, 2, 2, pq_fail, 0) != 1) ks_test_halt(0, "neg13_cls_ok");
        if (kkeystore_stage1_verify_sigs(1, 2, 2, dup_id, 1) != 0) ks_test_halt(0, "neg13_dup_id");
        if (kkeystore_stage1_verify_sigs(0, 2, 2, good2, 1) != 0) ks_test_halt(0, "neg13_bad_frame");
        ks_test_halt(1, "neg13_all");
    }

    if (test_mode == 105u) {
        /* CAP-B4: isolated in-kernel Ring-0 leaf timings (3 warmup + 15 timed iters).
         * Fails closed on any non-zero return value before printing CAP_B4_CYCLES or PASS. */
        u8 ctr_out[8];
        u64 t0 = 0, t1 = 0, sum_ctr = 0, sum_seal = 0, sum_fresh = 0;
        for (int i = 0; i < 18; i++) {
            t0 = ks_rdtsc_serialized();
            i64 rc = kkeystore_syscall(ST_ND, 2u, 1ULL, root_cap, KS_OP_COUNTER_READ, 0, 0, (u64)ctr_out, 8, &rdx);
            t1 = ks_rdtsc_serialized();
            if (rc != 0) ks_test_halt(0, "cap_b4_bench");
            if (i >= 3) sum_ctr += (t1 - t0);
        }
        static u8 pt4k[4032], sec4k[4096];
        ks_zero(pt4k, sizeof pt4k);
        for (int i = 0; i < 18; i++) {
            t0 = ks_rdtsc_serialized();
            i64 rc = aosk_seal_sector(g_aosk_r3_key, STORE_REGION3, 1ULL, 1ULL, (u32)i, (u32)i, 0u, 4032u, pt4k, sec4k);
            t1 = ks_rdtsc_serialized();
            if (rc != 0) ks_test_halt(0, "cap_b4_bench");
            if (i >= 3) sum_seal += (t1 - t0);
        }
        u8 anc[112];
        if (ktpm_fresh_read(anc) != 0) ks_test_halt(0, "cap_b4_bench");
        for (int i = 0; i < 18; i++) {
            t0 = ks_rdtsc_serialized();
            i64 rc = ktpm_fresh_write(anc);
            t1 = ks_rdtsc_serialized();
            if (rc != 0) ks_test_halt(0, "cap_b4_bench");
            if (i >= 3) sum_fresh += (t1 - t0);
        }
        print("CAP_B4_CYCLES ctr_read="); ks_print_dec(sum_ctr / 15ULL);
        print(" seal_4k="); ks_print_dec(sum_seal / 15ULL);
        print(" fresh_commit="); ks_print_dec(sum_fresh / 15ULL);
        print("\n");
        ks_test_halt(1, "cap_b4_bench");
    }

    if (test_mode == 106u) {
        /* Opus H2 + Sol H4 + Sol M1/M9 regressions:
         * (1) Unauthorized caller rejected BEFORE g_ks_op_mutex (AOS_EPERM even while mutex held);
         * (2) Full 64-bit epoch checked on CAP_REVOKE;
         * (3) Uncommitted same-gen block substitution rejected by UNSEAL_BLOCK;
         * (4) Stale/tampered bseq=0 superblock & pre-bitmap UNSEAL_BLOCK rejected;
         * (5) RECONCILE Case 3 fallback when PEND_STAGED is damaged while cur is valid! */
        u8 tmp8[8];
        ks_zero(tmp8, 8);
        /* (1) Hold mutex manually and verify unauthorized dom 6 still gets AOS_EPERM (not AOS_EAGAIN)! */
        __atomic_store_n(&g_ks_op_mutex, 1u, __ATOMIC_RELEASE);
        i64 unauth_rc = kkeystore_syscall(ST_ND, 6u, 1ULL, root_cap, KS_OP_COUNTER_READ, 0, 0, (u64)tmp8, 8, &rdx);
        __atomic_store_n(&g_ks_op_mutex, 0u, __ATOMIC_RELEASE);
        if (unauth_rc != AOS_EPERM) ks_test_halt(0, "h2h4_unauth_before_mutex");

        /* (2) CAP_REVOKE with bogus upper-32 epoch must fail AOS_EREVOKED and leave cap live! */
        u8 bad_rev[8];
        ks_wr_le64(bad_rev, files_cap ^ (1ULL << 40));
        if (kkeystore_syscall(ST_ND, 2u, 1ULL, root_cap, KS_OP_CAP_REVOKE, 0, 0, (u64)bad_rev, 8, &rdx) != AOS_EREVOKED)
            ks_test_halt(0, "h2h4_revoke_bad_epoch");

        /* Pre-bitmap UNSEAL_BLOCK must fail AOS_EBUSY (R239 / Opus H2 / Sol H3 / Neon H1). */
        static u8 blk_sub[4096], blk_real[4096], blk_g3[4096], sb_g2[4096];
        ks_zero(blk_sub, 4096);
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_UNSEAL_BLOCK, 0, 0, (u64)blk_sub, 4096, &rdx) != AOS_EBUSY)
            ks_test_halt(0, "h2h4_pre_bitmap_unseal");

        u8 gen_out[48];
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_GENESIS, 0, 0, (u64)gen_out, 48, &rdx) != 0)
            ks_test_halt(0, "h2h4_genesis");

        u64 tok2a = 0, tok2 = 0, tok3 = 0, tok4 = 0, g4_pend_floor = 0;
        if (ks_t_res(files_cap, 2ULL, 2u, &tok2a, NULL) != 0) ks_test_halt(0, "h2h4_res2a");
        if (ks_t_seal(files_cap, tok2a, 1u, 0u, "EVILSUB", 7u, blk_sub) != 0) ks_test_halt(0, "h2h4_seal_sub");
        if (ks_t_op16(files_cap, KS_OP_AOSK_ABORT, tok2a, 2ULL) != 0) ks_test_halt(0, "h2h4_abort2a");
        if (ks_t_res(files_cap, 2ULL, 2u, &tok2, NULL) != 0) ks_test_halt(0, "h2h4_res2");
        if (ks_t_seal(files_cap, tok2, 1u, 0u, "REALBLK", 7u, blk_real) != 0) ks_test_halt(0, "h2h4_seal_real");
        if (ks_t_stage(files_cap, tok2, 2ULL, blk_real + 0x30, 248u) != 0) ks_test_halt(0, "h2h4_stage2");
        if (ks_t_op16(files_cap, KS_OP_AOSK_COMMIT, tok2, 2ULL) != 0) ks_test_halt(0, "h2h4_commit2");
        if (blk_kernel_rw4k_timeout(aosk_manifest_disk_sec(2ULL), sb_g2, 0, 500) != 0) ks_test_halt(0, "h2h4_read_sb2");
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_UNSEAL_BLOCK, 0, 0, (u64)blk_sub, 4096, &rdx) != AOS_EAOSK_STALE)
            ks_test_halt(0, "h2h4_unseal_same_gen_sub_reject");
        static u8 blk_real_copy[4096];
        ks_cpy(blk_real_copy, blk_real, 4096);
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_UNSEAL_BLOCK, 0, 0, (u64)blk_real_copy, 4096, &rdx) != 0 ||
            !ks_ct_eq(blk_real_copy + 32, (const u8 *)"REALBLK", 7)) ks_test_halt(0, "h2h4_unseal_real_ok");

        if (ks_t_res(files_cap, 3ULL, 2u, &tok3, NULL) != 0) ks_test_halt(0, "h2h4_res3");
        if (ks_t_seal(files_cap, tok3, 2u, 0u, "GEN3", 4u, blk_g3) != 0) ks_test_halt(0, "h2h4_seal3");
        if (ks_t_stage(files_cap, tok3, 3ULL, blk_g3 + 0x30, 249u) != 0) ks_test_halt(0, "h2h4_stage3");
        if (ks_t_op16(files_cap, KS_OP_AOSK_COMMIT, tok3, 3ULL) != 0) ks_test_halt(0, "h2h4_commit3");
        u32 lba_b1_g3 = g_cur_man.seq_lba[1];
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_UNSEAL_BLOCK, 0, 0, (u64)sb_g2, 4096, &rdx) != AOS_EAOSK_STALE)
            ks_test_halt(0, "h2h4_stale_sb_unseal_reject");

        if (ks_t_res(files_cap, 4ULL, 3u, &tok4, &g4_pend_floor) != 0) ks_test_halt(0, "h2h4_res4");
        static u8 blk_g4[4096], bad_sb4[4096];
        if (ks_t_seal(files_cap, tok4, 3u, 0u, "GEN4", 4u, blk_g4) != 0) ks_test_halt(0, "h2h4_seal4");
        if (ks_t_stage(files_cap, tok4, 4ULL, blk_g4 + 0x30, 250u) != 0) ks_test_halt(0, "h2h4_stage4");
        if (blk_kernel_rw4k_timeout(aosk_manifest_disk_sec(4ULL), bad_sb4, 0, 500) != 0) ks_test_halt(0, "h2h4_read_sb4");
        bad_sb4[128] ^= 0x5Au;
        if (blk_kernel_rw4k_timeout(aosk_manifest_disk_sec(4ULL), bad_sb4, 1, 500) != 0) ks_test_halt(0, "h2h4_corrupt_sb4");
        ks_t_wipe_ram(1);
        u8 rec[56];
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_RECONCILE, 0, 0, (u64)rec, 56, &rdx) != 0 ||
            rdx != BOOT_COMMITTED_REPAIR || ks_le64(rec) != 3ULL || ks_le64(rec + 8) < g4_pend_floor ||
            g_r3_bitmap_ready != 1) ks_test_halt(0, "h2h4_case3_fallback_reconcile");
        ks_cpy(blk_real_copy, blk_real, 4096);
        if (kkeystore_r3_write_admit(lba_b1_g3) != 0 ||
            kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_UNSEAL_BLOCK, 0, 0, (u64)blk_real_copy, 4096, &rdx) != 0 ||
            !ks_ct_eq(blk_real_copy + 32, (const u8 *)"REALBLK", 7)) ks_test_halt(0, "h2h4_case3_retained_ok");
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_UNSEAL_BLOCK, 0, 0, (u64)blk_g4, 4096, &rdx) != AOS_EAOSK_STALE)
            ks_test_halt(0, "h2h4_case3_g4_rejected");

        u32 live_before = 0u, live_after = 0u;
        for (u32 i = 0; i < 32u; i++) if (g_ks_caps[i].live) live_before++;
        kkeystore_on_dom_cut1(7u, 1ULL);
        u8 dead_mint[32];
        ks_zero(dead_mint, 32);
        ks_wr_le32(dead_mint, 7u);
        ks_wr_le32(dead_mint + 4, KS_OP_MASK_R3);
        ks_cpy(dead_mint + 16, STORE_REGION3, 16);
        if (kkeystore_syscall(ST_ND, 2u, 1ULL, root_cap, KS_OP_CAP_MINT, 0, 0, (u64)dead_mint, 32, &rdx) != AOS_ESTALE)
            ks_test_halt(0, "h2h4_l6_mint_dead_dom");
        for (u32 i = 0; i < 32u; i++) if (g_ks_caps[i].live) live_after++;
        if (live_after != live_before) ks_test_halt(0, "h2h4_l6_mint_leaked_slot");

        ks_test_halt(1, "h2_h4_regressions");
    }
}

void kkeystore_run_v21_genesis_crash_setup(u64 rel_svn) {
    kkeystore_init_root(rel_svn);
    u64 root_cap = ((u64)1u << 32) | 0u, rdx = 0;
    u64 files_cap = ks_t_mint(root_cap, 3u, KS_OP_MASK_R3, 0u, STORE_REGION3, "genesis_crash_mint");
    u8 rec[56], gen_out[48];
    if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_RECONCILE, 0, 0, (u64)rec, 56, &rdx) != 0 || rec[52] != 0u)
        ks_test_halt(0, "genesis_crash_reconcile");
    if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_GENESIS, 0, 0, (u64)gen_out, 48, &rdx) != 0 || ks_le64(gen_out) != 1ULL)
        ks_test_halt(0, "genesis_crash_genesis");
    ks_test_halt(1, "genesis_crash_setup");
}

void kkeystore_run_v21_gen1_sb_crash_setup(u64 rel_svn) {
    kkeystore_init_root(rel_svn);
    u64 root_cap = ((u64)1u << 32) | 0u, rdx = 0, tok2 = 0;
    u64 files_cap = ks_t_mint(root_cap, 3u, KS_OP_MASK_R3, 0u, STORE_REGION3, "gen1_sb_mint");
    u8 rec[56], gen_out[48];
    if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_RECONCILE, 0, 0, (u64)rec, 56, &rdx) != 0 || rec[52] != 0u)
        ks_test_halt(0, "gen1_sb_reconcile");
    if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_GENESIS, 0, 0, (u64)gen_out, 48, &rdx) != 0 || ks_le64(gen_out) != 1ULL)
        ks_test_halt(0, "gen1_sb_genesis");
    if (ks_t_res(files_cap, 2ULL, 2u, &tok2, NULL) != 0) ks_test_halt(0, "gen1_sb_reserve");
    static u8 sec_buf[4096], sb_pt[1192];
    if (ks_t_seal(files_cap, tok2, 1u, 0u, "AOSKOBJ1PRECRASH", 16u, sec_buf) != 0) ks_test_halt(0, "gen1_sb_seal_data");
    if (blk_kernel_rw4k_timeout(CAP_R3_MANIFEST_SLOT_A + 3ULL * 8ULL, sec_buf, 1, 500) != 0) ks_test_halt(0, "gen1_sb_write_data");
    ks_zero(sb_pt, sizeof sb_pt);
    ks_cpy(sb_pt, "AOSKSB01", 8);
    ks_wr_le64(sb_pt + 8, 2ULL);
    if (ks_t_seal(files_cap, tok2, 0u, 1u, sb_pt, 1192u, sec_buf) != 0) ks_test_halt(0, "gen1_sb_seal_sb");
    if (blk_kernel_rw4k_timeout(CAP_R3_MANIFEST_SLOT_B, sec_buf, 1, 500) != 0) ks_test_halt(0, "gen1_sb_write_sb");
    ks_zero(sec_buf, 4096);
    ks_cpy(sec_buf, "AOSKBLK1", 8);
    ks_cpy(sec_buf + 512, "AOSB", 4);
    ks_cpy(sec_buf + 1024, "AOSL", 4);
    if (blk_kernel_rw4k_timeout(CAP_R3_MANIFEST_SLOT_A, sec_buf, 1, 500) != 0) ks_test_halt(0, "gen1_sb_write_l9");
    ks_test_halt(1, "gen1_sb_crash_setup");
}

int kkeystore_test_r3_tx_write_valid(u32 rel_lba) {
    if (rel_lba >= 256u) return 0;
    u64 rf = spin_lock_irqsave(&frame_lock);
    int v = (g_r3_tx_writes[rel_lba].written != 0u);
    spin_unlock_irqrestore(&frame_lock, rf);
    return v;
}

int kkeystore_test_r3_disk_slot_valid(u32 slot_idx) {
    if (slot_idx >= 2u) return 0;
    u64 rf = spin_lock_irqsave(&frame_lock);
    int v = (g_r3_disk_slot_valid[slot_idx] != 0u);
    spin_unlock_irqrestore(&frame_lock, rf);
    return v;
}

u64 kkeystore_test_cur_gen(void) {
    return ks_le64(g_aosk_cur_anchor + 8);
}

void kkeystore_test_reset_bitmap_ready(void) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    g_r3_bitmap_ready = 0;
    spin_unlock_irqrestore(&frame_lock, rf);
}

u64 kkeystore_test_mint_files_cap(u64 fgen) {
    u64 prf = spin_lock_irqsave(&permit_lock);
    u32 sl = (u32)ks_leaf_cap_tree((u8 *)g_ks_caps, sizeof g_ks_caps, 3, 0, 0, 0);
    u64 cap = 0ULL;
    if (sl < 32u) {
        u8 mp[48];
        ks_zero(mp, sizeof mp);
        ks_wr_le32(mp + 0, sl);
        ks_wr_le32(mp + 4, 3u);
        ks_wr_le32(mp + 8, (u32)fgen);
        ks_wr_le32(mp + 12, 0xFFFFFFFFu);
        ks_wr_le32(mp + 20, KS_OP_MASK_R3);
        ks_cpy(mp + 32, STORE_REGION3, 16u);
        u32 ep = (u32)ks_leaf_cap_slot_op((u8 *)g_ks_caps, sizeof g_ks_caps, 1, mp, sizeof mp);
        cap = ((u64)ep << 32) | (u64)sl;
    }
    spin_unlock_irqrestore(&permit_lock, prf);
    return cap;
}

u64 kkeystore_test_reap_pending(void) {
    return __atomic_load_n(&g_aosk_reap_pending_gen, __ATOMIC_ACQUIRE);
}

u64 kkeystore_test_tx_token(void) {
    return g_aosk_tx_token;
}

int kkeystore_test_bitmap_ready(void) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    int r = g_r3_bitmap_ready;
    spin_unlock_irqrestore(&frame_lock, rf);
    return r;
}
#endif
