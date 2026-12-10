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

/* --- Little-endian & constant-time helpers --- */
static void ks_zero(void *p, u64 n) {
    volatile u8 *b = (volatile u8 *)p;
    for (u64 i = 0; i < n; i++) b[i] = 0;
}
static void ks_cpy(void *dst, const void *src, u64 n) {
    u8 *d = (u8 *)dst; const u8 *s = (const u8 *)src;
    for (u64 i = 0; i < n; i++) d[i] = s[i];
}
static int ks_ct_eq(const u8 *a, const u8 *b, u64 n) {
    u8 diff = 0;
    for (u64 i = 0; i < n; i++) diff |= (u8)(a[i] ^ b[i]);
    return diff == 0;
}
static int ks_is_zero(const u8 *a, u64 n) {
    u8 acc = 0;
    for (u64 i = 0; i < n; i++) acc |= a[i];
    return acc == 0;
}
static u16 ks_le16(const u8 *p) { return (u16)((u16)p[0] | ((u16)p[1] << 8)); }
static u32 ks_le32(const u8 *p) {
    return (u32)p[0] | ((u32)p[1] << 8) | ((u32)p[2] << 16) | ((u32)p[3] << 24);
}
static u64 ks_le64(const u8 *p) { return (u64)ks_le32(p) | ((u64)ks_le32(p + 4) << 32); }
static void ks_wr_le16(u8 *p, u16 v) { p[0] = (u8)v; p[1] = (u8)(v >> 8); }
static void ks_wr_le32(u8 *p, u32 v) {
    p[0] = (u8)v; p[1] = (u8)(v >> 8); p[2] = (u8)(v >> 16); p[3] = (u8)(v >> 24);
}
static void ks_wr_le64(u8 *p, u64 v) { ks_wr_le32(p, (u32)v); ks_wr_le32(p + 4, (u32)(v >> 32)); }

/* --- Constant-Time Algebraic AES-256 (zero lookup tables, zero SSE/AVX) --- */
static u8 gf256_mul(u8 a, u8 b) {
    u8 p = 0;
    for (int i = 0; i < 8; i++) {
        u8 mask = (u8)(-(b & 1u));
        p ^= (u8)(a & mask);
        u8 hi = (u8)(-(a >> 7));
        a = (u8)((a << 1) ^ (0x1Bu & hi));
        b >>= 1;
    }
    return p;
}

static u8 gf256_inv(u8 a) {
    u8 a2 = gf256_mul(a, a);
    u8 a3 = gf256_mul(a2, a);
    u8 a6 = gf256_mul(a3, a3);
    u8 a12 = gf256_mul(a6, a6);
    u8 a15 = gf256_mul(a12, a3);
    u8 a30 = gf256_mul(a15, a15);
    u8 a60 = gf256_mul(a30, a30);
    u8 a120 = gf256_mul(a60, a60);
    u8 a240 = gf256_mul(a120, a120);
    u8 a252 = gf256_mul(a240, a12);
    u8 a254 = gf256_mul(a252, a2);
    return a254;
}

static u8 aes_sbox_ct(u8 x) {
    u8 s = gf256_inv(x);
    u8 r = (u8)(s ^ ((s << 1) | (s >> 7)) ^ ((s << 2) | (s >> 6)) ^
                ((s << 3) | (s >> 5)) ^ ((s << 4) | (s >> 4)) ^ 0x63u);
    return r;
}

static void aes256_expand_key(const u8 key[32], u8 rk[240]) {
    ks_cpy(rk, key, 32);
    u8 rcon = 1u;
    for (u32 i = 32; i < 240; i += 4) {
        u8 t[4];
        ks_cpy(t, rk + i - 4, 4);
        if ((i & 31u) == 0u) {
            u8 tmp = t[0];
            t[0] = (u8)(aes_sbox_ct(t[1]) ^ rcon);
            t[1] = aes_sbox_ct(t[2]);
            t[2] = aes_sbox_ct(t[3]);
            t[3] = aes_sbox_ct(tmp);
            rcon = gf256_mul(rcon, 2u);
        } else if ((i & 31u) == 16u) {
            for (int j = 0; j < 4; j++) t[j] = aes_sbox_ct(t[j]);
        }
        for (int j = 0; j < 4; j++) rk[i + j] = (u8)(rk[i - 32 + j] ^ t[j]);
    }
}

static void aes256_encrypt_block(const u8 rk[240], const u8 in[16], u8 out[16]) {
    u8 s[16];
    for (int i = 0; i < 16; i++) s[i] = (u8)(in[i] ^ rk[i]);
    for (int r = 1; r <= 14; r++) {
        for (int i = 0; i < 16; i++) s[i] = aes_sbox_ct(s[i]);
        /* ShiftRows */
        u8 t;
        t = s[1]; s[1] = s[5]; s[5] = s[9]; s[9] = s[13]; s[13] = t;
        t = s[2]; s[2] = s[10]; s[10] = t; t = s[6]; s[6] = s[14]; s[14] = t;
        t = s[15]; s[15] = s[11]; s[11] = s[7]; s[7] = s[3]; s[3] = t;
        /* MixColumns (rounds 1..13) */
        if (r < 14) {
            for (int c = 0; c < 4; c++) {
                u8 *col = s + c * 4;
                u8 a0 = col[0], a1 = col[1], a2 = col[2], a3 = col[3];
                u8 xr = (u8)(a0 ^ a1 ^ a2 ^ a3);
                col[0] = (u8)(a0 ^ xr ^ gf256_mul((u8)(a0 ^ a1), 2u));
                col[1] = (u8)(a1 ^ xr ^ gf256_mul((u8)(a1 ^ a2), 2u));
                col[2] = (u8)(a2 ^ xr ^ gf256_mul((u8)(a2 ^ a3), 2u));
                col[3] = (u8)(a3 ^ xr ^ gf256_mul((u8)(a3 ^ a0), 2u));
            }
        }
        const u8 *rkp = rk + r * 16;
        for (int i = 0; i < 16; i++) s[i] ^= rkp[i];
    }
    ks_cpy(out, s, 16);
}

/* --- Constant-Time POLYVAL (RFC 8452 Section 3) --- */
static void polyval_mul_block(u8 s[16], const u8 h[16]) {
    /* Direct constant-time X * Y * x^-128 mod (x^128 + x^127 + x^126 + x^121 + 1). */
    u64 xl = ks_le64(s), xh = ks_le64(s + 8);
    u64 yl = ks_le64(h), yh = ks_le64(h + 8);
    u64 zl = 0, zh = 0;
    for (int i = 0; i < 128; i++) {
        u64 bit = (i < 64) ? ((xl >> i) & 1ULL) : ((xh >> (i - 64)) & 1ULL);
        u64 mask = (u64)(-(i64)bit);
        zl ^= yl & mask;
        zh ^= yh & mask;
        u64 lsb = zl & 1ULL;
        zl = (zl >> 1) | (zh << 63);
        zh = (zh >> 1) ^ ((u64)(-(i64)lsb) & 0xE100000000000000ULL);
    }
    ks_wr_le64(s, zl);
    ks_wr_le64(s + 8, zh);
}

static void polyval_update(u8 s[16], const u8 h[16], const u8 *data, u64 len) {
    u8 blk[16];
    for (u64 off = 0; off < len; off += 16) {
        u64 rem = len - off;
        u64 take = rem < 16 ? rem : 16;
        ks_zero(blk, 16);
        ks_cpy(blk, data + off, take);
        for (int i = 0; i < 16; i++) s[i] ^= blk[i];
        polyval_mul_block(s, h);
    }
}

static void aes256_gcm_siv_derive_keys(const u8 key[32], const u8 nonce[12],
                                       u8 auth_key[16], u8 enc_key[32]) {
    u8 rk[240], in[16], out[16];
    aes256_expand_key(key, rk);
    ks_cpy(in + 4, nonce, 12);
    for (u32 i = 0; i < 6; i++) {
        ks_wr_le32(in, i);
        aes256_encrypt_block(rk, in, out);
        if (i < 2) ks_cpy(auth_key + i * 8, out, 8);
        else ks_cpy(enc_key + (i - 2) * 8, out, 8);
    }
    ks_zero(rk, sizeof rk);
}

static void aes256_gcm_siv_ctr(const u8 enc_rk[240], const u8 tag[16],
                               const u8 *in, u8 *out, u64 len) {
    u8 ctr[16], ks[16];
    ks_cpy(ctr, tag, 16);
    ctr[15] |= 0x80u;
    u32 c = ks_le32(ctr);
    for (u64 off = 0; off < len; off += 16) {
        ks_wr_le32(ctr, c);
        aes256_encrypt_block(enc_rk, ctr, ks);
        u64 rem = len - off;
        u64 take = rem < 16 ? rem : 16;
        for (u64 i = 0; i < take; i++) out[off + i] = (u8)(in[off + i] ^ ks[i]);
        c++;
    }
}

int cap_aes256_gcm_siv_seal(const u8 key[32], const u8 nonce[12],
                            const u8 *aad, u64 aad_len,
                            const u8 *pt, u64 pt_len,
                            u8 *ct_out, u8 tag_out[16]) {
    u8 auth_key[16], enc_key[32], enc_rk[240], s[16], len_blk[16];
    aes256_gcm_siv_derive_keys(key, nonce, auth_key, enc_key);
    aes256_expand_key(enc_key, enc_rk);
    ks_zero(s, 16);
    polyval_update(s, auth_key, aad, aad_len);
    polyval_update(s, auth_key, pt, pt_len);
    ks_wr_le64(len_blk, aad_len * 8ULL);
    ks_wr_le64(len_blk + 8, pt_len * 8ULL);
    for (int i = 0; i < 16; i++) s[i] ^= len_blk[i];
    polyval_mul_block(s, auth_key);
    for (int i = 0; i < 12; i++) s[i] ^= nonce[i];
    s[15] &= 0x7Fu;
    aes256_encrypt_block(enc_rk, s, tag_out);
    aes256_gcm_siv_ctr(enc_rk, tag_out, pt, ct_out, pt_len);
    ks_zero(auth_key, sizeof auth_key);
    ks_zero(enc_key, sizeof enc_key);
    ks_zero(enc_rk, sizeof enc_rk);
    return 0;
}

int cap_aes256_gcm_siv_open(const u8 key[32], const u8 nonce[12],
                            const u8 *aad, u64 aad_len,
                            const u8 *ct, u64 ct_len,
                            const u8 tag[16], u8 *pt_out) {
    u8 auth_key[16], enc_key[32], enc_rk[240], s[16], len_blk[16], exp_tag[16];
    aes256_gcm_siv_derive_keys(key, nonce, auth_key, enc_key);
    aes256_expand_key(enc_key, enc_rk);
    aes256_gcm_siv_ctr(enc_rk, tag, ct, pt_out, ct_len);
    ks_zero(s, 16);
    polyval_update(s, auth_key, aad, aad_len);
    polyval_update(s, auth_key, pt_out, ct_len);
    ks_wr_le64(len_blk, aad_len * 8ULL);
    ks_wr_le64(len_blk + 8, ct_len * 8ULL);
    for (int i = 0; i < 16; i++) s[i] ^= len_blk[i];
    polyval_mul_block(s, auth_key);
    for (int i = 0; i < 12; i++) s[i] ^= nonce[i];
    s[15] &= 0x7Fu;
    aes256_encrypt_block(enc_rk, s, exp_tag);
    int ok = ks_ct_eq(exp_tag, tag, 16);
    if (!ok) ks_zero(pt_out, ct_len);
    ks_zero(auth_key, sizeof auth_key);
    ks_zero(enc_key, sizeof enc_key);
    ks_zero(enc_rk, sizeof enc_rk);
    return ok ? 0 : -1;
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
#define AOSK_MANIFEST_BSEQ 0xFFFFFFu   /* Disjoint from all data block_seq [0..255] */
static inline u64 aosk_manifest_disk_sec(u64 gen) {
    return (gen & 1ULL) ? CAP_R3_MANIFEST_SLOT_A : CAP_R3_MANIFEST_SLOT_B;
}
static u64 g_cur_seq_gen[256];
static u8  g_cur_seq_lba[256];
static u32 g_cur_seq_wctr[256];
static u64 g_staged_seq_gen[256];
static u8  g_staged_seq_lba[256];
static u32 g_staged_seq_wctr[256];
static u64 g_tx_sealed_mask[4];
static u64 g_tx_alloc_bitmap[4];
static u8  g_tx_sealed_lba[256];
static u32 g_tx_sealed_wctr[256];
static u32 g_cur_mirror_lba = 0;
static u32 g_staged_mirror_lba = 0;

/* Allocates a guaranteed-free physical Region-3 LBA in [3..255] that collides with neither
 * g_r3_live_bitmap nor g_tx_alloc_bitmap (preventing wctr % 253 wraparound collisions!). */
static int aosk_alloc_free_lba(u32 hint_wctr) {
    u32 start = 3u + (hint_wctr % 253u);
    for (u32 step = 0; step < 253u; step++) {
        u32 cand = 3u + ((start - 3u + step) % 253u);
        u64 bit = 1ULL << (cand & 63u);
        if (((g_r3_live_bitmap[cand >> 6] | g_tx_alloc_bitmap[cand >> 6]) & bit) == 0ULL) {
            g_tx_alloc_bitmap[cand >> 6] |= bit;
            return (int)cand;
        }
    }
    return -1;
}

static u64 g_aosk_tx_seq = 0;
static u64 g_aosk_tx_token = 0;
static u64 g_aosk_tx_gen = 0;
static u32 g_aosk_owner_dom = 0;
static u32 g_aosk_owner_gen = 0;
static int g_aosk_seal_open = 0;
static u32 g_aosk_next_wctr = 0;
static u32 g_aosk_limit_wctr = 0;
static u32 g_aosk_old_floor = 0;
static u32 g_aosk_reap_pending_gen = 0;
static u8  g_dom_ks_dead[16];

static int ks_mutex_trylock(void) {
    return __atomic_exchange_n(&g_ks_op_mutex, 1u, __ATOMIC_ACQUIRE) == 0u;
}
static void ks_mutex_unlock(void) {
    __atomic_store_n(&g_ks_op_mutex, 0u, __ATOMIC_RELEASE);
}

/* --- Canonical 112-byte TPM_H_FRESH Anchor Validator (Section 2.4) --- */
int aosk_anchor_wellformed(const u8 a[112]) {
    u8 gen_done = a[0];
    if (gen_done != 0u && gen_done != 1u) return 0;
    for (int i = 1; i < 8; i++) if (a[i] != 0u) return 0;
    u64 cur_gen = ks_le64(a + 8);
    const u8 *cur_root = a + 16;
    u64 cur_floor = ks_le64(a + 48);
    u64 pend_state = ks_le64(a + 56);
    u64 pend_gen = ks_le64(a + 64);
    const u8 *pend_root = a + 72;
    u64 pend_floor = ks_le64(a + 104);
    const u64 MAX_WCTR = (1ULL << 24);
    const u64 MAX_GEN = (1ULL << 48);
    if (cur_floor >= MAX_WCTR || pend_floor >= MAX_WCTR) return 0;
    if (pend_state > AOSK_PEND_GENESIS_RESERVED) return 0;
    if (pend_state == AOSK_PEND_NONE) {
        if (pend_gen != 0 || !ks_is_zero(pend_root, 32) || pend_floor != 0) return 0;
    }
    if (gen_done == 0u) {
        if (cur_gen != 0 || !ks_is_zero(cur_root, 32)) return 0;
        if ((cur_floor % 3ULL) != 0ULL) return 0;
        if (pend_state != AOSK_PEND_NONE && pend_state != AOSK_PEND_GENESIS_RESERVED) return 0;
        if (pend_state == AOSK_PEND_GENESIS_RESERVED) {
            if (pend_gen != 1ULL || !ks_is_zero(pend_root, 32)) return 0;
            if (pend_floor != cur_floor + 3ULL) return 0;
        }
    } else {
        if (cur_gen < 1ULL || cur_gen >= MAX_GEN) return 0;
        if (cur_floor < 3ULL || cur_floor < 3ULL + (cur_gen - 1ULL)) return 0;
        if (ks_is_zero(cur_root, 32)) return 0;
        if (pend_state == AOSK_PEND_GENESIS_RESERVED) return 0;
        if (pend_state == AOSK_PEND_RESERVED || pend_state == AOSK_PEND_STAGED) {
            if (cur_gen >= MAX_GEN - 1ULL) return 0;
            if (pend_gen != cur_gen + 1ULL) return 0;
            if (pend_floor <= cur_floor || (pend_floor - cur_floor) > 64ULL) return 0;
            if (pend_state == AOSK_PEND_RESERVED && !ks_is_zero(pend_root, 32)) return 0;
            if (pend_state == AOSK_PEND_STAGED && ks_is_zero(pend_root, 32)) return 0;
        }
    }
    return 1;
}

static void encode_reconcile_out(const u8 anchor[112], u8 out56[56]) {
    ks_zero(out56, 56);
    ks_cpy(out56 + 0, anchor + 8, 8);   /* cur_gen */
    ks_cpy(out56 + 8, anchor + 48, 8);  /* cur_write_ctr_floor */
    ks_cpy(out56 + 16, anchor + 16, 32);/* cur_root */
    ks_wr_le32(out56 + 48, (u32)ks_le64(anchor + 56)); /* pend_state */
    out56[52] = anchor[0];              /* genesis_done */
}

/* --- AOSKBLK1 Seal/Unseal Helpers --- */
static void aosk_build_nonce(u64 fresh_gen, u32 block_seq, u32 write_ctr, u8 nonce[12]) {
    for (int i = 0; i < 6; i++) nonce[i] = (u8)((fresh_gen >> (i * 8)) & 0xFFu);
    nonce[6] = (u8)(block_seq & 0xFFu);
    nonce[7] = (u8)((block_seq >> 8) & 0xFFu);
    nonce[8] = (u8)((block_seq >> 16) & 0xFFu);
    nonce[9] = (u8)(write_ctr & 0xFFu);
    nonce[10] = (u8)((write_ctr >> 8) & 0xFFu);
    nonce[11] = (u8)((write_ctr >> 16) & 0xFFu);
}

static u64 aosk_build_aad(const u8 store_uuid[16], u64 fresh_gen, u64 block_gen,
                          u32 block_seq, u32 write_ctr, u32 payload_len, u16 flags, u8 aad[58]) {
    ks_cpy(aad + 0, "AOSKBLK1", 8);
    ks_cpy(aad + 8, store_uuid, 16);
    ks_wr_le64(aad + 24, fresh_gen);
    ks_wr_le64(aad + 32, block_gen);
    ks_wr_le32(aad + 40, block_seq);
    ks_wr_le32(aad + 44, write_ctr);
    ks_wr_le32(aad + 48, payload_len);
    ks_wr_le16(aad + 52, flags);
    ks_cpy(aad + 54, "AAD1", 4);
    return 58ULL;
}

static i64 aosk_seal_sector(const u8 key[32], const u8 store_uuid[16],
                            u64 fresh_gen, u64 block_gen, u32 block_seq, u32 write_ctr,
                            u16 flags, u32 payload_len, const u8 pt[4032], u8 out4096[4096]) {
    if (fresh_gen >= (1ULL << 48) || block_seq >= (1u << 24) || write_ctr >= (1u << 24) ||
        payload_len > 4032u)
        return AOS_EAOSK_STALE;
    u8 pt_pad[4032];
    ks_zero(pt_pad, 4032);
    ks_cpy(pt_pad, pt, payload_len);
    u8 nonce[12], aad[58], tag[16];
    aosk_build_nonce(fresh_gen, block_seq, write_ctr, nonce);
    u64 aad_len = aosk_build_aad(store_uuid, fresh_gen, block_gen, block_seq, write_ctr,
                                 payload_len, flags, aad);
    ks_cpy(out4096 + 0x00, "AOSKBLK1", 8);
    ks_wr_le16(out4096 + 0x08, 1u);
    ks_wr_le16(out4096 + 0x0A, flags);
    ks_wr_le32(out4096 + 0x0C, payload_len);
    ks_wr_le64(out4096 + 0x10, fresh_gen);
    ks_wr_le64(out4096 + 0x18, block_gen);
    ks_wr_le32(out4096 + 0x20, block_seq);
    ks_wr_le32(out4096 + 0x24, write_ctr);
    ks_cpy(out4096 + 0x28, "AAD1", 4);
    ks_wr_le32(out4096 + 0x2C, 0u);
    cap_aes256_gcm_siv_seal(key, nonce, aad, aad_len, pt_pad, 4032u, out4096 + 0x40, tag);
    ks_cpy(out4096 + 0x30, tag, 16);
    ks_zero(pt_pad, sizeof pt_pad);
    return 0;
}

static i64 aosk_unseal_sector(const u8 key[32], const u8 store_uuid[16],
                              const u8 in4096[4096], u64 *fresh_gen, u64 *block_gen,
                              u32 *block_seq, u32 *write_ctr, u32 *payload_len,
                              u16 *flags, u8 pt_out[4032]) {
    if (!ks_ct_eq(in4096, (const u8 *)"AOSKBLK1", 8)) return AOS_EAOSK_STALE;
    if (ks_le16(in4096 + 0x08) != 1u) return AOS_EAOSK_STALE;
    if (!ks_ct_eq(in4096 + 0x28, (const u8 *)"AAD1", 4)) return AOS_EAOSK_STALE;
    if (ks_le32(in4096 + 0x2C) != 0u) return AOS_EAOSK_STALE;
    u16 fl = ks_le16(in4096 + 0x0A);
    u32 plen = ks_le32(in4096 + 0x0C);
    u64 fgen = ks_le64(in4096 + 0x10);
    u64 bgen = ks_le64(in4096 + 0x18);
    u32 bseq = ks_le32(in4096 + 0x20);
    u32 wctr = ks_le32(in4096 + 0x24);
    if (plen > 4032u || fgen >= (1ULL << 48) || bseq >= (1u << 24) || wctr >= (1u << 24))
        return AOS_EAOSK_STALE;
    u8 nonce[12], aad[58];
    aosk_build_nonce(fgen, bseq, wctr, nonce);
    u64 aad_len = aosk_build_aad(store_uuid, fgen, bgen, bseq, wctr, plen, fl, aad);
    if (cap_aes256_gcm_siv_open(key, nonce, aad, aad_len, in4096 + 0x40, 4032u,
                                in4096 + 0x30, pt_out) != 0)
        return AOS_EAOSK_STALE;
    if (fresh_gen) *fresh_gen = fgen;
    if (block_gen) *block_gen = bgen;
    if (block_seq) *block_seq = bseq;
    if (write_ctr) *write_ctr = wctr;
    if (payload_len) *payload_len = plen;
    if (flags) *flags = fl;
    return 0;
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

/* --- KeystoreCap Ancestry & Initialization --- */
static int ks_ancestry_alive(u32 slot) {
    u32 cur = slot;
    for (int depth = 0; depth < 32; depth++) {
        if (cur >= 32u || !g_ks_caps[cur].live) return 0;
        if (g_ks_caps[cur].parent_slot == 0xFFFFFFFFu) return 1;
        u32 p = g_ks_caps[cur].parent_slot;
        if (p >= 32u || !g_ks_caps[p].live || g_ks_caps[p].slot_epoch != g_ks_caps[cur].parent_epoch)
            return 0;
        cur = p;
    }
    return 0;
}

static int ks_is_descendant(u32 anc_slot, u32 anc_epoch, u32 tgt_slot) {
    if (tgt_slot >= 32u || !g_ks_caps[tgt_slot].live) return 0;
    if (tgt_slot == anc_slot && g_ks_caps[tgt_slot].slot_epoch == anc_epoch) return 1;
    u32 cur = tgt_slot;
    for (int depth = 0; depth < 32; depth++) {
        u32 p = g_ks_caps[cur].parent_slot;
        if (p == 0xFFFFFFFFu) return 0;
        if (p == anc_slot && g_ks_caps[cur].parent_epoch == anc_epoch) return 1;
        if (p >= 32u || !g_ks_caps[p].live) return 0;
        cur = p;
    }
    return 0;
}

static void ks_revoke_subtree(u32 slot) {
    if (slot >= 32u || !g_ks_caps[slot].live) return;
    u32 ep = g_ks_caps[slot].slot_epoch;
    g_ks_caps[slot].live = 0;
    if (g_ks_caps[slot].slot_epoch == 0xFFFFFFFFu) g_ks_caps[slot].retired = 1;
    else g_ks_caps[slot].slot_epoch++;
    for (u32 i = 0; i < 32u; i++) {
        if (g_ks_caps[i].live && g_ks_caps[i].parent_slot == slot && g_ks_caps[i].parent_epoch == ep)
            ks_revoke_subtree(i);
    }
}

static void aosk_rebuild_bitmap_from_manifest(const u64 seq_gen[256], const u8 seq_lba[256],
                                              u32 mirror_lba, u64 out_bm[4]) {
    for (int bi = 0; bi < 4; bi++) out_bm[bi] = 0ULL;
    out_bm[0] = 0x7ULL; /* genesis metadata blocks 0, 1, 2 */
    if (mirror_lba < 256u) out_bm[mirror_lba >> 6] |= (1ULL << (mirror_lba & 63u));
    for (u32 s = 0; s < 256u; s++) {
        if (seq_gen[s] != 0ULL) {
            u32 lba = seq_lba[s];
            out_bm[lba >> 6] |= (1ULL << (lba & 63u));
        }
    }
}

/* Seal authenticated manifest ("AOSKMAN1", mirror_lba, seq_gen[256], seq_lba[256], seq_wctr[256] = 3344 B <= 4032 B)
 * into a 4096-byte AOSKBLK1 sector using domain-separated AOSK_MANIFEST_BSEQ (disjoint from data [0..255]),
 * compute SHA-256(sector) -> out_root[32] (bound into TPM_H_FRESH), and write to VirtIO-Blk at disk_sector. */
static int aosk_persist_manifest_sector(u64 disk_sector, u64 gen, u32 mirror_lba,
                                        const u64 seq_gen[256], const u8 seq_lba[256], const u32 seq_wctr[256],
                                        u32 wctr, u8 out_root[32]) {
    static u8 pt[4032], sec[4096], sc[512];
    int ok = 0;
    ks_zero(pt, sizeof pt);
    ks_cpy(pt, "AOSKMAN1", 8);
    ks_wr_le32(pt + 8, mirror_lba);
    ks_wr_le32(pt + 12, 0u);
    for (u32 s = 0; s < 256u; s++) ks_wr_le64(pt + 16 + s * 8u, seq_gen[s]);
    for (u32 s = 0; s < 256u; s++) pt[16 + 2048 + s] = seq_lba[s];
    for (u32 s = 0; s < 256u; s++) ks_wr_le32(pt + 2320 + s * 4u, seq_wctr[s]);
    if (aosk_seal_sector(g_aosk_r3_key, STORE_REGION3, gen, gen, AOSK_MANIFEST_BSEQ, wctr, 1u, 3344u, pt, sec) == 0 &&
        cap_sha256(sec, 4096, out_root, 32, sc, sizeof sc) == 0 &&
        blk_kernel_rw4k_timeout(disk_sector, sec, 1, 500) == 0) {
        ok = 1;
    }
    ks_zero(pt, sizeof pt);
    ks_zero(sec, sizeof sec);
    ks_zero(sc, sizeof sc);
    return ok;
}

/* Read manifest sector from persistent VirtIO-Blk disk, verify SHA-256(sec) == expected_root[32]
 * (binding manifest strictly to TPM_H_FRESH anchor), and unseal/authenticate via AES-256-GCM-SIV! */
static int aosk_load_manifest_from_disk(u64 disk_sector, u64 expected_gen, const u8 expected_root[32],
                                        u64 out_seq_gen[256], u8 out_seq_lba[256], u32 out_seq_wctr[256],
                                        u32 *out_mirror) {
    static u8 sec[4096], pt[4032], got_root[32], sc[512];
    int ok = 0;
    if (blk_kernel_rw4k_timeout(disk_sector, sec, 0, 500) == 0 &&
        cap_sha256(sec, 4096, got_root, 32, sc, sizeof sc) == 0 &&
        ks_ct_eq(got_root, expected_root, 32)) {
        u64 fgen = 0, bgen = 0; u32 bseq = 0, wctr = 0, plen = 0; u16 fl = 0;
        if (aosk_unseal_sector(g_aosk_r3_key, STORE_REGION3, sec, &fgen, &bgen, &bseq, &wctr, &plen, &fl, pt) == 0 &&
            fgen == expected_gen && bgen == expected_gen && bseq == AOSK_MANIFEST_BSEQ &&
            fl == 1u && plen == 3344u && ks_ct_eq(pt, (const u8 *)"AOSKMAN1", 8)) {
            u32 mlba = ks_le32(pt + 8);
            int mlba_ok = (expected_gen == 1ULL) ? (mlba == 0u) : (mlba >= 3u && mlba < 256u);
            if (mlba_ok) {
                u64 seen_lba[4] = { 0x7ULL, 0ULL, 0ULL, 0ULL };
                if (mlba >= 3u) seen_lba[mlba >> 6] |= (1ULL << (mlba & 63u));
                int entries_ok = 1;
                for (u32 s = 0; s < 256u; s++) {
                    u64 sg = ks_le64(pt + 16 + s * 8u);
                    u8 sl = pt[16 + 2048 + s];
                    if (sg != 0ULL) {
                        u64 bit = 1ULL << (sl & 63u);
                        if (sg > expected_gen || sl < 3u || (seen_lba[sl >> 6] & bit) != 0ULL ||
                            ks_le32(pt + 2320 + s * 4u) >= (1u << 24)) {
                            entries_ok = 0;
                            break;
                        }
                        seen_lba[sl >> 6] |= bit;
                    }
                }
                if (entries_ok) {
                    for (u32 s = 0; s < 256u; s++) out_seq_gen[s] = ks_le64(pt + 16 + s * 8u);
                    for (u32 s = 0; s < 256u; s++) out_seq_lba[s] = pt[16 + 2048 + s];
                    for (u32 s = 0; s < 256u; s++) out_seq_wctr[s] = ks_le32(pt + 2320 + s * 4u);
                    *out_mirror = mlba;
                    ok = 1;
                }
            }
        }
    }
    ks_zero(sec, sizeof sec);
    ks_zero(pt, sizeof pt);
    ks_zero(got_root, sizeof got_root);
    ks_zero(sc, sizeof sc);
    return ok;
}

void kkeystore_init_root(u64 aosu1_svn) {
    ks_zero(g_ks_caps, sizeof g_ks_caps);
    ks_zero(g_dom_ks_dead, sizeof g_dom_ks_dead);
    g_aosu1_svn = aosu1_svn;
    g_r3_bitmap_ready = 0;
    g_r3_write_frozen = 0;
    g_r3_inflight_writes = 0;
    ks_zero(g_r3_live_bitmap, sizeof g_r3_live_bitmap);
    ks_zero(g_r3_staged_bitmap, sizeof g_r3_staged_bitmap);
    g_aosk_tx_token = 0;
    g_aosk_seal_open = 0;
    /* Derive Region-3 AES-256-GCM-SIV key from KEK_root (Ring 0 only). */
    ktpm_hkdf_sha256_pub(g_tpm_kek_root, 32, "AOSK-R3-DATA-V1", g_aosk_r3_key);
    /* Slot 0: root KeystoreCap owned by init (dom=2, gen=1), STORE_ALL (0^16). */
    g_ks_caps[0].boot_id = 1;
    g_ks_caps[0].owner_dom = 2;
    g_ks_caps[0].owner_gen = 1;
    g_ks_caps[0].slot_epoch = 1;
    g_ks_caps[0].parent_slot = 0xFFFFFFFFu;
    g_ks_caps[0].parent_epoch = 0;
    ks_zero(g_ks_caps[0].store_id, 16);
    g_ks_caps[0].op_mask = KS_OP_MASK_ALL;
    g_ks_caps[0].flags = 0;
    g_ks_caps[0].live = 1;
    g_ks_caps[0].retired = 0;
}

/* --- Region-3 SYS_BLK_IO Write Admission & Drain (FrameLock) --- */
int kkeystore_r3_write_admit(u32 lba) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    if (!g_r3_bitmap_ready || g_r3_write_frozen || lba >= 256u ||
        ((g_r3_live_bitmap[lba >> 6] >> (lba & 63u)) & 1ULL) != 0ULL) {
        spin_unlock_irqrestore(&frame_lock, rf);
        return 0;
    }
    g_r3_inflight_writes++;
    spin_unlock_irqrestore(&frame_lock, rf);
    return 1;
}

void kkeystore_r3_write_done(void) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    if (g_r3_inflight_writes > 0) g_r3_inflight_writes--;
    spin_unlock_irqrestore(&frame_lock, rf);
}

/* --- Internal Pending-Transaction Cleanup & Domain Retirement Hooks --- */
static i64 aosk_internal_abort_pending(void) {
    u8 cur[112];
    if (ktpm_fresh_read(cur) != 0 || !aosk_anchor_wellformed(cur)) {
        g_tpm_frozen = 1;
        g_aosk_seal_open = 0;
        g_r3_write_frozen = 1;
        return AOS_ETPM_FAULT;
    }
    u64 pstate = ks_le64(cur + 56);
    if (pstate == AOSK_PEND_NONE) {
        u64 rf = spin_lock_irqsave(&frame_lock);
        for (int bi = 0; bi < 4; bi++) {
            g_r3_staged_bitmap[bi] = 0ULL;
            g_tx_sealed_mask[bi] = 0ULL;
            g_tx_alloc_bitmap[bi] = 0ULL;
        }
        g_r3_write_frozen = 0;
        spin_unlock_irqrestore(&frame_lock, rf);
        ks_zero(g_staged_seq_gen, sizeof g_staged_seq_gen);
        ks_zero(g_staged_seq_lba, sizeof g_staged_seq_lba);
        ks_zero(g_tx_sealed_lba, sizeof g_tx_sealed_lba);
        g_aosk_seal_open = 0;
        g_aosk_tx_token = 0;
        g_aosk_owner_gen = 0;
        ks_cpy(g_aosk_cur_anchor, cur, 112);
        return 0;
    }
    u64 cfloor = ks_le64(cur + 48);
    u64 pfloor = ks_le64(cur + 104);
    u8 next[112];
    ks_cpy(next, cur, 112);
    ks_wr_le64(next + 48, pfloor > cfloor ? pfloor : cfloor);
    ks_wr_le64(next + 56, AOSK_PEND_NONE);
    ks_wr_le64(next + 64, 0);
    ks_zero(next + 72, 32);
    ks_wr_le64(next + 104, 0);
    if (ktpm_fresh_write(next) != 0) {
        g_tpm_frozen = 1;
        g_aosk_seal_open = 0;
        g_r3_write_frozen = 1;
        return AOS_ETPM_FAULT;
    }
    ks_cpy(g_aosk_cur_anchor, next, 112);
    {
        u64 rf = spin_lock_irqsave(&frame_lock);
        for (int bi = 0; bi < 4; bi++) {
            g_r3_staged_bitmap[bi] = 0ULL;
            g_tx_sealed_mask[bi] = 0ULL;
            g_tx_alloc_bitmap[bi] = 0ULL;
        }
        g_r3_write_frozen = 0;
        spin_unlock_irqrestore(&frame_lock, rf);
    }
    ks_zero(g_staged_seq_gen, sizeof g_staged_seq_gen);
    ks_zero(g_staged_seq_lba, sizeof g_staged_seq_lba);
    ks_zero(g_tx_sealed_lba, sizeof g_tx_sealed_lba);
    g_aosk_seal_open = 0;
    g_aosk_tx_token = 0;
    g_aosk_owner_gen = 0;
    return 0;
}

void kkeystore_on_dom_cut1(u32 dom) {
    if (dom < 16u) g_dom_ks_dead[dom] = 1u;
}

void kkeystore_on_dom_cut2(u32 dom, u32 dying_gen) {
    /* Invalidate all KeystoreCap records owned by (dom, dying_gen). */
    for (u32 i = 0; i < 32u; i++) {
        if (g_ks_caps[i].live && g_ks_caps[i].owner_dom == dom &&
            g_ks_caps[i].owner_gen == dying_gen) {
            ks_revoke_subtree(i);
        }
    }
    if (dom == 3u) {
        if (!ks_mutex_trylock()) {
            /* Keep g_dom_ks_dead[3] set until kkeystore_reap_step() completes cleanup. */
            g_aosk_reap_pending_gen = dying_gen;
            return;
        }
        if (g_aosk_tx_token != 0 && g_aosk_owner_dom == dom && g_aosk_owner_gen == dying_gen) {
            (void)aosk_internal_abort_pending();
        }
        u64 rf = spin_lock_irqsave(&frame_lock);
        g_r3_bitmap_ready = 0;
        spin_unlock_irqrestore(&frame_lock, rf);
        ks_mutex_unlock();
    }
    if (dom < 16u) g_dom_ks_dead[dom] = 0u;
}

int kkeystore_reap_step(void) {
    u32 pend = g_aosk_reap_pending_gen;
    if (pend == 0u) return 0;
    if (!ks_mutex_trylock()) return 1;
    if (g_aosk_tx_token != 0 && g_aosk_owner_dom == 3u && g_aosk_owner_gen == pend) {
        (void)aosk_internal_abort_pending();
    }
    u64 rf = spin_lock_irqsave(&frame_lock);
    g_r3_bitmap_ready = 0;
    spin_unlock_irqrestore(&frame_lock, rf);
    g_aosk_reap_pending_gen = 0u;
    g_dom_ks_dead[3u] = 0u;
    ks_mutex_unlock();
    return 1;
}

/* --- Ring-3 safe copy-in and pinned physical copyout (C2) --- */
static int ks_copy_in(unsigned caller_slot, void *dst, u64 buf_va, u64 len) {
    if (buf_va == 0) return 0;
    if (caller_slot >= ST_ND) {
        ks_cpy(dst, (const void *)buf_va, len);
        return 1;
    }
    if (buf_va < U_LO || len > (U_HI - U_LO) || buf_va > (U_HI - len)) return 0;
    return dom_copy_from_user(caller_slot, dst, buf_va, len);
}

static int ks_copy_out(unsigned caller_slot, u32 caller_dom, u64 caller_gen,
                       u64 buf_va, const void *src, u64 len) {
    if (buf_va == 0) return 0;
    if (caller_slot >= ST_ND) {
        ks_cpy((void *)buf_va, src, len);
        return 1;
    }
    if (buf_va < U_LO || len > (U_HI - U_LO) || buf_va > (U_HI - len)) return 0;
    /* Strict lock order: FrameLock -> PermitLock -> SchedLock. */
    u64 frf = spin_lock_irqsave(&frame_lock);
    u64 prf = spin_lock_irqsave(&permit_lock);
    u64 srf = spin_lock_irqsave(&sched_lock);
    int live_ok = (caller_dom < 16u && !g_dom_ks_dead[caller_dom]) &&
                  cap_dom_is_live_slot(caller_slot) &&
                  doms[caller_slot].dom_id == caller_dom &&
                  doms[caller_slot].dom_gen == caller_gen;
    spin_unlock_irqrestore(&sched_lock, srf);
    spin_unlock_irqrestore(&permit_lock, prf);
    if (!live_ok) {
        spin_unlock_irqrestore(&frame_lock, frf);
        return 0;
    }
    u8 *pt = dom_pt(caller_slot);
    u64 done = 0;
    int ok = 1;
    while (done < len) {
        u64 cur_va = buf_va + done;
        u64 pg = cur_va & ~(PG - 1ULL);
        u64 off = cur_va & (PG - 1ULL);
        u64 chunk = PG - off;
        if (chunk > len - done) chunk = len - done;
        i64 pa = upt_lookup(pt, PG, (i64)pg, 1);
        if (pa < 0) { ok = 0; break; }
        ks_cpy((u8 *)(u64)pa + off, (const u8 *)src + done, chunk);
        done += chunk;
    }
    spin_unlock_irqrestore(&frame_lock, frf);
    return ok;
}

/* --- Stage-1 Signature Conjunction Helper (C10a / C10b) --- */
i64 kkeystore_stage1_verify_sigs(int frame_ok, u64 n_entries, u64 thr_release,
                                 const u64 *entries_5x, int pq_mode) {
    if (n_entries > 16ULL) return 0;
    u8 args[24 + 16 * 40];
    ks_zero(args, sizeof args);
    ks_wr_le64(args + 0, frame_ok ? 1ULL : 0ULL);
    ks_wr_le64(args + 8, n_entries);
    ks_wr_le64(args + 16, thr_release);
    for (u64 i = 0; i < n_entries; i++) {
        u64 off = 24ULL + i * 40ULL;
        for (u64 j = 0; j < 5; j++) ks_wr_le64(args + off + j * 8ULL, entries_5x[i * 5 + j]);
    }
    u64 len = 24ULL + n_entries * 40ULL;
    return pq_mode ? cap_hybrid_sig_count(args, len) : cap_classical_sig_count(args, len);
}

/* --- SYS_KEYSTORE_OP (27) Dispatcher --- */
i64 kkeystore_syscall(unsigned caller_slot, u32 caller_dom, u64 caller_gen,
                      u64 ks_cap, u64 op, u64 arg1, u64 arg2,
                      u64 buf_va, u64 buf_len, u64 *rdx_out) {
    if (rdx_out) *rdx_out = BOOT_ERR_CLEAN;
    if (arg1 != 0 || arg2 != 0) return AOS_EINVAL;
    if (op < KS_OP_COUNTER_READ || op > KS_OP_AOSK_ATTACH_READ) return AOS_EINVAL;
    if (!ks_mutex_trylock()) return AOS_EAGAIN;

    u32 slot = (u32)(ks_cap & 0xFFFFFFFFu);
    u32 req_ep = (u32)(ks_cap >> 32);
    if (slot >= 32u || !g_ks_caps[slot].live || g_ks_caps[slot].slot_epoch != req_ep ||
        !ks_ancestry_alive(slot)) {
        ks_mutex_unlock();
        return AOS_EREVOKED;
    }
    /* C1: Strictly authenticate caller identity against cap owner (never derive from cap). */
    if (g_ks_caps[slot].owner_dom != caller_dom ||
        (u64)g_ks_caps[slot].owner_gen != caller_gen) {
        ks_mutex_unlock();
        return AOS_EPERM;
    }

    /* Call extracted Typed Alien-S admission leaf cap_ks_op_admit (C9). */
    u8 admit_args[184];
    ks_zero(admit_args, sizeof admit_args);
    int store_match = (op <= 4u) ? 1 : ks_ct_eq(g_ks_caps[slot].store_id, STORE_REGION3, 16);
    ks_wr_le64(admit_args + 0, op);
    ks_wr_le64(admit_args + 8, caller_dom);
    ks_wr_le64(admit_args + 16, caller_gen);
    ks_wr_le64(admit_args + 24, g_ks_caps[slot].live);
    ks_wr_le64(admit_args + 32, ks_ancestry_alive(slot) ? 1ULL : 0ULL);
    ks_wr_le64(admit_args + 40, g_ks_caps[slot].owner_dom);
    ks_wr_le64(admit_args + 48, g_ks_caps[slot].owner_gen);
    ks_wr_le64(admit_args + 56, g_ks_caps[slot].slot_epoch);
    ks_wr_le64(admit_args + 64, req_ep);
    ks_wr_le64(admit_args + 72, g_ks_caps[slot].op_mask);
    ks_wr_le64(admit_args + 80, g_ks_caps[slot].flags);
    ks_wr_le64(admit_args + 104, store_match ? 1ULL : 0ULL);
    ks_wr_le64(admit_args + 144, g_r3_bitmap_ready ? 1ULL : 0ULL);
    ks_wr_le64(admit_args + 152, g_aosk_tx_token != 0 ? 1ULL : 0ULL);
    ks_wr_le64(admit_args + 160, g_tpm_frozen ? 1ULL : 0ULL);
    ks_wr_le64(admit_args + 168, (caller_dom < 16u && g_dom_ks_dead[caller_dom]) ? 1ULL : 0ULL);
    ks_wr_le64(admit_args + 176, 1ULL);

    if (op == KS_OP_COUNTER_READ) {
        if (buf_len < 8u || buf_va == 0) { ks_mutex_unlock(); return AOS_EINVAL; }
        if (cap_ks_op_admit(admit_args, sizeof admit_args) != 1) { ks_mutex_unlock(); return AOS_EPERM; }
        ks_wr_le64(g_ks_rsp_buf, g_tpm_effective_svn);
        if (!ks_copy_out(caller_slot, caller_dom, caller_gen, buf_va, g_ks_rsp_buf, 8)) {
            ks_zero(g_ks_rsp_buf, 8); ks_mutex_unlock(); return AOS_EFAULT;
        }
        ks_zero(g_ks_rsp_buf, 8);
        if (rdx_out) *rdx_out = BOOT_OK;
        ks_mutex_unlock();
        return 0;
    }

    if (op == KS_OP_COUNTER_ADVANCE) {
        if (buf_len < 8u || buf_va == 0) { ks_mutex_unlock(); return AOS_EINVAL; }
        if (!ks_copy_in(caller_slot, g_ks_req_buf, buf_va, 8)) { ks_mutex_unlock(); return AOS_EFAULT; }
        u64 target_svn = ks_le64(g_ks_req_buf);
        ks_wr_le64(admit_args + 112, target_svn);
        ks_wr_le64(admit_args + 120, g_aosu1_svn);
        ks_wr_le64(admit_args + 128, g_tpm_effective_svn);
        if (cap_ks_op_admit(admit_args, sizeof admit_args) != 1) {
            ks_zero(g_ks_req_buf, 8);
            ks_mutex_unlock();
            return AOS_EPERM;
        }
        /* H1: Explicit unsigned wraparound and window guard before subtracting. */
        if (target_svn != g_aosu1_svn || g_aosu1_svn < g_tpm_effective_svn ||
            (g_aosu1_svn - g_tpm_effective_svn) > 16ULL) {
            ks_zero(g_ks_req_buf, 8);
            ks_mutex_unlock();
            return AOS_EPERM;
        }
        /* Burn ONESHOT in linearization cut prior to TPM side effects. */
        if (g_ks_caps[slot].flags & KS_CAP_FLAG_ONESHOT) ks_revoke_subtree(slot);
        u64 delta = g_aosu1_svn - g_tpm_effective_svn;
        for (u64 i = 0; i < delta; i++) {
            if (ktpm_ctr_svn_increment() != 0) {
                g_tpm_frozen = 1;
                if (rdx_out) *rdx_out = BOOT_ERR_INDET;
                ks_zero(g_ks_req_buf, 8);
                ks_mutex_unlock();
                return AOS_ETPM_FAULT;
            }
            g_tpm_effective_svn++;
        }
        ks_wr_le64(g_ks_rsp_buf, g_tpm_effective_svn);
        if (!ks_copy_out(caller_slot, caller_dom, caller_gen, buf_va, g_ks_rsp_buf, 8)) {
            ks_zero(g_ks_req_buf, 8); ks_zero(g_ks_rsp_buf, 8);
            ks_mutex_unlock(); return AOS_EFAULT;
        }
        ks_zero(g_ks_req_buf, 8);
        ks_zero(g_ks_rsp_buf, 8);
        if (rdx_out) *rdx_out = BOOT_OK;
        ks_mutex_unlock();
        return 0;
    }

    if (op == KS_OP_CAP_MINT) {
        if (buf_len < 32u || buf_va == 0) { ks_mutex_unlock(); return AOS_EINVAL; }
        if (!ks_copy_in(caller_slot, g_ks_req_buf, buf_va, 32)) { ks_mutex_unlock(); return AOS_EFAULT; }
        u32 tgt_dom = ks_le32(g_ks_req_buf + 0);
        u32 req_mask = ks_le32(g_ks_req_buf + 4);
        u32 req_flags = ks_le32(g_ks_req_buf + 8);
        u32 rsv = ks_le32(g_ks_req_buf + 12);
        const u8 *req_store = g_ks_req_buf + 16;
        if (rsv != 0u || tgt_dom >= 16u) { ks_zero(g_ks_req_buf, 32); ks_mutex_unlock(); return AOS_EINVAL; }
        int sm = ks_is_zero(g_ks_caps[slot].store_id, 16) ||
                 ks_ct_eq(g_ks_caps[slot].store_id, req_store, 16);
        ks_wr_le64(admit_args + 88, req_mask);
        ks_wr_le64(admit_args + 96, req_flags);
        ks_wr_le64(admit_args + 104, sm ? 1ULL : 0ULL);
        if (cap_ks_op_admit(admit_args, sizeof admit_args) != 1) {
            ks_zero(g_ks_req_buf, 32);
            ks_mutex_unlock();
            return (req_flags & ~KS_CAP_FLAG_ONESHOT) ? AOS_EINVAL : AOS_EPERM;
        }
        /* M4: Capture real target domain generation under SchedLock. */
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
        for (u32 i = 1; i < 32u; i++) {
            if (!g_ks_caps[i].live && !g_ks_caps[i].retired) { free_slot = i; break; }
        }
        if (free_slot >= 32u) { ks_zero(g_ks_req_buf, 32); ks_mutex_unlock(); return AOS_ENOMEM; }
        u32 new_ep = g_ks_caps[free_slot].slot_epoch + 1u;
        if (new_ep == 0u) new_ep = 1u;
        g_ks_caps[free_slot].boot_id = 1;
        g_ks_caps[free_slot].owner_dom = tgt_dom;
        g_ks_caps[free_slot].owner_gen = (u32)tgt_gen;
        g_ks_caps[free_slot].slot_epoch = new_ep;
        g_ks_caps[free_slot].parent_slot = slot;
        g_ks_caps[free_slot].parent_epoch = g_ks_caps[slot].slot_epoch;
        ks_cpy(g_ks_caps[free_slot].store_id, req_store, 16);
        g_ks_caps[free_slot].op_mask = g_ks_caps[slot].op_mask & req_mask;
        g_ks_caps[free_slot].flags = req_flags;
        g_ks_caps[free_slot].live = 1;
        u64 new_cap = ((u64)new_ep << 32) | (u64)free_slot;
        ks_wr_le64(g_ks_rsp_buf, new_cap);
        if (!ks_copy_out(caller_slot, caller_dom, caller_gen, buf_va, g_ks_rsp_buf, 8)) {
            g_ks_caps[free_slot].live = 0;
            ks_zero(g_ks_req_buf, 32); ks_zero(g_ks_rsp_buf, 8);
            ks_mutex_unlock(); return AOS_EFAULT;
        }
        ks_zero(g_ks_req_buf, 32);
        ks_zero(g_ks_rsp_buf, 8);
        if (rdx_out) *rdx_out = BOOT_OK;
        ks_mutex_unlock();
        return 0;
    }

    if (op == KS_OP_CAP_REVOKE) {
        if (buf_len < 8u || buf_va == 0) { ks_mutex_unlock(); return AOS_EINVAL; }
        if (!ks_copy_in(caller_slot, g_ks_req_buf, buf_va, 8)) { ks_mutex_unlock(); return AOS_EFAULT; }
        u64 tgt_cap = ks_le64(g_ks_req_buf);
        u32 tslot = (u32)(tgt_cap & 0xFFFFFFFFu);
        u32 tgt_ep = (u32)(tgt_cap >> 32);
        int ep_match = (tslot < 32u && g_ks_caps[tslot].live && g_ks_caps[tslot].slot_epoch == tgt_ep);
        int is_desc = ep_match ? ks_is_descendant(slot, g_ks_caps[slot].slot_epoch, tslot) : 0;
        ks_wr_le64(admit_args + 136, is_desc ? 1ULL : 0ULL);
        if (cap_ks_op_admit(admit_args, sizeof admit_args) != 1) {
            ks_zero(g_ks_req_buf, 8);
            ks_mutex_unlock();
            return AOS_EPERM;
        }
        ks_revoke_subtree(tslot);
        ks_zero(g_ks_req_buf, 8);
        if (rdx_out) *rdx_out = BOOT_OK;
        ks_mutex_unlock();
        return 0;
    }

    if (op == KS_OP_AOSK_ATTACH_READ) {
        if (buf_len < 56u || buf_va == 0) { ks_mutex_unlock(); return AOS_EINVAL; }
        if (g_r3_bitmap_ready == 0 || g_aosk_tx_token != 0) { ks_mutex_unlock(); return AOS_EBUSY; }
        if (cap_ks_op_admit(admit_args, sizeof admit_args) != 1) { ks_mutex_unlock(); return AOS_EPERM; }
        encode_reconcile_out(g_aosk_cur_anchor, g_ks_rsp_buf);
        if (!ks_copy_out(caller_slot, caller_dom, caller_gen, buf_va, g_ks_rsp_buf, 56)) {
            ks_zero(g_ks_rsp_buf, 56); ks_mutex_unlock(); return AOS_EFAULT;
        }
        ks_zero(g_ks_rsp_buf, 56);
        if (rdx_out) *rdx_out = BOOT_OK;
        ks_mutex_unlock();
        return 0;
    }

    if (op == KS_OP_AOSK_RECONCILE) {
        if (buf_len < 56u || buf_va == 0) { ks_mutex_unlock(); return AOS_EINVAL; }
        if (g_r3_bitmap_ready != 0 || g_aosk_tx_token != 0) { ks_mutex_unlock(); return AOS_EBUSY; }
        if (cap_ks_op_admit(admit_args, sizeof admit_args) != 1) { ks_mutex_unlock(); return AOS_EPERM; }
        u8 anchor[112];
        if (ktpm_fresh_read(anchor) != 0) {
            g_tpm_frozen = 1;
            if (rdx_out) *rdx_out = BOOT_ERR_INDET;
            ks_mutex_unlock();
            return AOS_ETPM_FAULT;
        }
        if (!aosk_anchor_wellformed(anchor)) {
            g_tpm_frozen = 1;
            if (rdx_out) *rdx_out = BOOT_ERR_INDET;
            ks_mutex_unlock();
            return AOS_ETPM_TAMPER;
        }
        u8 gen_done = anchor[0];
        u64 pstate = ks_le64(anchor + 56);
        u64 outcome = BOOT_OK;
        if (gen_done == 0u) {
            if (pstate == AOSK_PEND_GENESIS_RESERVED) {
                u8 next[112];
                ks_cpy(next, anchor, 112);
                ks_wr_le64(next + 48, ks_le64(anchor + 104));
                ks_wr_le64(next + 56, AOSK_PEND_NONE);
                ks_wr_le64(next + 64, 0);
                ks_zero(next + 72, 32);
                ks_wr_le64(next + 104, 0);
                if (ktpm_fresh_write(next) != 0) {
                    g_tpm_frozen = 1;
                    if (rdx_out) *rdx_out = BOOT_ERR_INDET;
                    ks_mutex_unlock();
                    return AOS_ETPM_FAULT;
                }
                ks_cpy(anchor, next, 112);
                outcome = BOOT_COMMITTED_REPAIR;
            }
            ks_cpy(g_aosk_cur_anchor, anchor, 112);
        } else {
            /* Authenticate manifest on its deterministic A/B disk slot BEFORE mutating TPM_H_FRESH:
             *   Case 2 (PEND_STAGED): verify inactive slot for pend_gen against anchor.pend_root, then promote.
             *   Case 1 / Case 3: verify slot for cur_gen against anchor.cur_root (and burn pend on Case 3). */
            u64 target_gen = (pstate == AOSK_PEND_STAGED) ? ks_le64(anchor + 64) : ks_le64(anchor + 8);
            const u8 *target_root = (pstate == AOSK_PEND_STAGED) ? (anchor + 72) : (anchor + 16);
            u64 disk_sec = aosk_manifest_disk_sec(target_gen);
            if (!aosk_load_manifest_from_disk(disk_sec, target_gen, target_root,
                                              g_cur_seq_gen, g_cur_seq_lba, g_cur_seq_wctr, &g_cur_mirror_lba)) {
                g_tpm_frozen = 1;
                u64 rf = spin_lock_irqsave(&frame_lock);
                g_r3_write_frozen = 1;
                g_r3_bitmap_ready = 0;
                spin_unlock_irqrestore(&frame_lock, rf);
                if (rdx_out) *rdx_out = BOOT_ERR_INDET;
                ks_mutex_unlock();
                return AOS_EAOSK_STALE;
            }
            if (pstate == AOSK_PEND_STAGED) {
                /* Case 2: promote authenticated pend -> cur in TPM_H_FRESH (disk slot is already durable!). */
                u8 next[112];
                ks_zero(next, 112);
                next[0] = 1u;
                ks_wr_le64(next + 8, ks_le64(anchor + 64));
                ks_cpy(next + 16, anchor + 72, 32);
                ks_wr_le64(next + 48, ks_le64(anchor + 104));
                if (ktpm_fresh_write(next) != 0) {
                    g_tpm_frozen = 1;
                    u64 rf = spin_lock_irqsave(&frame_lock);
                    g_r3_write_frozen = 1;
                    g_r3_bitmap_ready = 0;
                    spin_unlock_irqrestore(&frame_lock, rf);
                    if (rdx_out) *rdx_out = BOOT_ERR_INDET;
                    ks_mutex_unlock();
                    return AOS_ETPM_FAULT;
                }
                ks_cpy(anchor, next, 112);
                outcome = BOOT_COMMITTED_REPAIR;
            } else if (pstate == AOSK_PEND_RESERVED) {
                /* Case 3: burn abandoned PEND_RESERVED preserving monotone floor. */
                u8 next[112];
                ks_cpy(next, anchor, 112);
                u64 cfloor = ks_le64(anchor + 48);
                u64 pfloor = ks_le64(anchor + 104);
                ks_wr_le64(next + 48, pfloor > cfloor ? pfloor : cfloor);
                ks_wr_le64(next + 56, AOSK_PEND_NONE);
                ks_wr_le64(next + 64, 0);
                ks_zero(next + 72, 32);
                ks_wr_le64(next + 104, 0);
                if (ktpm_fresh_write(next) != 0) {
                    g_tpm_frozen = 1;
                    u64 rf = spin_lock_irqsave(&frame_lock);
                    g_r3_write_frozen = 1;
                    g_r3_bitmap_ready = 0;
                    spin_unlock_irqrestore(&frame_lock, rf);
                    if (rdx_out) *rdx_out = BOOT_ERR_INDET;
                    ks_mutex_unlock();
                    return AOS_ETPM_FAULT;
                }
                ks_cpy(anchor, next, 112);
                outcome = BOOT_COMMITTED_REPAIR;
            }
            ks_cpy(g_aosk_cur_anchor, anchor, 112);
            u64 rebuilt_bm[4];
            aosk_rebuild_bitmap_from_manifest(g_cur_seq_gen, g_cur_seq_lba, g_cur_mirror_lba, rebuilt_bm);
            ks_zero(g_staged_seq_gen, sizeof g_staged_seq_gen);
            ks_zero(g_staged_seq_lba, sizeof g_staged_seq_lba);
            u64 rf = spin_lock_irqsave(&frame_lock);
            for (int bi = 0; bi < 4; bi++) {
                g_r3_live_bitmap[bi] = rebuilt_bm[bi];
                g_r3_staged_bitmap[bi] = 0ULL;
                g_tx_sealed_mask[bi] = 0ULL;
                g_tx_alloc_bitmap[bi] = 0ULL;
            }
            g_r3_bitmap_ready = 1;
            spin_unlock_irqrestore(&frame_lock, rf);
        }
        encode_reconcile_out(g_aosk_cur_anchor, g_ks_rsp_buf);
        if (!ks_copy_out(caller_slot, caller_dom, caller_gen, buf_va, g_ks_rsp_buf, 56)) {
            ks_zero(g_ks_rsp_buf, 56); ks_mutex_unlock(); return AOS_EFAULT;
        }
        ks_zero(g_ks_rsp_buf, 56);
        if (rdx_out) *rdx_out = outcome;
        ks_mutex_unlock();
        return 0;
    }

    if (op == KS_OP_AOSK_GENESIS) {
        if (buf_len < 48u || buf_va == 0) { ks_mutex_unlock(); return AOS_EINVAL; }
        if (cap_ks_op_admit(admit_args, sizeof admit_args) != 1) { ks_mutex_unlock(); return AOS_EPERM; }
        u8 anchor[112];
        if (ktpm_fresh_read(anchor) != 0 || !aosk_anchor_wellformed(anchor)) {
            g_tpm_frozen = 1;
            if (rdx_out) *rdx_out = BOOT_ERR_INDET;
            ks_mutex_unlock();
            return AOS_ETPM_FAULT;
        }
        if (anchor[0] != 0u) { ks_mutex_unlock(); return AOS_EPERM; }
        if (ks_le64(anchor + 56) != AOSK_PEND_NONE) { ks_mutex_unlock(); return AOS_EAOSK_STALE; }
        u64 old_floor = ks_le64(anchor + 48);
        if (old_floor + 3ULL >= (1ULL << 24)) { ks_mutex_unlock(); return AOS_EAOSK_STALE; }
        /* Write 1: reserve-before-seal (PEND_GENESIS_RESERVED). */
        u8 w1[112];
        ks_cpy(w1, anchor, 112);
        ks_wr_le64(w1 + 56, AOSK_PEND_GENESIS_RESERVED);
        ks_wr_le64(w1 + 64, 1ULL);
        ks_zero(w1 + 72, 32);
        ks_wr_le64(w1 + 104, old_floor + 3ULL);
        if (ktpm_fresh_write(w1) != 0) {
            g_tpm_frozen = 1;
            if (rdx_out) *rdx_out = BOOT_ERR_INDET;
            ks_mutex_unlock();
            return AOS_ETPM_FAULT;
        }
        /* Persist initial genesis manifest sector to Region-3 disk and bind its SHA-256 as cur_root! */
        u8 gen_root[32];
        ks_zero(g_cur_seq_gen, sizeof g_cur_seq_gen);
        ks_zero(g_cur_seq_lba, sizeof g_cur_seq_lba);
        ks_zero(g_cur_seq_wctr, sizeof g_cur_seq_wctr);
        g_cur_mirror_lba = 0u;
        if (!aosk_persist_manifest_sector(aosk_manifest_disk_sec(1ULL), 1ULL, 0u,
                                          g_cur_seq_gen, g_cur_seq_lba, g_cur_seq_wctr, (u32)(old_floor + 2ULL), gen_root)) {
            g_tpm_frozen = 1;
            if (rdx_out) *rdx_out = BOOT_ERR_INDET;
            ks_mutex_unlock();
            return AOS_ETPM_FAULT;
        }
        /* Write 2: commit genesis_done = 1, cur_gen = 1, cur_root = SHA-256(persisted_manifest_sec). */
        u8 w2[112];
        ks_zero(w2, 112);
        w2[0] = 1u;
        ks_wr_le64(w2 + 8, 1ULL);
        ks_cpy(w2 + 16, gen_root, 32);
        ks_wr_le64(w2 + 48, old_floor + 3ULL);
        if (ktpm_fresh_write(w2) != 0) {
            g_tpm_frozen = 1;
            if (rdx_out) *rdx_out = BOOT_ERR_INDET;
            ks_mutex_unlock();
            return AOS_ETPM_FAULT;
        }
        ks_cpy(g_aosk_cur_anchor, w2, 112);
        aosk_rebuild_bitmap_from_manifest(g_cur_seq_gen, g_cur_seq_lba, 0u, g_r3_live_bitmap);
        g_r3_bitmap_ready = 1;
        ks_wr_le64(g_ks_rsp_buf + 0, 1ULL);
        ks_wr_le64(g_ks_rsp_buf + 8, old_floor + 3ULL);
        ks_cpy(g_ks_rsp_buf + 16, gen_root, 32);
        if (!ks_copy_out(caller_slot, caller_dom, caller_gen, buf_va, g_ks_rsp_buf, 48)) {
            ks_zero(g_ks_rsp_buf, 48); ks_mutex_unlock(); return AOS_EFAULT;
        }
        ks_zero(g_ks_rsp_buf, 48);
        if (rdx_out) *rdx_out = BOOT_OK;
        ks_mutex_unlock();
        return 0;
    }

    if (op == KS_OP_AOSK_RESERVE) {
        if (buf_len < 24u || buf_va == 0) { ks_mutex_unlock(); return AOS_EINVAL; }
        if (g_r3_bitmap_ready != 1 || g_aosk_tx_token != 0) { ks_mutex_unlock(); return AOS_EBUSY; }
        if (cap_ks_op_admit(admit_args, sizeof admit_args) != 1) { ks_mutex_unlock(); return AOS_EPERM; }
        if (!ks_copy_in(caller_slot, g_ks_req_buf, buf_va, 16)) { ks_mutex_unlock(); return AOS_EFAULT; }
        u64 next_gen = ks_le64(g_ks_req_buf + 0);
        u32 blk_cnt = ks_le32(g_ks_req_buf + 8);
        u32 rsv = ks_le32(g_ks_req_buf + 12);
        if (rsv != 0u || blk_cnt < 1u || blk_cnt > 64u) {
            ks_zero(g_ks_req_buf, 16); ks_mutex_unlock(); return AOS_EINVAL;
        }
        u8 anchor[112];
        if (ktpm_fresh_read(anchor) != 0 || !aosk_anchor_wellformed(anchor)) {
            g_tpm_frozen = 1; if (rdx_out) *rdx_out = BOOT_ERR_INDET;
            ks_zero(g_ks_req_buf, 16); ks_mutex_unlock(); return AOS_ETPM_FAULT;
        }
        u64 cur_gen = ks_le64(anchor + 8);
        u64 cur_floor = ks_le64(anchor + 48);
        if (anchor[0] != 1u || ks_le64(anchor + 56) != AOSK_PEND_NONE ||
            next_gen != cur_gen + 1ULL || cur_floor + blk_cnt >= (1ULL << 24)) {
            ks_zero(g_ks_req_buf, 16); ks_mutex_unlock(); return AOS_EAOSK_STALE;
        }
        u8 next[112];
        ks_cpy(next, anchor, 112);
        ks_wr_le64(next + 56, AOSK_PEND_RESERVED);
        ks_wr_le64(next + 64, next_gen);
        ks_zero(next + 72, 32);
        ks_wr_le64(next + 104, cur_floor + blk_cnt);
        if (ktpm_fresh_write(next) != 0) {
            g_tpm_frozen = 1; if (rdx_out) *rdx_out = BOOT_ERR_INDET;
            ks_zero(g_ks_req_buf, 16); ks_mutex_unlock(); return AOS_ETPM_FAULT;
        }
        g_aosk_tx_token = ++g_aosk_tx_seq;
        g_aosk_tx_gen = next_gen;
        g_aosk_owner_dom = caller_dom;
        g_aosk_owner_gen = caller_gen;
        g_aosk_seal_open = 1;
        g_aosk_old_floor = (u32)cur_floor;
        g_aosk_next_wctr = (u32)cur_floor;
        g_aosk_limit_wctr = (u32)(cur_floor + blk_cnt);
        for (int bi = 0; bi < 4; bi++) { g_tx_sealed_mask[bi] = 0ULL; g_tx_alloc_bitmap[bi] = 0ULL; }
        ks_zero(g_tx_sealed_lba, sizeof g_tx_sealed_lba);
        ks_zero(g_tx_sealed_wctr, sizeof g_tx_sealed_wctr);
        ks_wr_le64(g_ks_rsp_buf + 0, g_aosk_tx_token);
        ks_wr_le64(g_ks_rsp_buf + 8, cur_floor);
        ks_wr_le64(g_ks_rsp_buf + 16, cur_floor + blk_cnt);
        if (!ks_copy_out(caller_slot, caller_dom, caller_gen, buf_va, g_ks_rsp_buf, 24)) {
            ks_zero(g_ks_req_buf, 16); ks_zero(g_ks_rsp_buf, 24);
            ks_mutex_unlock(); return AOS_EFAULT;
        }
        ks_zero(g_ks_req_buf, 16);
        ks_zero(g_ks_rsp_buf, 24);
        if (rdx_out) *rdx_out = BOOT_OK;
        ks_mutex_unlock();
        return 0;
    }

    if (op == KS_OP_AOSK_SEAL_BLOCK) {
        if (buf_len < 4096u || buf_va == 0) { ks_mutex_unlock(); return AOS_EINVAL; }
        if (cap_ks_op_admit(admit_args, sizeof admit_args) != 1) { ks_mutex_unlock(); return AOS_EPERM; }
        if (!ks_copy_in(caller_slot, g_ks_req_buf, buf_va, 4056)) { ks_mutex_unlock(); return AOS_EFAULT; }
        u64 tok = ks_le64(g_ks_req_buf + 0);
        u32 bseq = ks_le32(g_ks_req_buf + 8);
        u16 fl = ks_le16(g_ks_req_buf + 12);
        u16 rsv1 = ks_le16(g_ks_req_buf + 14);
        u32 plen = ks_le32(g_ks_req_buf + 16);
        u32 rsv2 = ks_le32(g_ks_req_buf + 20);
        if (rsv1 != 0u || rsv2 != 0u || plen > 4032u || bseq >= 256u) {
            ks_zero(g_ks_req_buf, 4056); ks_mutex_unlock(); return AOS_EINVAL;
        }
        if (tok == 0 || tok != g_aosk_tx_token || caller_dom != g_aosk_owner_dom ||
            caller_gen != g_aosk_owner_gen || !g_aosk_seal_open ||
            g_aosk_next_wctr >= g_aosk_limit_wctr) {
            ks_zero(g_ks_req_buf, 4056); ks_mutex_unlock(); return AOS_EAOSK_STALE;
        }
        if (((g_tx_sealed_mask[bseq >> 6] >> (bseq & 63u)) & 1ULL) != 0ULL) {
            ks_zero(g_ks_req_buf, 4056); ks_mutex_unlock(); return AOS_EINVAL;
        }
        u32 wctr = g_aosk_next_wctr++;
        i64 rc = aosk_seal_sector(g_aosk_r3_key, STORE_REGION3, g_aosk_tx_gen, g_aosk_tx_gen,
                                  bseq, wctr, fl, plen, g_ks_req_buf + 24, g_ks_rsp_buf);
        if (rc != 0) {
            ks_zero(g_ks_req_buf, 4056); ks_zero(g_ks_rsp_buf, 4096);
            ks_mutex_unlock(); return rc;
        }
        int free_lba = aosk_alloc_free_lba(wctr);
        if (free_lba < 0) {
            ks_zero(g_ks_req_buf, 4056); ks_zero(g_ks_rsp_buf, 4096);
            ks_mutex_unlock(); return AOS_ENOMEM;
        }
        if (!ks_copy_out(caller_slot, caller_dom, caller_gen, buf_va, g_ks_rsp_buf, 4096)) {
            g_tx_alloc_bitmap[(u32)free_lba >> 6] &= ~(1ULL << ((u32)free_lba & 63u));
            ks_zero(g_ks_req_buf, 4056); ks_zero(g_ks_rsp_buf, 4096);
            ks_mutex_unlock(); return AOS_EFAULT;
        }
        g_tx_sealed_mask[bseq >> 6] |= (1ULL << (bseq & 63u));
        g_tx_sealed_lba[bseq] = (u8)free_lba;
        g_tx_sealed_wctr[bseq] = wctr;
        ks_zero(g_ks_req_buf, 4056);
        ks_zero(g_ks_rsp_buf, 4096);
        if (rdx_out) *rdx_out = BOOT_OK;
        ks_mutex_unlock();
        return 0;
    }

    if (op == KS_OP_AOSK_UNSEAL_BLOCK) {
        if (buf_len < 4096u || buf_va == 0) { ks_mutex_unlock(); return AOS_EINVAL; }
        if (g_r3_bitmap_ready != 1) { ks_mutex_unlock(); return AOS_EBUSY; }
        if (cap_ks_op_admit(admit_args, sizeof admit_args) != 1) { ks_mutex_unlock(); return AOS_EPERM; }
        if (!ks_copy_in(caller_slot, g_ks_req_buf, buf_va, 4096)) { ks_mutex_unlock(); return AOS_EFAULT; }
        u64 fgen = 0, bgen = 0; u32 bseq = 0, wctr = 0, plen = 0; u16 fl = 0;
        i64 rc = aosk_unseal_sector(g_aosk_r3_key, STORE_REGION3, g_ks_req_buf,
                                    &fgen, &bgen, &bseq, &wctr, &plen, &fl, g_ks_rsp_buf + 32);
        if (rc != 0) {
            ks_zero(g_ks_req_buf, 4096); ks_zero(g_ks_rsp_buf, 4064);
            ks_mutex_unlock(); return rc;
        }
        /* M3: Enforce upper-bound freshness AND exact committed-manifest anti-rollback
         * (rejects pre-reconcile, aborted/uncommitted bseq with seq_gen==0, and superseded bgen/fgen)! */
        u64 cur_gen = ks_le64(g_aosk_cur_anchor + 8);
        if (bseq >= 256u || fgen > cur_gen || bgen > cur_gen ||
            g_cur_seq_gen[bseq] == 0ULL || fgen != g_cur_seq_gen[bseq] || bgen != g_cur_seq_gen[bseq] ||
            wctr != g_cur_seq_wctr[bseq]) {
            ks_zero(g_ks_req_buf, 4096); ks_zero(g_ks_rsp_buf, 4064);
            ks_mutex_unlock(); return AOS_EAOSK_STALE;
        }
        ks_wr_le64(g_ks_rsp_buf + 0, fgen);
        ks_wr_le64(g_ks_rsp_buf + 8, bgen);
        ks_wr_le32(g_ks_rsp_buf + 16, bseq);
        ks_wr_le32(g_ks_rsp_buf + 20, wctr);
        ks_wr_le32(g_ks_rsp_buf + 24, plen);
        ks_wr_le16(g_ks_rsp_buf + 28, fl);
        ks_wr_le16(g_ks_rsp_buf + 30, 0u);
        if (!ks_copy_out(caller_slot, caller_dom, caller_gen, buf_va, g_ks_rsp_buf, 4064)) {
            ks_zero(g_ks_req_buf, 4096); ks_zero(g_ks_rsp_buf, 4064);
            ks_mutex_unlock(); return AOS_EFAULT;
        }
        ks_zero(g_ks_req_buf, 4096);
        ks_zero(g_ks_rsp_buf, 4064);
        if (rdx_out) *rdx_out = BOOT_OK;
        ks_mutex_unlock();
        return 0;
    }

    if (op == KS_OP_AOSK_STAGE_ROOT) {
        if (buf_len < 56u || buf_va == 0) { ks_mutex_unlock(); return AOS_EINVAL; }
        if (cap_ks_op_admit(admit_args, sizeof admit_args) != 1) { ks_mutex_unlock(); return AOS_EPERM; }
        if (!ks_copy_in(caller_slot, g_ks_req_buf, buf_va, 56)) { ks_mutex_unlock(); return AOS_EFAULT; }
        u64 tok = ks_le64(g_ks_req_buf + 0);
        u64 next_gen = ks_le64(g_ks_req_buf + 8);
        const u8 *pend_root = g_ks_req_buf + 16;
        u32 mirror_lba = ks_le32(g_ks_req_buf + 48);
        u32 rsv = ks_le32(g_ks_req_buf + 52);
        int mirror_bad = (mirror_lba < 3u || mirror_lba >= 256u);
        if (!mirror_bad) {
            u64 mbit = 1ULL << (mirror_lba & 63u);
            if (((g_r3_live_bitmap[mirror_lba >> 6] | g_tx_alloc_bitmap[mirror_lba >> 6]) & mbit) != 0ULL)
                mirror_bad = 1;
        }
        if (rsv != 0u || ks_is_zero(pend_root, 32) || mirror_bad) {
            ks_zero(g_ks_req_buf, 56); ks_mutex_unlock(); return AOS_EINVAL;
        }
        if (tok == 0 || tok != g_aosk_tx_token || caller_dom != g_aosk_owner_dom ||
            caller_gen != g_aosk_owner_gen || next_gen != g_aosk_tx_gen || !g_aosk_seal_open) {
            ks_zero(g_ks_req_buf, 56); ks_mutex_unlock(); return AOS_EAOSK_STALE;
        }
        /* H3: Freeze writes under FrameLock and drain g_r3_inflight_writes == 0. */
        u64 rf = spin_lock_irqsave(&frame_lock);
        if (g_r3_write_frozen) {
            spin_unlock_irqrestore(&frame_lock, rf);
            ks_zero(g_ks_req_buf, 56); ks_mutex_unlock(); return AOS_EAOSK_STALE;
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
            ks_zero(g_ks_req_buf, 56); ks_mutex_unlock(); return AOS_EBUSY;
        }
        u8 anchor[112];
        if (ktpm_fresh_read(anchor) != 0) {
            g_tpm_frozen = 1;
            if (rdx_out) *rdx_out = BOOT_ERR_INDET;
            ks_zero(g_ks_req_buf, 56); ks_mutex_unlock(); return AOS_ETPM_FAULT;
        }
        if (!aosk_anchor_wellformed(anchor)) {
            g_tpm_frozen = 1;
            if (rdx_out) *rdx_out = BOOT_ERR_INDET;
            ks_zero(g_ks_req_buf, 56); ks_mutex_unlock(); return AOS_ETPM_TAMPER;
        }
        if (ks_le64(anchor + 56) != AOSK_PEND_RESERVED || ks_le64(anchor + 64) != next_gen) {
            if (ks_le64(anchor + 56) != AOSK_PEND_STAGED && !g_tpm_frozen) {
                rf = spin_lock_irqsave(&frame_lock);
                g_r3_write_frozen = 0;
                spin_unlock_irqrestore(&frame_lock, rf);
            }
            ks_zero(g_ks_req_buf, 56); ks_mutex_unlock(); return AOS_EAOSK_STALE;
        }
        /* Invoke extracted C8 leaf cap_aosk_fresh_admit (mode=1). */
        u8 c8_args[80];
        ks_zero(c8_args, sizeof c8_args);
        ks_wr_le64(c8_args + 0, 1ULL);
        ks_wr_le64(c8_args + 32, next_gen);
        ks_wr_le64(c8_args + 40, ks_le64(anchor + 64));
        ks_wr_le64(c8_args + 48, 1ULL);
        ks_wr_le64(c8_args + 56, 1ULL);
        ks_wr_le64(c8_args + 72, g_tpm_frozen ? 1ULL : 0ULL);
        if (cap_aosk_fresh_admit(c8_args, sizeof c8_args) != 1) {
            rf = spin_lock_irqsave(&frame_lock);
            g_r3_write_frozen = 0;
            spin_unlock_irqrestore(&frame_lock, rf);
            ks_zero(g_ks_req_buf, 56); ks_mutex_unlock(); return AOS_EAOSK_STALE;
        }
        /* Build authoritative candidate manifest (seq_gen + actual physical seq_lba) from retained g_cur_*
         * overlaid with every newly sealed bseq in g_tx_sealed_mask, persist sealed AOSKMAN1 sector to disk
         * at CAP_R3_MANIFEST_STAGED_SEC, and bind its exact SHA-256 into TPM_H_FRESH.pend_root! */
        u32 stage_lo = g_aosk_old_floor;
        u32 stage_hi = g_aosk_limit_wctr;
        if (stage_hi <= stage_lo || (stage_hi - stage_lo) > 64u) {
            (void)aosk_internal_abort_pending();
            ks_zero(g_ks_req_buf, 56); ks_mutex_unlock(); return AOS_EINVAL;
        }
        g_aosk_seal_open = 0;
        g_aosk_next_wctr = 0;
        g_aosk_limit_wctr = 0;
        for (u32 s = 0; s < 256u; s++) {
            if ((g_tx_sealed_mask[s >> 6] >> (s & 63u)) & 1ULL) {
                g_staged_seq_gen[s] = next_gen;
                g_staged_seq_lba[s] = g_tx_sealed_lba[s];
                g_staged_seq_wctr[s] = g_tx_sealed_wctr[s];
            } else {
                g_staged_seq_gen[s] = g_cur_seq_gen[s];
                g_staged_seq_lba[s] = g_cur_seq_lba[s];
                g_staged_seq_wctr[s] = g_cur_seq_wctr[s];
            }
        }
        g_staged_mirror_lba = mirror_lba;
        u8 manifest_root[32];
        /* Write ONLY the inactive A/B manifest slot for next_gen (NEVER overwriting cur_gen's slot!). */
        if (!aosk_persist_manifest_sector(aosk_manifest_disk_sec(next_gen), next_gen, mirror_lba,
                                          g_staged_seq_gen, g_staged_seq_lba, g_staged_seq_wctr, stage_hi - 1u, manifest_root)) {
            (void)aosk_internal_abort_pending();
            ks_zero(g_ks_req_buf, 56); ks_mutex_unlock(); return AOS_ETPM_FAULT;
        }
        rf = spin_lock_irqsave(&frame_lock);
        aosk_rebuild_bitmap_from_manifest(g_staged_seq_gen, g_staged_seq_lba, mirror_lba, g_r3_staged_bitmap);
        spin_unlock_irqrestore(&frame_lock, rf);
        u8 next[112];
        ks_cpy(next, anchor, 112);
        ks_wr_le64(next + 56, AOSK_PEND_STAGED);
        ks_cpy(next + 72, manifest_root, 32);
        if (ktpm_fresh_write(next) != 0) {
            g_tpm_frozen = 1; if (rdx_out) *rdx_out = BOOT_ERR_INDET;
            ks_zero(g_ks_req_buf, 56); ks_mutex_unlock(); return AOS_ETPM_FAULT;
        }
        ks_zero(g_ks_req_buf, 56);
        if (rdx_out) *rdx_out = BOOT_OK;
        ks_mutex_unlock();
        return 0;
    }

    if (op == KS_OP_AOSK_COMMIT) {
        if (buf_len < 16u || buf_va == 0) { ks_mutex_unlock(); return AOS_EINVAL; }
        if (cap_ks_op_admit(admit_args, sizeof admit_args) != 1) { ks_mutex_unlock(); return AOS_EPERM; }
        if (!ks_copy_in(caller_slot, g_ks_req_buf, buf_va, 16)) { ks_mutex_unlock(); return AOS_EFAULT; }
        u64 tok = ks_le64(g_ks_req_buf + 0);
        u64 next_gen = ks_le64(g_ks_req_buf + 8);
        if (tok == 0 || tok != g_aosk_tx_token || caller_dom != g_aosk_owner_dom ||
            caller_gen != g_aosk_owner_gen || next_gen != g_aosk_tx_gen) {
            ks_zero(g_ks_req_buf, 16); ks_mutex_unlock(); return AOS_EAOSK_STALE;
        }
        u8 anchor[112];
        if (ktpm_fresh_read(anchor) != 0 || !aosk_anchor_wellformed(anchor) ||
            ks_le64(anchor + 56) != AOSK_PEND_STAGED || ks_le64(anchor + 64) != next_gen) {
            ks_zero(g_ks_req_buf, 16); ks_mutex_unlock(); return AOS_EAOSK_STALE;
        }
        u8 next[112];
        ks_zero(next, 112);
        next[0] = 1u;
        ks_wr_le64(next + 8, next_gen);
        ks_cpy(next + 16, anchor + 72, 32);
        ks_wr_le64(next + 48, ks_le64(anchor + 104));
        /* Alternating A/B manifest slot for next_gen is ALREADY durable on disk from STAGE_ROOT!
         * Simply advance TPM_H_FRESH atomically (zero overwrite of old cur slot -> crash-safe at every cut!). */
        if (ktpm_fresh_write(next) != 0) {
            g_tpm_frozen = 1; if (rdx_out) *rdx_out = BOOT_ERR_INDET;
            ks_zero(g_ks_req_buf, 16); ks_mutex_unlock(); return AOS_ETPM_FAULT;
        }
        ks_cpy(g_aosk_cur_anchor, next, 112);
        ks_cpy(g_cur_seq_gen, g_staged_seq_gen, sizeof g_cur_seq_gen);
        ks_cpy(g_cur_seq_lba, g_staged_seq_lba, sizeof g_cur_seq_lba);
        ks_cpy(g_cur_seq_wctr, g_staged_seq_wctr, sizeof g_cur_seq_wctr);
        g_cur_mirror_lba = g_staged_mirror_lba;
        ks_zero(g_staged_seq_gen, sizeof g_staged_seq_gen);
        ks_zero(g_staged_seq_lba, sizeof g_staged_seq_lba);
        ks_zero(g_tx_sealed_lba, sizeof g_tx_sealed_lba);
        /* M2: Atomically replace g_r3_live_bitmap with g_r3_staged_bitmap and clear staging. */
        u64 rf = spin_lock_irqsave(&frame_lock);
        for (int bi = 0; bi < 4; bi++) {
            g_r3_live_bitmap[bi] = g_r3_staged_bitmap[bi];
            g_r3_staged_bitmap[bi] = 0ULL;
            g_tx_sealed_mask[bi] = 0ULL;
            g_tx_alloc_bitmap[bi] = 0ULL;
        }
        g_r3_write_frozen = 0;
        spin_unlock_irqrestore(&frame_lock, rf);
        g_aosk_tx_token = 0;
        g_aosk_owner_gen = 0;
        ks_zero(g_ks_req_buf, 16);
        if (rdx_out) *rdx_out = BOOT_OK;
        ks_mutex_unlock();
        return 0;
    }

    if (op == KS_OP_AOSK_ABORT) {
        if (buf_len < 16u || buf_va == 0) { ks_mutex_unlock(); return AOS_EINVAL; }
        if (cap_ks_op_admit(admit_args, sizeof admit_args) != 1) { ks_mutex_unlock(); return AOS_EPERM; }
        if (!ks_copy_in(caller_slot, g_ks_req_buf, buf_va, 16)) { ks_mutex_unlock(); return AOS_EFAULT; }
        u64 tok = ks_le64(g_ks_req_buf + 0);
        if (tok == 0 || tok != g_aosk_tx_token || caller_dom != g_aosk_owner_dom ||
            caller_gen != g_aosk_owner_gen) {
            ks_zero(g_ks_req_buf, 16); ks_mutex_unlock(); return AOS_EAOSK_STALE;
        }
        i64 rc = aosk_internal_abort_pending();
        ks_zero(g_ks_req_buf, 16);
        if (rdx_out) *rdx_out = (rc == 0) ? BOOT_OK : BOOT_ERR_INDET;
        ks_mutex_unlock();
        return rc;
    }

    ks_mutex_unlock();
    return AOS_EINVAL;
}

#ifdef CAPSTONE_W1_TESTS
static void ks_print_dec(u64 v) {
    char buf[24];
    int n = 0;
    if (v == 0) { print("0"); return; }
    while (v > 0 && n < 23) { buf[n++] = (char)('0' + (v % 10ULL)); v /= 10ULL; }
    for (int i = 0; i < n / 2; i++) { char t = buf[i]; buf[i] = buf[n - 1 - i]; buf[n - 1 - i] = t; }
    buf[n] = 0;
    print(buf);
}

static void ks_test_halt(int pass, const char *tag) {
    print(pass ? "CAPSTONE_V21_TEST PASS " : "CAPSTONE_V21_TEST FAIL ");
    print(tag);
    print("\n");
    __asm__ volatile("outw %0, %1" :: "a"((u16)0x2000), "Nd"((u16)G_SHUTDOWN_PORT));
    for (;;) __asm__ volatile("hlt");
}

void kkeystore_run_v21_test(u64 test_mode, u64 rel_svn) {
    kkeystore_init_root(rel_svn);
    u64 root_cap = ((u64)1u << 32) | 0u;
    u64 rdx = 0;

    /* Mint reusable REGION3 cap for files (dom=3) with all 9 R3 ops. */
    u8 mint_buf[32];
    ks_zero(mint_buf, 32);
    ks_wr_le32(mint_buf + 0, 3u);
    ks_wr_le32(mint_buf + 4, KS_OP_MASK_R3);
    ks_wr_le32(mint_buf + 8, 0u);
    ks_cpy(mint_buf + 16, STORE_REGION3, 16);
    if (kkeystore_syscall(ST_ND, 2u, 1ULL, root_cap, KS_OP_CAP_MINT, 0, 0, (u64)mint_buf, 32, &rdx) != 0)
        ks_test_halt(0, "mint_files_cap");
    u64 files_cap = ks_le64(mint_buf);

    if (test_mode == 100u) {
        /* RFC 8452 Appendix C.2 AES-256-GCM-SIV KAT #1 (empty AAD, 8-byte PT). */
        static const u8 k[32] = {
            0x01,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,
            0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00
        };
        static const u8 n[12] = { 0x03,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00 };
        static const u8 pt[8] = { 0x01,0x00,0x00,0x00,0x00,0x00,0x00,0x00 };
        static const u8 exp_ct[8] = { 0xc2,0xef,0x32,0x8e,0x5c,0x71,0xc8,0x3b };
        static const u8 exp_tag[16] = {
            0x84,0x31,0x22,0x13,0x0f,0x73,0x64,0xb7,0x61,0xe0,0xb9,0x74,0x27,0xe3,0xdf,0x28
        };
        u8 ct[8], tag[16], dec[8];
        cap_aes256_gcm_siv_seal(k, n, NULL, 0, pt, 8, ct, tag);
        if (!ks_ct_eq(ct, exp_ct, 8) || !ks_ct_eq(tag, exp_tag, 16))
            ks_test_halt(0, "rfc8452_kat_seal");
        if (cap_aes256_gcm_siv_open(k, n, NULL, 0, ct, 8, tag, dec) != 0 || !ks_ct_eq(dec, pt, 8))
            ks_test_halt(0, "rfc8452_kat_open");
        /* Clean RECONCILE -> GENESIS -> RESERVE -> SEAL -> STAGE_ROOT -> COMMIT -> UNSEAL -> ATTACH_READ */
        u8 rec[56];
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_RECONCILE, 0, 0, (u64)rec, 56, &rdx) != 0 ||
            rdx != BOOT_OK || rec[52] != 0u)
            ks_test_halt(0, "w2_pre_reconcile");
        u8 gen_out[48];
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_GENESIS, 0, 0, (u64)gen_out, 48, &rdx) != 0 ||
            rdx != BOOT_OK || ks_le64(gen_out) != 1ULL)
            ks_test_halt(0, "w2_genesis");
        u8 res_buf[24];
        ks_wr_le64(res_buf + 0, 2ULL); ks_wr_le32(res_buf + 8, 2u); ks_wr_le32(res_buf + 12, 0u);
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_RESERVE, 0, 0, (u64)res_buf, 24, &rdx) != 0)
            ks_test_halt(0, "w2_reserve");
        u64 tok = ks_le64(res_buf);
        static u8 blk_buf[4096];
        ks_zero(blk_buf, 4096);
        ks_wr_le64(blk_buf + 0, tok); ks_wr_le32(blk_buf + 8, 1u);
        ks_wr_le32(blk_buf + 16, 12u);
        ks_cpy(blk_buf + 24, "export.log:1", 12);
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_SEAL_BLOCK, 0, 0, (u64)blk_buf, 4096, &rdx) != 0)
            ks_test_halt(0, "w2_seal");
        u8 stage_in[56];
        ks_zero(stage_in, 56);
        ks_wr_le64(stage_in + 0, tok); ks_wr_le64(stage_in + 8, 2ULL);
        aosk_compute_manifest_root(2ULL, blk_buf + 0x30, NULL, 0u, stage_in + 16);
        ks_wr_le32(stage_in + 48, 250u); /* free mirror LBA in [3..255] */
        /* M3: Unsealing future-generation block before COMMIT must fail AOS_EAOSK_STALE. */
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_UNSEAL_BLOCK, 0, 0, (u64)blk_buf, 4096, &rdx) != AOS_EAOSK_STALE)
            ks_test_halt(0, "w2_unseal_future_reject");
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_STAGE_ROOT, 0, 0, (u64)stage_in, 56, &rdx) != 0)
            ks_test_halt(0, "w2_stage");
        u8 com_in[16];
        ks_wr_le64(com_in + 0, tok); ks_wr_le64(com_in + 8, 2ULL);
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_COMMIT, 0, 0, (u64)com_in, 16, &rdx) != 0)
            ks_test_halt(0, "w2_commit");
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_UNSEAL_BLOCK, 0, 0, (u64)blk_buf, 4096, &rdx) != 0 ||
            !ks_ct_eq(blk_buf + 32, (const u8 *)"export.log:1", 12))
            ks_test_halt(0, "w2_unseal");
        u64 nv_before = g_tpm_nv_write_count;
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_ATTACH_READ, 0, 0, (u64)rec, 56, &rdx) != 0 ||
            g_tpm_nv_write_count != nv_before || ks_le64(rec) != 2ULL)
            ks_test_halt(0, "w2_attach_read");

        /* Opus R3 regressions:
         * (1) Bogus mirror_lba >= 256 rejected with AOS_EINVAL;
         * (2) Commit gen 3 sealing bseq=5 & gen 4 sealing bseq=6 + updated bseq=5 -> older retained bseq=1 & bseq=5 & bseq=6
         *     ALL stay write-protected, and superseded gen-3 bseq=5 ciphertext is rejected by UNSEAL (AOS_EAOSK_STALE);
         * (3) Simulated reboot RAM wipe (zeroing live bitmap & manifest) + RECONCILE rebuilds protection for bseq=5 & 6! */
        static u8 old_b5[4096], new_b5[4096], b6[4096];
        ks_wr_le64(res_buf + 0, 3ULL); ks_wr_le32(res_buf + 8, 2u); ks_wr_le32(res_buf + 12, 0u);
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_RESERVE, 0, 0, (u64)res_buf, 24, &rdx) != 0)
            ks_test_halt(0, "w2_r3_res3");
        u64 tok3 = ks_le64(res_buf);
        ks_zero(old_b5, 4096); ks_wr_le64(old_b5, tok3); ks_wr_le32(old_b5 + 8, 5u);
        ks_wr_le32(old_b5 + 16, 4u); ks_cpy(old_b5 + 24, "v3b5", 4);
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_SEAL_BLOCK, 0, 0, (u64)old_b5, 4096, &rdx) != 0)
            ks_test_halt(0, "w2_r3_seal3");
        ks_zero(stage_in, 56); ks_wr_le64(stage_in, tok3); ks_wr_le64(stage_in + 8, 3ULL);
        aosk_compute_manifest_root(3ULL, old_b5 + 0x30, NULL, 0u, stage_in + 16);
        ks_wr_le32(stage_in + 48, 300u); /* bogus mirror_lba >= 256 -> AOS_EINVAL */
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_STAGE_ROOT, 0, 0, (u64)stage_in, 56, &rdx) != AOS_EINVAL)
            ks_test_halt(0, "w2_r3_bogus_mirror_lba");
        ks_wr_le32(stage_in + 48, 1u); /* reserved genesis LBA < 3 -> AOS_EINVAL */
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_STAGE_ROOT, 0, 0, (u64)stage_in, 56, &rdx) != AOS_EINVAL)
            ks_test_halt(0, "w2_r3_reserved_mirror_lba");
        ks_wr_le32(stage_in + 48, g_tx_sealed_lba[5]); /* mirror colliding with newly sealed LBA -> AOS_EINVAL */
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_STAGE_ROOT, 0, 0, (u64)stage_in, 56, &rdx) != AOS_EINVAL)
            ks_test_halt(0, "w2_r3_sealed_mirror_lba");
        ks_wr_le32(stage_in + 48, 251u); /* free mirror LBA */
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_STAGE_ROOT, 0, 0, (u64)stage_in, 56, &rdx) != 0)
            ks_test_halt(0, "w2_r3_stage3");
        ks_wr_le64(com_in, tok3); ks_wr_le64(com_in + 8, 3ULL);
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_COMMIT, 0, 0, (u64)com_in, 16, &rdx) != 0)
            ks_test_halt(0, "w2_r3_commit3");

        /* Gen 4: write bseq=6 and overwrite bseq=5 -> retained bseq=1,5,6 protected; old_b5 unseal -> AOS_EAOSK_STALE! */
        ks_wr_le64(res_buf + 0, 4ULL); ks_wr_le32(res_buf + 8, 3u); ks_wr_le32(res_buf + 12, 0u);
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_RESERVE, 0, 0, (u64)res_buf, 24, &rdx) != 0)
            ks_test_halt(0, "w2_r3_res4");
        u64 tok4 = ks_le64(res_buf);
        ks_zero(b6, 4096); ks_wr_le64(b6, tok4); ks_wr_le32(b6 + 8, 6u);
        ks_wr_le32(b6 + 16, 4u); ks_cpy(b6 + 24, "v4b6", 4);
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_SEAL_BLOCK, 0, 0, (u64)b6, 4096, &rdx) != 0)
            ks_test_halt(0, "w2_r3_seal4_b6");
        ks_zero(new_b5, 4096); ks_wr_le64(new_b5, tok4); ks_wr_le32(new_b5 + 8, 5u);
        ks_wr_le32(new_b5 + 16, 4u); ks_cpy(new_b5 + 24, "v4b5", 4);
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_SEAL_BLOCK, 0, 0, (u64)new_b5, 4096, &rdx) != 0)
            ks_test_halt(0, "w2_r3_seal4_b5");
        ks_zero(stage_in, 56); ks_wr_le64(stage_in, tok4); ks_wr_le64(stage_in + 8, 4ULL);
        aosk_compute_manifest_root(4ULL, new_b5 + 0x30, NULL, 0u, stage_in + 16);
        ks_wr_le32(stage_in + 48, 252u);
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_STAGE_ROOT, 0, 0, (u64)stage_in, 56, &rdx) != 0)
            ks_test_halt(0, "w2_r3_stage4");
        ks_wr_le64(com_in, tok4); ks_wr_le64(com_in + 8, 4ULL);
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_COMMIT, 0, 0, (u64)com_in, 16, &rdx) != 0)
            ks_test_halt(0, "w2_r3_commit4");

        /* Retained gen-2 bseq=1, gen-4 bseq=6, and gen-4 bseq=5 MUST ALL have distinct protected physical LBAs! */
        u32 lba_b1 = g_cur_seq_lba[1];
        u32 lba_b5 = g_cur_seq_lba[5];
        u32 lba_b6 = g_cur_seq_lba[6];
        if (lba_b1 < 3u || lba_b5 < 3u || lba_b6 < 3u ||
            lba_b1 == lba_b5 || lba_b5 == lba_b6 || lba_b1 == lba_b6)
            ks_test_halt(0, "w2_r3_distinct_lbas");
        if (kkeystore_r3_write_admit(lba_b1) != 0 || kkeystore_r3_write_admit(lba_b5) != 0 || kkeystore_r3_write_admit(lba_b6) != 0)
            ks_test_halt(0, "w2_r3_retained_protected");
        /* Wrap collision check: hint colliding with live lba_b1 MUST allocate a different free LBA! */
        int non_col = aosk_alloc_free_lba(lba_b1 - 3u);
        if (non_col < 3 || (u32)non_col == lba_b1 || (u32)non_col == lba_b5 || (u32)non_col == lba_b6)
            ks_test_halt(0, "w2_r3_wrap_collision");
        g_tx_alloc_bitmap[non_col >> 6] &= ~(1ULL << (non_col & 63u));
        /* Stale gen-3 bseq=5 MUST fail UNSEAL with AOS_EAOSK_STALE while gen-4 new_b5 succeeds! */
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_UNSEAL_BLOCK, 0, 0, (u64)old_b5, 4096, &rdx) != AOS_EAOSK_STALE)
            ks_test_halt(0, "w2_r3_unseal_stale_seq");
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_UNSEAL_BLOCK, 0, 0, (u64)new_b5, 4096, &rdx) != 0 ||
            !ks_ct_eq(new_b5 + 32, (const u8 *)"v4b5", 4))
            ks_test_halt(0, "w2_r3_unseal_fresh_seq");
        /* Full RAM wipe -> RECONCILE MUST reload & SHA-256-verify manifest directly from persistent VirtIO-Blk disk! */
        ks_zero(g_r3_live_bitmap, sizeof g_r3_live_bitmap);
        ks_zero(g_r3_staged_bitmap, sizeof g_r3_staged_bitmap);
        ks_zero(g_cur_seq_gen, sizeof g_cur_seq_gen);
        ks_zero(g_cur_seq_lba, sizeof g_cur_seq_lba);
        ks_zero(g_staged_seq_gen, sizeof g_staged_seq_gen);
        ks_zero(g_staged_seq_lba, sizeof g_staged_seq_lba);
        g_cur_mirror_lba = 0u;
        g_r3_bitmap_ready = 0;
        /* R239: Before RECONCILE (bitmap_ready == 0), RESERVE and UNSEAL MUST fail AOS_EBUSY (no manifest wipe or rollback bypass)! */
        ks_wr_le64(res_buf + 0, 5ULL); ks_wr_le32(res_buf + 8, 2u); ks_wr_le32(res_buf + 12, 0u);
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_RESERVE, 0, 0, (u64)res_buf, 24, &rdx) != AOS_EBUSY)
            ks_test_halt(0, "w2_r239_reserve_before_reconcile");
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_UNSEAL_BLOCK, 0, 0, (u64)old_b5, 4096, &rdx) != AOS_EBUSY)
            ks_test_halt(0, "w2_r239_unseal_before_reconcile");
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_RECONCILE, 0, 0, (u64)rec, 56, &rdx) != 0 ||
            ks_le64(rec) != 4ULL)
            ks_test_halt(0, "w2_r3_reboot_reconcile");
        if (g_cur_seq_lba[1] != lba_b1 || g_cur_seq_lba[5] != lba_b5 || g_cur_seq_lba[6] != lba_b6)
            ks_test_halt(0, "w2_r3_reboot_lba_match");
        if (kkeystore_r3_write_admit(lba_b1) != 0 || kkeystore_r3_write_admit(lba_b5) != 0 || kkeystore_r3_write_admit(lba_b6) != 0)
            ks_test_halt(0, "w2_r3_reboot_protected");
        /* Stale gen-3 bseq=5 MUST STILL fail UNSEAL after full RAM wipe + disk RECONCILE! */
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_UNSEAL_BLOCK, 0, 0, (u64)old_b5, 4096, &rdx) != AOS_EAOSK_STALE)
            ks_test_halt(0, "w2_r3_reboot_unseal_stale");

        /* R239: Aborted/uncommitted block (bseq=9, g_cur_seq_gen[9]==0) MUST fail UNSEAL even after later commits! */
        ks_wr_le64(res_buf + 0, 5ULL); ks_wr_le32(res_buf + 8, 2u); ks_wr_le32(res_buf + 12, 0u);
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_RESERVE, 0, 0, (u64)res_buf, 24, &rdx) != 0)
            ks_test_halt(0, "w2_r239_res_ab");
        u64 tok_ab = ks_le64(res_buf);
        static u8 ab_b9[4096];
        ks_zero(ab_b9, 4096); ks_wr_le64(ab_b9, tok_ab); ks_wr_le32(ab_b9 + 8, 9u);
        ks_wr_le32(ab_b9 + 16, 4u); ks_cpy(ab_b9 + 24, "ab9!", 4);
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_SEAL_BLOCK, 0, 0, (u64)ab_b9, 4096, &rdx) != 0)
            ks_test_halt(0, "w2_r239_seal_ab9");
        /* R239: Duplicate bseq=9 in the same transaction MUST fail AOS_EINVAL! */
        static u8 dup_b9[4096];
        ks_zero(dup_b9, 4096); ks_wr_le64(dup_b9, tok_ab); ks_wr_le32(dup_b9 + 8, 9u);
        ks_wr_le32(dup_b9 + 16, 4u); ks_cpy(dup_b9 + 24, "dup9", 4);
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_SEAL_BLOCK, 0, 0, (u64)dup_b9, 4096, &rdx) != AOS_EINVAL)
            ks_test_halt(0, "w2_r239_dup_bseq_reject");
        u8 ab_in_r239[16]; ks_wr_le64(ab_in_r239, tok_ab); ks_wr_le64(ab_in_r239 + 8, 5ULL);
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_ABORT, 0, 0, (u64)ab_in_r239, 16, &rdx) != 0)
            ks_test_halt(0, "w2_r239_abort_ab9");

        /* Crash-in-PEND_STAGED recovery test: STAGE_ROOT gen 5 (no COMMIT), wipe RAM, RECONCILE promotes gen 5! */
        ks_wr_le64(res_buf + 0, 5ULL); ks_wr_le32(res_buf + 8, 2u); ks_wr_le32(res_buf + 12, 0u);
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_RESERVE, 0, 0, (u64)res_buf, 24, &rdx) != 0)
            ks_test_halt(0, "w2_r3_res5");
        u64 tok5 = ks_le64(res_buf);
        static u8 b7[4096];
        ks_zero(b7, 4096); ks_wr_le64(b7, tok5); ks_wr_le32(b7 + 8, 7u);
        ks_wr_le32(b7 + 16, 4u); ks_cpy(b7 + 24, "v5b7", 4);
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_SEAL_BLOCK, 0, 0, (u64)b7, 4096, &rdx) != 0)
            ks_test_halt(0, "w2_r3_seal5");
        u32 lba_b7 = g_tx_sealed_lba[7];
        /* R426: also seal bseq=0 as the LAST window slot (wctr == stage_hi - 1, the manifest's own write counter),
         * so the on-disk manifest UNSEAL check below really pins the AOSK_MANIFEST_BSEQ domain separation. */
        static u8 b0g5[4096];
        ks_zero(b0g5, 4096); ks_wr_le64(b0g5, tok5); ks_wr_le32(b0g5 + 8, 0u);
        ks_wr_le32(b0g5 + 16, 4u); ks_cpy(b0g5 + 24, "v5b0", 4);
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_SEAL_BLOCK, 0, 0, (u64)b0g5, 4096, &rdx) != 0)
            ks_test_halt(0, "w2_r426_seal5_b0");
        ks_zero(stage_in, 56); ks_wr_le64(stage_in, tok5); ks_wr_le64(stage_in + 8, 5ULL);
        aosk_compute_manifest_root(5ULL, b7 + 0x30, NULL, 0u, stage_in + 16);
        ks_wr_le32(stage_in + 48, 253u);
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_STAGE_ROOT, 0, 0, (u64)stage_in, 56, &rdx) != 0)
            ks_test_halt(0, "w2_r3_stage5");
        /* R239: Repeated STAGE_ROOT while PEND_STAGED MUST fail AOS_EAOSK_STALE AND keep g_r3_write_frozen==1! */
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_STAGE_ROOT, 0, 0, (u64)stage_in, 56, &rdx) != AOS_EAOSK_STALE ||
            !g_r3_write_frozen || kkeystore_r3_write_admit(200u) != 0)
            ks_test_halt(0, "w2_r239_repeat_stage_unfreeze");
        /* Simulate crash before COMMIT: wipe ALL RAM state including token & bitmaps, then RECONCILE! */
        ks_zero(g_r3_live_bitmap, sizeof g_r3_live_bitmap);
        ks_zero(g_r3_staged_bitmap, sizeof g_r3_staged_bitmap);
        ks_zero(g_cur_seq_gen, sizeof g_cur_seq_gen);
        ks_zero(g_cur_seq_lba, sizeof g_cur_seq_lba);
        ks_zero(g_staged_seq_gen, sizeof g_staged_seq_gen);
        ks_zero(g_staged_seq_lba, sizeof g_staged_seq_lba);
        g_aosk_tx_token = 0; g_r3_write_frozen = 0; g_r3_bitmap_ready = 0;
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_RECONCILE, 0, 0, (u64)rec, 56, &rdx) != 0 ||
            rdx != BOOT_COMMITTED_REPAIR || ks_le64(rec) != 5ULL)
            ks_test_halt(0, "w2_r3_staged_crash_promote");
        if (g_cur_seq_lba[7] != lba_b7 || kkeystore_r3_write_admit(lba_b7) != 0 || kkeystore_r3_write_admit(lba_b5) != 0)
            ks_test_halt(0, "w2_r3_staged_promote_protected");
        /* R239: Aborted gen-5 bseq=9 MUST fail UNSEAL even now that cur_gen == 5! */
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_UNSEAL_BLOCK, 0, 0, (u64)ab_b9, 4096, &rdx) != AOS_EAOSK_STALE)
            ks_test_halt(0, "w2_r239_unseal_aborted_bseq");
        /* R239: On-disk manifest sector fed to UNSEAL_BLOCK MUST fail AOS_EAOSK_STALE (domain-separated bseq)! */
        static u8 man_sec[4096];
        if (blk_kernel_rw4k_timeout(aosk_manifest_disk_sec(5ULL), man_sec, 0, 500) != 0)
            ks_test_halt(0, "w2_r239_man_read");
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_UNSEAL_BLOCK, 0, 0, (u64)man_sec, 4096, &rdx) != AOS_EAOSK_STALE)
            ks_test_halt(0, "w2_r239_unseal_manifest_sector");

        /* R426: an ABORTED gen-6 bseq=9 ciphertext MUST fail UNSEAL even after a later gen-6 tx commits bseq=9
         * (the committed write counter is bound per bseq in the AOSKMAN1 manifest and survives RECONCILE). */
        {
            static u8 c1[4096], c2[4096];
            u8 abin6[16], st6[56], cm6[16];
            ks_wr_le64(res_buf + 0, 6ULL); ks_wr_le32(res_buf + 8, 2u); ks_wr_le32(res_buf + 12, 0u);
            if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_RESERVE, 0, 0, (u64)res_buf, 24, &rdx) != 0)
                ks_test_halt(0, "w2_r426_res6a");
            u64 tok6a = ks_le64(res_buf);
            ks_zero(c1, 4096); ks_wr_le64(c1, tok6a); ks_wr_le32(c1 + 8, 9u);
            ks_wr_le32(c1 + 16, 4u); ks_cpy(c1 + 24, "OLD!", 4);
            if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_SEAL_BLOCK, 0, 0, (u64)c1, 4096, &rdx) != 0)
                ks_test_halt(0, "w2_r426_seal6a");
            ks_wr_le64(abin6, tok6a); ks_wr_le64(abin6 + 8, 6ULL);
            if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_ABORT, 0, 0, (u64)abin6, 16, &rdx) != 0)
                ks_test_halt(0, "w2_r426_abort6a");
            ks_wr_le64(res_buf + 0, 6ULL); ks_wr_le32(res_buf + 8, 2u); ks_wr_le32(res_buf + 12, 0u);
            if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_RESERVE, 0, 0, (u64)res_buf, 24, &rdx) != 0)
                ks_test_halt(0, "w2_r426_res6b");
            u64 tok6b = ks_le64(res_buf);
            ks_zero(c2, 4096); ks_wr_le64(c2, tok6b); ks_wr_le32(c2 + 8, 9u);
            ks_wr_le32(c2 + 16, 4u); ks_cpy(c2 + 24, "NEW!", 4);
            if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_SEAL_BLOCK, 0, 0, (u64)c2, 4096, &rdx) != 0)
                ks_test_halt(0, "w2_r426_seal6b");
            ks_zero(st6, 56); ks_wr_le64(st6, tok6b); ks_wr_le64(st6 + 8, 6ULL);
            aosk_compute_manifest_root(6ULL, c2 + 0x30, NULL, 0u, st6 + 16);
            ks_wr_le32(st6 + 48, 250u);
            if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_STAGE_ROOT, 0, 0, (u64)st6, 56, &rdx) != 0)
                ks_test_halt(0, "w2_r426_stage6");
            ks_wr_le64(cm6, tok6b); ks_wr_le64(cm6 + 8, 6ULL);
            if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_COMMIT, 0, 0, (u64)cm6, 16, &rdx) != 0)
                ks_test_halt(0, "w2_r426_commit6");
            static u8 c1b[4096];
            ks_cpy(c1b, c1, 4096);
            if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_UNSEAL_BLOCK, 0, 0, (u64)c1, 4096, &rdx) != AOS_EAOSK_STALE)
                ks_test_halt(0, "w2_r426_unseal_aborted_same_gen");
            /* Same verdicts after a full RAM wipe + RECONCILE (seq_wctr reloaded from the authenticated manifest). */
            ks_zero(g_cur_seq_gen, sizeof g_cur_seq_gen); ks_zero(g_cur_seq_lba, sizeof g_cur_seq_lba);
            ks_zero(g_cur_seq_wctr, sizeof g_cur_seq_wctr); g_r3_bitmap_ready = 0;
            if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_RECONCILE, 0, 0, (u64)rec, 56, &rdx) != 0 || ks_le64(rec) != 6ULL)
                ks_test_halt(0, "w2_r426_reconcile6");
            if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_UNSEAL_BLOCK, 0, 0, (u64)c1b, 4096, &rdx) != AOS_EAOSK_STALE)
                ks_test_halt(0, "w2_r426_unseal_aborted_after_reconcile");
            if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_UNSEAL_BLOCK, 0, 0, (u64)c2, 4096, &rdx) != 0 ||
                !ks_ct_eq(c2 + 32, (const u8 *)"NEW!", 4))
                ks_test_halt(0, "w2_r426_unseal_committed_after_reconcile");
        }

        /* Tampered on-disk manifest sector MUST fail closed (AOS_EAOSK_STALE, bitmap_ready=0, writes frozen)! */
        static u8 tam_sec[4096];
        if (blk_kernel_rw4k_timeout(aosk_manifest_disk_sec(6ULL), tam_sec, 0, 500) != 0)
            ks_test_halt(0, "w2_r3_tamper_read");
        tam_sec[100] ^= 0xffu;
        if (blk_kernel_rw4k_timeout(aosk_manifest_disk_sec(6ULL), tam_sec, 1, 500) != 0)
            ks_test_halt(0, "w2_r3_tamper_write");
        g_r3_bitmap_ready = 0;
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_RECONCILE, 0, 0, (u64)rec, 56, &rdx) != AOS_EAOSK_STALE ||
            g_r3_bitmap_ready != 0 || !g_r3_write_frozen)
            ks_test_halt(0, "w2_r3_tamper_fail_closed");
        ks_test_halt(1, "w2_aead_and_cow_lifecycle");
    }

    if (test_mode == 101u) {
        /* NEG-10b: live RECONCILE rejected AOS_EBUSY, post-stage/post-abort SEAL rejected,
         * ATTACH_READ rejected during tx & after revoke, files respawn cleanup. */
        u8 gen_out[48];
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_GENESIS, 0, 0, (u64)gen_out, 48, &rdx) != 0)
            ks_test_halt(0, "neg10b_genesis");
        u8 rec[56];
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_RECONCILE, 0, 0, (u64)rec, 56, &rdx) != AOS_EBUSY)
            ks_test_halt(0, "neg10b_reconcile_live_busy");
        u8 res_buf[24];
        ks_wr_le64(res_buf + 0, 2ULL); ks_wr_le32(res_buf + 8, 2u); ks_wr_le32(res_buf + 12, 0u);
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_RESERVE, 0, 0, (u64)res_buf, 24, &rdx) != 0)
            ks_test_halt(0, "neg10b_reserve");
        u64 tok = ks_le64(res_buf);
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_ATTACH_READ, 0, 0, (u64)rec, 56, &rdx) != AOS_EBUSY)
            ks_test_halt(0, "neg10b_attach_busy");
        u8 ab_in[16]; ks_wr_le64(ab_in, tok); ks_wr_le64(ab_in + 8, 2ULL);
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_ABORT, 0, 0, (u64)ab_in, 16, &rdx) != 0)
            ks_test_halt(0, "neg10b_abort");
        static u8 blk_buf[4096];
        ks_zero(blk_buf, 4096); ks_wr_le64(blk_buf, tok);
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_SEAL_BLOCK, 0, 0, (u64)blk_buf, 4096, &rdx) != AOS_EAOSK_STALE)
            ks_test_halt(0, "neg10b_post_abort_seal");
        /* Revoke files_cap and verify ATTACH_READ fails with AOS_EREVOKED. */
        u8 rev_in[8]; ks_wr_le64(rev_in, files_cap);
        if (kkeystore_syscall(ST_ND, 2u, 1ULL, root_cap, KS_OP_CAP_REVOKE, 0, 0, (u64)rev_in, 8, &rdx) != 0)
            ks_test_halt(0, "neg10b_revoke");
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_ATTACH_READ, 0, 0, (u64)rec, 56, &rdx) != AOS_EREVOKED)
            ks_test_halt(0, "neg10b_attach_revoked");
        /* R239: Re-mint into same slot and verify stale files_cap epoch CANNOT ABA-revoke the new live cap! */
        ks_zero(mint_buf, 32);
        ks_wr_le32(mint_buf + 0, 3u); ks_wr_le32(mint_buf + 4, KS_OP_MASK_R3);
        ks_wr_le32(mint_buf + 8, 0u); ks_cpy(mint_buf + 16, STORE_REGION3, 16);
        if (kkeystore_syscall(ST_ND, 2u, 1ULL, root_cap, KS_OP_CAP_MINT, 0, 0, (u64)mint_buf, 32, &rdx) != 0)
            ks_test_halt(0, "neg10b_remint");
        u64 files_cap2 = ks_le64(mint_buf);
        ks_wr_le64(rev_in, files_cap); /* stale epoch for same slot! */
        if (kkeystore_syscall(ST_ND, 2u, 1ULL, root_cap, KS_OP_CAP_REVOKE, 0, 0, (u64)rev_in, 8, &rdx) == 0)
            ks_test_halt(0, "neg10b_r239_aba_revoke_stale");
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap2, KS_OP_AOSK_ATTACH_READ, 0, 0, (u64)rec, 56, &rdx) != 0)
            ks_test_halt(0, "neg10b_r239_new_cap_alive");
        /* Simulate files Cut-2 respawn: clears g_r3_bitmap_ready so RECONCILE succeeds. */
        kkeystore_on_dom_cut2(3u, 1u);
        if (g_r3_bitmap_ready != 0) ks_test_halt(0, "neg10b_cut2_clear");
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
        /* CAP-B4: isolated equal-work component timings (3 warmup + 15 timed iters). */
        u8 ctr_out[8];
        u64 t0 = 0, t1 = 0, sum_ctr = 0, sum_seal = 0, sum_fresh = 0;
        for (int i = 0; i < 18; i++) {
            t0 = uk_rdtsc();
            kkeystore_syscall(ST_ND, 2u, 1ULL, root_cap, KS_OP_COUNTER_READ, 0, 0, (u64)ctr_out, 8, &rdx);
            t1 = uk_rdtsc();
            if (i >= 3) sum_ctr += (t1 - t0);
        }
        static u8 pt4k[4032], sec4k[4096];
        ks_zero(pt4k, sizeof pt4k);
        for (int i = 0; i < 18; i++) {
            t0 = uk_rdtsc();
            aosk_seal_sector(g_aosk_r3_key, STORE_REGION3, 1ULL, 1ULL, (u32)i, (u32)i, 0u, 4032u, pt4k, sec4k);
            t1 = uk_rdtsc();
            if (i >= 3) sum_seal += (t1 - t0);
        }
        u8 anc[112];
        ktpm_fresh_read(anc);
        for (int i = 0; i < 18; i++) {
            t0 = uk_rdtsc();
            ktpm_fresh_write(anc);
            t1 = uk_rdtsc();
            if (i >= 3) sum_fresh += (t1 - t0);
        }
        print("CAP_B4_CYCLES ctr_read="); ks_print_dec(sum_ctr / 15ULL);
        print(" seal_4k="); ks_print_dec(sum_seal / 15ULL);
        print(" fresh_commit="); ks_print_dec(sum_fresh / 15ULL);
        print("\n");
        ks_test_halt(1, "cap_b4_bench");
    }
}
#endif
