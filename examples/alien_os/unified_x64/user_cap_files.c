/* AlienOS Capstone Wave-1 Ring-3 AlienFS Service (dom_id = 3).
 * Reads Region-3 AOSB superblock & replays ALL AOSLOG1 records via blk_drv (40), verifying magic +
 * Castagnoli CRC32C on every record and rebuilding Space 3 state directly from disk.
 * Calls SYS_SVC_READY(dep_obs, store_gen) and serves OP_FS_STAT, OP_FS_READ, and OP_FS_CREATE
 * (OP_FS_WRITE and OP_FS_LIST return CAP_ERR_NOSYS in Wave 1).
 * Persists Space 3 objects as canonical AOSLOG1 1:BLOB + 2:COMMIT + 0:PAD + dual-mirror AOSB superblocks
 * using Deviation D1 TWO-PHASE erase (0x00+flush -> 0xFF+flush -> program+flush -> readback verify) on
 * every updated 4 KiB block, with atomic post-readback state commit and sticky g_store_halted fault containment. */
#include "user_cap_rt.h"

#define R3_BASE_LBA 1026u
#define R3_TOTAL_BYTES 4194304ull /* 4 MiB Region 3 */
#define MAX_OBJS 24u

struct fs_obj {
    int used;
    u64 space_id;
    u64 obj_id;
    u64 obj_ver;
    u64 size;
    u32 conf_cls;
    u32 allowed_sinks;
    u32 obj_meta_epoch;
    u8 cid[32];
    u16 label_len;
    char label[64];
    u16 data_len;
    u8 data[1536];
};

struct replay_blob {
    int used;
    u8 cid[32];
    u16 data_len;
    u8 data[1536];
};

static struct fs_obj g_objs[MAX_OBJS];
static struct replay_blob g_rblobs[MAX_OBJS];
static u64 g_sb_seq, g_durable_seq, g_ckpt_seq, g_log_start, g_ring_cap, g_ring_head, g_ring_tail;
static u32 g_sb_flags, g_erase_blk, g_key_epoch, g_max_rec_payload, g_prog_unit;
static u8 g_store_uuid[16];
static u32 g_sb_slot0, g_sb_slot1;
static u64 g_sp_gen[4], g_sp_next_oid[4] = {1, 1, 1, 1}, g_sp3_obj_count = 0;
static u8 g_sp_root[4][32];
#define g_sp3_gen (g_sp_gen[3])
#define g_sp3_next_oid (g_sp_next_oid[3])
#define g_sp3_root (g_sp_root[3])
static int g_store_halted = 0;
static u8 g_blk_buf[4096], g_blk_rb[4096], g_log_stage[8192];
static u32 g_cache_blk = 0xffffffffu;
static u8 g_cache_buf[4096];

/* V2.1 TPM / AOSKBLK1 encrypted Region-3 CoW state (active iff CAP_KEYSTORE is present). */
#define KS_BUF_VA (U_HEAP + 16384ull)
static int g_tpm_mode = 0;
static u64 g_files_ks_cap = 0;
static u64 g_aosk_cur_gen = 0;
static u32 g_aosk_next_bseq = 1u;
static u32 g_aosk_obj_bseq[MAX_OBJS];
static u32 g_aosk_obj_lba[MAX_OBJS];
static u64 g_aosk_obj_bgen[MAX_OBJS];
static u32 g_aosk_obj_wctr[MAX_OBJS];
static u8  g_aosk_obj_tag[MAX_OBJS][16];
static int g_v1_saw_aosk = 0;

/* ---- Freestanding Castagnoli CRC32C (streaming + one-shot) ---- */
static u32 fs_crc32c_step(u32 crc, const u8 *buf, size_t len) {
    for (size_t i = 0; i < len; ++i) {
        crc ^= buf[i];
        for (int b = 0; b < 8; ++b) crc = (crc >> 1) ^ (0x82f63b78u & (0u - (crc & 1u)));
    }
    return crc;
}

static u32 fs_crc32c(const u8 *buf, size_t len) { return fs_crc32c_step(0xffffffffu, buf, len) ^ 0xffffffffu; }

/* ---- Freestanding FIPS 180-4 SHA-256 ---- */
static const u32 SHA256_K[64] = {
    0x428a2f98u, 0x71374491u, 0xb5c0fbcfu, 0xe9b5dba5u, 0x3956c25bu, 0x59f111f1u, 0x923f82a4u, 0xab1c5ed5u,
    0xd807aa98u, 0x12835b01u, 0x243185beu, 0x550c7dc3u, 0x72be5d74u, 0x80deb1feu, 0x9bdc06a7u, 0xc19bf174u,
    0xe49b69c1u, 0xefbe4786u, 0x0fc19dc6u, 0x240ca1ccu, 0x2de92c6fu, 0x4a7484aau, 0x5cb0a9dcu, 0x76f988dau,
    0x983e5152u, 0xa831c66du, 0xb00327c8u, 0xbf597fc7u, 0xc6e00bf3u, 0xd5a79147u, 0x06ca6351u, 0x14292967u,
    0x27b70a85u, 0x2e1b2138u, 0x4d2c6dfcu, 0x53380d13u, 0x650a7354u, 0x766a0abbu, 0x81c2c92eu, 0x92722c85u,
    0xa2bfe8a1u, 0xa81a664bu, 0xc24b8b70u, 0xc76c51a3u, 0xd192e819u, 0xd6990624u, 0xf40e3585u, 0x106aa070u,
    0x19a4c116u, 0x1e376c08u, 0x2748774cu, 0x34b0bcb5u, 0x391c0cb3u, 0x4ed8aa4au, 0x5b9cca4fu, 0x682e6ff3u,
    0x748f82eeu, 0x78a5636fu, 0x84c87814u, 0x8cc70208u, 0x90befffau, 0xa4506cebu, 0xbef9a3f7u, 0xc67178f2u};

static inline u32 rotr32(u32 x, u32 n) { return (x >> n) | (x << (32u - n)); }

static void sha256_compress(u32 h[8], const u8 blk[64]) {
    u32 w[64];
    for (int i = 0; i < 16; ++i)
        w[i] = ((u32)blk[i * 4] << 24) | ((u32)blk[i * 4 + 1] << 16) | ((u32)blk[i * 4 + 2] << 8) | blk[i * 4 + 3];
    for (int i = 16; i < 64; ++i) {
        u32 s0 = rotr32(w[i - 15], 7) ^ rotr32(w[i - 15], 18) ^ (w[i - 15] >> 3);
        u32 s1 = rotr32(w[i - 2], 17) ^ rotr32(w[i - 2], 19) ^ (w[i - 2] >> 10);
        w[i] = w[i - 16] + s0 + w[i - 7] + s1;
    }
    u32 a = h[0], b = h[1], c = h[2], d = h[3], e = h[4], f = h[5], g = h[6], hh = h[7];
    for (int i = 0; i < 64; ++i) {
        u32 S1 = rotr32(e, 6) ^ rotr32(e, 11) ^ rotr32(e, 25);
        u32 ch = (e & f) ^ ((~e) & g);
        u32 t1 = hh + S1 + ch + SHA256_K[i] + w[i];
        u32 S0 = rotr32(a, 2) ^ rotr32(a, 13) ^ rotr32(a, 22);
        u32 maj = (a & b) ^ (a & c) ^ (b & c);
        u32 t2 = S0 + maj;
        hh = g;
        g = f;
        f = e;
        e = d + t1;
        d = c;
        c = b;
        b = a;
        a = t1 + t2;
    }
    h[0] += a;
    h[1] += b;
    h[2] += c;
    h[3] += d;
    h[4] += e;
    h[5] += f;
    h[6] += g;
    h[7] += hh;
}

static void fs_sha256(const u8 *msg, size_t len, u8 out[32]) {
    u32 h[8] = {0x6a09e667u, 0xbb67ae85u, 0x3c6ef372u, 0xa54ff53au, 0x510e527fu, 0x9b05688cu, 0x1f83d9abu, 0x5be0cd19u};
    u8 blk[64];
    size_t pos = 0;
    while (pos + 64 <= len) {
        sha256_compress(h, msg + pos);
        pos += 64;
    }
    size_t rem = len - pos;
    u_memset(blk, 0, 64);
    u_memcpy(blk, msg + pos, rem);
    blk[rem] = 0x80;
    if (rem >= 56) {
        sha256_compress(h, blk);
        u_memset(blk, 0, 64);
    }
    u64 bits = (u64)len * 8ull;
    for (int i = 0; i < 8; ++i) blk[56 + i] = (u8)((bits >> (56 - i * 8)) & 0xffu);
    sha256_compress(h, blk);
    for (int i = 0; i < 8; ++i) {
        out[i * 4] = (u8)(h[i] >> 24);
        out[i * 4 + 1] = (u8)((h[i] >> 16) & 0xffu);
        out[i * 4 + 2] = (u8)((h[i] >> 8) & 0xffu);
        out[i * 4 + 3] = (u8)(h[i] & 0xffu);
    }
}

static void aosb1_leaf_cid(const u8 *data, size_t len, u8 out[32]) {
    static u8 tmp[14 + 1536];
    tmp[0] = 'A';
    tmp[1] = 'O';
    tmp[2] = 'S';
    tmp[3] = 'B';
    tmp[4] = '1';
    tmp[5] = 0;
    u_p64(tmp, 6, (u64)len);
    u_memcpy(tmp + 14, data, len);
    fs_sha256(tmp, 14 + len, out);
}

static void empty_trie_cid(u8 out[32]) {
    static const u8 p[6] = {'A', 'O', 'S', 'E', '1', 3};
    fs_sha256(p, 6, out);
}

static void space_root_cid(u64 sid, u64 sgen, const u8 prev[32], const u8 ents[32], const u8 fencs[32], u8 out[32]) {
    u8 b[118];
    b[0] = 'A';
    b[1] = 'O';
    b[2] = 'S';
    b[3] = 'R';
    b[4] = '1';
    b[5] = 2;
    u_p64(b, 6, sid);
    u_p64(b, 14, sgen);
    u_memcpy(b + 22, prev, 32);
    u_memcpy(b + 54, ents, 32);
    u_memcpy(b + 86, fencs, 32);
    fs_sha256(b, 118, out);
}

/* ---- Block IPC helpers to blk_drv (40) with exact reply_tok + src_dom correlation ---- */
static i64 blk_wait_reply(u64 tok, u64 *out_pva) {
    if (out_pva) *out_pva = 0;
    for (;;) {
        u64 rdx = 0, pva = 0, sgen = 0, rtok = 0;
        i64 rep = cap_sys_recv(1, &rdx, &pva, &sgen, &rtok);
        if (rep < 0) continue;
        u32 src_dom = (u32)(rdx >> 32);
        if (rtok == tok && src_dom == DOM_BLK_DRV) {
            if (out_pva) *out_pva = pva;
            else if (pva) (void)sys2(SYS_MEM_UNMAP, pva, 1);
            return rep;
        }
        if (pva) (void)sys2(SYS_MEM_UNMAP, pva, 1);
        if (rtok == tok && src_dom == DOM_KERNEL) return -1; /* synthetic TICKET_EXPIRED_PENDING timeout */
    }
}

static int blk_read_4k(u32 rel_blk, u8 out[4096]) {
    u64 tok = 0;
    if (cap_sys_send(CAP_EP_BLK_DRV, cap_msg_blk_raw_req(OP_BLK_READ_4K, R3_BASE_LBA + rel_blk), 0, 0, &tok) != 0)
        return 0;
    u64 pva = 0;
    i64 rep = blk_wait_reply(tok, &pva);
    if (rep < 0 || ((rep >> 16) & 0xffffu) != 0 || !pva) {
        if (pva) (void)sys2(SYS_MEM_UNMAP, pva, 1);
        return 0;
    }
    u_memcpy(out, (const void *)(uintptr_t)pva, 4096);
    (void)sys2(SYS_MEM_UNMAP, pva, 1);
    return 1;
}

static int blk_write_4k(u32 rel_blk, const u8 in[4096]) {
    u64 tx_va = U_HEAP + 8192ull;
    if (sys2(SYS_MEM_ALLOC_PAGES, tx_va, 1) != 1) return 0;
    u_memcpy((void *)(uintptr_t)tx_va, in, 4096);
    u64 tok = 0;
    i64 sr = cap_sys_send(CAP_EP_BLK_DRV, cap_msg_blk_raw_req(OP_BLK_WRITE_4K, R3_BASE_LBA + rel_blk), tx_va, 0, &tok);
    (void)sys2(SYS_MEM_UNMAP, tx_va, 1);
    if (sr != 0) return 0;
    i64 rep = blk_wait_reply(tok, 0);
    return rep >= 0 && ((rep >> 16) & 0xffffu) == 0;
}

static int blk_flush(void) {
    u64 tok = 0;
    if (cap_sys_send(CAP_EP_BLK_DRV, (u64)OP_BLK_FLUSH, 0, 0, &tok) != 0) return 0;
    i64 rep = blk_wait_reply(tok, 0);
    return rep >= 0 && ((rep >> 16) & 0xffffu) == 0;
}

/* Deviation D1 TWO-PHASE erase + flush + program + flush + exact 4 KiB readback verification. */
static int blk_twophase_write_verify(u32 rel_blk, const u8 data[4096], int need_erase) {
    if (need_erase) {
        u_memset(g_blk_rb, 0x00, 4096);
        if (!blk_write_4k(rel_blk, g_blk_rb) || !blk_flush()) return 0;
        u_memset(g_blk_rb, 0xff, 4096);
        if (!blk_write_4k(rel_blk, g_blk_rb) || !blk_flush()) return 0;
    }
    if (!blk_write_4k(rel_blk, data) || !blk_flush()) return 0;
    if (!blk_read_4k(rel_blk, g_blk_rb)) return 0;
    return u_memeq(data, g_blk_rb, 4096);
}

/* ---- Mount Region-3 AlienFS: scan dual-mirror AOSB (blocks 0 & 1) and replay full AOSLOG1 ---- */
static int scan_aosb_block(u32 blk_idx, u64 *best_seq, u32 *next_slot, u8 best_raw[100]) {
    if (!blk_read_4k(blk_idx, g_blk_buf)) return 0;
    /* V2.1 §1.2 downgrade protection: V1 files MUST refuse encrypted AOSKBLK1 Region 3 (ERR_CORRUPT). */
    if (u_memeq(g_blk_buf, "AOSKBLK1", 8)) {
        g_v1_saw_aosk = 1;
        return 0;
    }
    u32 ns = 0;
    for (u32 s = 0; s < 8; ++s) {
        const u8 *p = g_blk_buf + s * 512u;
        int blank = 1;
        for (u32 i = 0; i < 100; ++i)
            if (p[i] != 0xff) {
                blank = 0;
                break;
            }
        if (blank) break;
        ns = s + 1;
        if (p[0] == 'A' && p[1] == 'O' && p[2] == 'S' && p[3] == 'B' && u_g16(p, 4) == 1 &&
            fs_crc32c(p, 96) == u_g32(p, 96)) {
            u64 sq = u_g64(p, 8);
            if (sq > *best_seq) {
                *best_seq = sq;
                u_memcpy(best_raw, p, 100);
            }
        }
    }
    *next_slot = ns;
    return 1;
}

static int log_read_bytes(u64 off, u8 *dst, size_t n) {
    size_t got = 0;
    while (got < n) {
        u32 blk = (u32)((off + got) / 4096ull);
        u32 boff = (u32)((off + got) & 4095ull);
        if (blk != g_cache_blk) {
            if (!blk_read_4k(blk, g_cache_buf)) return 0;
            g_cache_blk = blk;
        }
        size_t take = 4096u - boff;
        if (take > n - got) take = n - got;
        u_memcpy(dst + got, g_cache_buf + boff, take);
        got += take;
    }
    return 1;
}

static struct replay_blob *find_rblob(const u8 cid[32]) {
    for (u32 i = 0; i < MAX_OBJS; ++i)
        if (g_rblobs[i].used && u_memeq(g_rblobs[i].cid, cid, 32)) return &g_rblobs[i];
    return 0;
}

static int store_rblob(const u8 cid[32], const u8 *data, u16 dlen) {
    struct replay_blob *b = find_rblob(cid);
    if (!b) {
        for (u32 i = 0; i < MAX_OBJS; ++i)
            if (!g_rblobs[i].used) {
                b = &g_rblobs[i];
                break;
            }
    }
    if (!b) return 0;
    b->used = 1;
    u_memcpy(b->cid, cid, 32);
    b->data_len = dlen;
    if (dlen) u_memcpy(b->data, data, dlen);
    return 1;
}

static int replay_space_commit(u64 sid, const u8 *pl, u32 plen) {
    if (sid < 1 || sid > 3 || plen < 102u) return 0;
    u64 sgen = u_g64(pl, 0);
    const u8 *prev_root = pl + 8;
    const u8 *new_root = pl + 40;
    u64 next_oid = u_g64(pl, 72);
    u32 ops_cnt = u_g32(pl, 98);
    if (sgen != g_sp_gen[sid] + 1ull || !u_memeq(prev_root, g_sp_root[sid], 32)) return 0;

    size_t p = 102u;
    for (u32 oi = 0; oi < ops_cnt; ++oi) {
        if (p >= plen) return 0;
        u8 op_tag = pl[p++];
        if (op_tag == 1u) {
            if (p + 96u > plen) return 0;
            u64 oid = u_g64(pl, p);
            const u8 *cid = pl + p + 8;
            u32 cls = pl[p + 42];
            u32 sinks = pl[p + 44];
            u64 sz = u_g64(pl, p + 62);
            u64 ver = u_g64(pl, p + 86);
            u16 llen = u_g16(pl, p + 94);
            p += 96u;
            if (llen == 0 || llen > 63u || p + llen + 4u > plen) return 0;
            const u8 *lbl = pl + p;
            p += llen;
            u16 ntags = u_g16(pl, p);
            p += 2u;
            for (u16 ti = 0; ti < ntags; ++ti) {
                if (p + 2u > plen) return 0;
                u16 tl = u_g16(pl, p);
                p += 2u;
                if (p + tl > plen) return 0;
                p += tl;
            }
            if (p + 2u > plen) return 0;
            u16 nattrs = u_g16(pl, p);
            p += 2u;
            for (u16 ai = 0; ai < nattrs; ++ai) {
                if (p + 2u > plen) return 0;
                u16 kl = u_g16(pl, p);
                p += 2u;
                if (p + kl + 2u > plen) return 0;
                p += kl;
                u16 vl = u_g16(pl, p);
                p += 2u;
                if (p + vl > plen) return 0;
                p += vl;
            }
            if (p >= plen) return 0;
            u8 has_inline = pl[p++];
            const u8 *bdata = 0;
            u16 bdlen = 0;
            if (has_inline == 1u) {
                if (p + 2u > plen) return 0;
                bdlen = u_g16(pl, p);
                p += 2u;
                if (bdlen > 1536u || p + bdlen > plen || (u64)bdlen != sz) return 0;
                bdata = pl + p;
                p += bdlen;
                u8 got_cid[32];
                aosb1_leaf_cid(bdata, bdlen, got_cid);
                if (!u_memeq(got_cid, cid, 32)) return 0;
            } else if (has_inline == 0u) {
                struct replay_blob *rb = find_rblob(cid);
                if (!rb || (u64)rb->data_len != sz) return 0;
                bdata = rb->data;
                bdlen = rb->data_len;
            } else {
                return 0;
            }

            struct fs_obj *dst = 0;
            for (u32 i = 0; i < MAX_OBJS; ++i)
                if (g_objs[i].used && g_objs[i].space_id == sid && g_objs[i].obj_id == oid) {
                    dst = &g_objs[i];
                    break;
                }
            if (!dst) {
                for (u32 i = 0; i < MAX_OBJS; ++i)
                    if (!g_objs[i].used) {
                        dst = &g_objs[i];
                        break;
                    }
            }
            if (!dst) return 0;
            u_memset(dst, 0, sizeof *dst);
            dst->used = 1;
            dst->space_id = sid;
            dst->obj_id = oid;
            dst->obj_ver = ver;
            dst->size = sz;
            dst->conf_cls = cls;
            dst->allowed_sinks = sinks;
            dst->obj_meta_epoch = 1u;
            u_memcpy(dst->cid, cid, 32);
            dst->label_len = llen;
            u_memcpy(dst->label, lbl, llen);
            dst->data_len = bdlen;
            if (bdlen) u_memcpy(dst->data, bdata, bdlen);
        } else if (op_tag == 2u) {
            if (p + 8u > plen) return 0;
            u64 del_oid = u_g64(pl, p);
            p += 8u;
            for (u32 i = 0; i < MAX_OBJS; ++i)
                if (g_objs[i].used && g_objs[i].space_id == sid && g_objs[i].obj_id == del_oid) g_objs[i].used = 0;
        } else {
            return 0;
        }
    }
    g_sp_gen[sid] = sgen;
    u_memcpy(g_sp_root[sid], new_root, 32);
    g_sp_next_oid[sid] = next_oid;
    return 1;
}

static int mount_region3(void) {
    u64 best_seq = 0;
    u8 sb[100];
    u_memset(sb, 0, sizeof sb);
    if (!scan_aosb_block(0, &best_seq, &g_sb_slot0, sb)) return 0;
    if (!scan_aosb_block(1, &best_seq, &g_sb_slot1, sb)) return 0;
    if (best_seq == 0) return 0;
    g_sb_flags = u_g16(sb, 6);
    g_sb_seq = u_g64(sb, 8);
    g_durable_seq = u_g64(sb, 16);
    g_ckpt_seq = u_g64(sb, 24);
    g_log_start = u_g64(sb, 32);
    g_ring_cap = u_g64(sb, 40);
    g_ring_head = u_g64(sb, 48);
    g_ring_tail = u_g64(sb, 56);
    g_erase_blk = u_g32(sb, 64);
    g_key_epoch = u_g32(sb, 68);
    u_memcpy(g_store_uuid, sb + 72, 16);
    g_max_rec_payload = u_g32(sb, 88);
    g_prog_unit = u_g32(sb, 92);
    if (g_erase_blk != 4096u || g_prog_unit != 512u || g_log_start < 8192ull || g_ring_cap < 4096ull ||
        g_log_start + g_ring_cap > R3_TOTAL_BYTES || g_ring_head < g_log_start || g_ring_tail < g_ring_head ||
        g_ring_tail > g_log_start + g_ring_cap)
        return 0;

    /* Reset Spaces 1..3 state to genesis before replaying AOSLOG1 from disk. */
    u_memset(g_objs, 0, sizeof g_objs);
    u_memset(g_rblobs, 0, sizeof g_rblobs);
    u8 ec[32], z32[32];
    empty_trie_cid(ec);
    u_memset(z32, 0, 32);
    for (u64 sid = 1; sid <= 3; ++sid) {
        space_root_cid(sid, 0ull, z32, ec, ec, g_sp_root[sid]);
        g_sp_gen[sid] = 0;
        g_sp_next_oid[sid] = 1;
    }
    g_sp3_obj_count = 0;
    g_cache_blk = 0xffffffffu;

    /* Replay ALL AOSLOG1 records in [g_log_start, g_ring_tail), verifying magic + CRC32C on every record. */
    u64 cur = g_log_start;
    while (cur < g_ring_tail) {
        if (cur + 32ull > g_ring_tail) return 0;
        u8 hdr[28];
        if (!log_read_bytes(cur, hdr, 28u)) return 0;
        if (hdr[0] != 'A' || hdr[1] != 'O' || hdr[2] != 'S' || hdr[3] != 'L' || hdr[4] != 1u) return 0;
        u8 rtype = hdr[5];
        u16 rflags = u_g16(hdr, 6);
        u64 rseq = u_g64(hdr, 8);
        u64 rsid = u_g64(hdr, 16);
        u32 plen = u_g32(hdr, 24);
        if (rtype > 6u || rflags > 3u || plen > g_max_rec_payload || cur + 32ull + (u64)plen > g_ring_tail) return 0;
        if (rtype == 0u && (rflags != 0u || rseq != 0ull || rsid != 0ull)) return 0;

        /* Stream-verify Castagnoli CRC32C across header + full payload (handles Space 1..3 blobs & commits). */
        u32 crc = fs_crc32c_step(0xffffffffu, hdr, 28u);
        u32 done = 0;
        int want_stage = (rsid >= 1ull && rsid <= 3ull && (rtype == 1u || rtype == 2u));
        if (want_stage && plen > sizeof g_log_stage) return 0;
        while (done < plen) {
            u8 chunk[512];
            u32 take = plen - done;
            if (take > sizeof chunk) take = sizeof chunk;
            if (!log_read_bytes(cur + 28ull + done, chunk, take)) return 0;
            if (rtype == 0u) {
                for (u32 i = 0; i < take; ++i)
                    if (chunk[i] != 0u) return 0;
            }
            if (want_stage) u_memcpy(g_log_stage + done, chunk, take);
            crc = fs_crc32c_step(crc, chunk, take);
            done += take;
        }
        crc ^= 0xffffffffu;
        u8 crc_raw[4];
        if (!log_read_bytes(cur + 28ull + plen, crc_raw, 4u)) return 0;
        if (crc != u_g32(crc_raw, 0)) return 0;

        if (rsid >= 1ull && rsid <= 3ull && rtype == 1u) {
            if (plen < 37u || plen > 37u + 1536u) return 0;
            if (g_log_stage[32] != 0u) return 0;
            u32 dlen = u_g32(g_log_stage, 33);
            if (dlen > 1536u || 37u + dlen != plen) return 0;
            u8 got_cid[32];
            aosb1_leaf_cid(g_log_stage + 37, dlen, got_cid);
            if (!u_memeq(got_cid, g_log_stage, 32)) return 0;
            if (!store_rblob(g_log_stage, g_log_stage + 37, (u16)dlen)) return 0;
        } else if (rsid >= 1ull && rsid <= 3ull && rtype == 2u) {
            if (!replay_space_commit(rsid, g_log_stage, plen)) return 0;
        }
        cur += 32ull + (u64)plen;
    }

    for (u32 i = 0; i < MAX_OBJS; ++i)
        if (g_objs[i].used && g_objs[i].space_id == 3ull) g_sp3_obj_count++;
    return 1;
}

/* ---- Encode canonical ObjectMeta & AOSLOG1 1:BLOB + 2:COMMIT + 0:PAD + dual-mirror AOSB ---- */
static size_t encode_obj_meta(const struct fs_obj *o, u8 *out) {
    size_t p = 0;
    u_p64(out, p, o->obj_id);
    p += 8;
    u_memcpy(out + p, o->cid, 32);
    p += 32;
    u_p16(out, p, 2u); /* TYPE-BLOB = 2 */
    p += 2;
    out[p++] = (u8)o->conf_cls;
    out[p++] = 0u; /* sealed = 0 */
    out[p++] = (u8)o->allowed_sinks;
    out[p++] = 0u; /* origin_foreign = 0 */
    u_p64(out, p, 1ull); /* policy_epoch = 1 */
    p += 8;
    u_p64(out, p, (u64)DOM_FILES); /* owner_dom = 3 */
    p += 8;
    u_p64(out, p, o->size);
    p += 8;
    u_p64(out, p, 1000ull); /* created_ms */
    p += 8;
    u_p64(out, p, 1000ull); /* updated_ms */
    p += 8;
    u_p64(out, p, o->obj_ver); /* rev */
    p += 8;
    u_p16(out, p, o->label_len);
    p += 2;
    u_memcpy(out + p, o->label, o->label_len);
    p += o->label_len;
    u_p16(out, p, 0u); /* tags count = 0 */
    p += 2;
    u_p16(out, p, 0u); /* attrs count = 0 */
    p += 2;
    return p;
}

static size_t encode_aosl_record(u8 rec_type, u64 seq, u64 sid, const u8 *pl, u32 plen, u8 *out) {
    out[0] = 'A';
    out[1] = 'O';
    out[2] = 'S';
    out[3] = 'L';
    out[4] = 1u;
    out[5] = rec_type;
    u_p16(out, 6, 0u);
    u_p64(out, 8, seq);
    u_p64(out, 16, sid);
    u_p32(out, 24, plen);
    if (plen) u_memcpy(out + 28, pl, plen);
    u32 crc = fs_crc32c(out, 28u + plen);
    u_p32(out, 28u + plen, crc);
    return 32u + plen;
}

static void encode_aosb_vals(u64 sb_seq, u64 durable_seq, u64 ring_tail, u8 out[100]) {
    out[0] = 'A';
    out[1] = 'O';
    out[2] = 'S';
    out[3] = 'B';
    u_p16(out, 4, 1u);
    u_p16(out, 6, (u16)g_sb_flags);
    u_p64(out, 8, sb_seq);
    u_p64(out, 16, durable_seq);
    u_p64(out, 24, g_ckpt_seq);
    u_p64(out, 32, g_log_start);
    u_p64(out, 40, g_ring_cap);
    u_p64(out, 48, g_ring_head);
    u_p64(out, 56, ring_tail);
    u_p32(out, 64, g_erase_blk);
    u_p32(out, 68, g_key_epoch);
    u_memcpy(out + 72, g_store_uuid, 16);
    u_p32(out, 88, g_max_rec_payload);
    u_p32(out, 92, g_prog_unit);
    u_p32(out, 96, fs_crc32c(out, 96));
}

static void obj_meta_cid(const struct fs_obj *o, u8 out[32]) {
    u8 om_buf[256], om_hash_in[262];
    size_t om_len = encode_obj_meta(o, om_buf);
    om_hash_in[0] = 'A';
    om_hash_in[1] = 'O';
    om_hash_in[2] = 'S';
    om_hash_in[3] = 'M';
    om_hash_in[4] = '1';
    om_hash_in[5] = 4u;
    u_memcpy(om_hash_in + 6, om_buf, om_len);
    fs_sha256(om_hash_in, 6 + om_len, out);
}

static u8 g_trie_bufs[16][8 + 16 * 32];

static u32 oid_nibble(u64 oid, int depth) { return (u32)((oid >> ((15 - depth) * 4)) & 0xfu); }

/* General 16-depth Radix-16 Merkle trie hash over sorted (u64_be(obj_id)) objects, matching lib/os_fs_wire.aln. */
static void sp3_radix16_hash(const struct fs_obj *const *items, u32 cnt, int depth, u8 out[32]) {
    if (cnt == 0u) {
        empty_trie_cid(out);
        return;
    }
    if (cnt == 1u || depth >= 16) {
        obj_meta_cid(items[0], out);
        return;
    }
    u8 *buf = g_trie_bufs[depth];
    buf[0] = 'A';
    buf[1] = 'O';
    buf[2] = 'S';
    buf[3] = 'N';
    buf[4] = '1';
    buf[5] = 6u;
    u16 bmap = 0;
    u32 nchild = 0;
    u32 pos = 0;
    for (u32 nib = 0; nib < 16u; ++nib) {
        u32 start = pos;
        while (pos < cnt && oid_nibble(items[pos]->obj_id, depth) == nib) ++pos;
        u32 sub_cnt = pos - start;
        if (sub_cnt > 0u) {
            bmap |= (u16)(1u << nib);
            sp3_radix16_hash(items + start, sub_cnt, depth + 1, buf + 8 + nchild * 32);
            nchild++;
        }
    }
    u_p16(buf, 6, bmap);
    fs_sha256(buf, 8 + (size_t)nchild * 32, out);
}

/* Compute exact AlienFS Radix-16 entries trie root CID over Space 3 (all live Space-3 objects + cand). */
static void sp3_entries_root_with(const struct fs_obj *cand, u8 out[32]) {
    const struct fs_obj *list[MAX_OBJS + 1];
    u32 cnt = 0;
    for (u32 i = 0; i < MAX_OBJS; ++i) {
        if (g_objs[i].used && g_objs[i].space_id == 3ull && g_objs[i].obj_id != cand->obj_id)
            list[cnt++] = &g_objs[i];
    }
    list[cnt++] = cand;
    /* Insertion sort ascending by obj_id (= lexicographic u64_be(obj_id)). */
    for (u32 i = 1; i < cnt; ++i) {
        const struct fs_obj *k = list[i];
        u32 j = i;
        while (j > 0 && list[j - 1]->obj_id > k->obj_id) {
            list[j] = list[j - 1];
            --j;
        }
        list[j] = k;
    }
    sp3_radix16_hash(list, cnt, 0, out);
}

/* Returns CAP_ERR_OK on atomic commit, CAP_ERR_LIMIT if log ring is full, or CAP_ERR_DEV_FAULT (setting g_store_halted=1). */
static u16 persist_sp3_create(struct fs_obj *dst_slot, const struct fs_obj *cand) {
    /* 1. Build 1:BLOB payload. */
    static u8 blob_pl[37 + 1024];
    u_memcpy(blob_pl, cand->cid, 32);
    blob_pl[32] = 0u; /* kind = 0 leaf */
    u_p32(blob_pl, 33, cand->data_len);
    u_memcpy(blob_pl + 37, cand->data, cand->data_len);

    /* 2. Build canon_ObjectMeta + Radix-16 entries root + SpaceRoot CID + 2:COMMIT payload. */
    static u8 om_buf[256], ents_cid[32], ec[32], cand_root[32], com_pl[512];
    size_t om_len = encode_obj_meta(cand, om_buf);
    sp3_entries_root_with(cand, ents_cid);
    empty_trie_cid(ec);
    u64 cand_sgen = g_sp3_gen + 1ull;
    space_root_cid(3ull, cand_sgen, g_sp3_root, ents_cid, ec, cand_root);

    size_t cp = 0;
    u_p64(com_pl, cp, cand_sgen);
    cp += 8;
    u_memcpy(com_pl + cp, g_sp3_root, 32);
    cp += 32;
    u_memcpy(com_pl + cp, cand_root, 32);
    cp += 32;
    u_p64(com_pl, cp, cand->obj_id + 1ull); /* next_obj_id */
    cp += 8;
    u_p64(com_pl, cp, 1ull); /* obj_epoch */
    cp += 8;
    com_pl[cp++] = 1u; /* min_cls */
    com_pl[cp++] = 0u; /* sync_enabled */
    u_p64(com_pl, cp, 0ull); /* last_snap_op_seq */
    cp += 8;
    u_p32(com_pl, cp, 1u); /* ops count = 1 */
    cp += 4;
    com_pl[cp++] = 1u; /* op_tag = 1 PUT */
    u_memcpy(com_pl + cp, om_buf, om_len);
    cp += om_len;
    com_pl[cp++] = 0u; /* has_inline = 0 (stored in 1:BLOB) */
    u_p32(com_pl, cp, 0u); /* fences count = 0 */
    cp += 4;
    u_p32(com_pl, cp, 0u); /* sync_deltas count = 0 */
    cp += 4;

    /* 3. Frame 1:BLOB + 2:COMMIT + 0:PAD aligned to a 4 KiB erase-block boundary (also a multiple of prog_unit=512)
     * so every subsequent append starts at boff == 0 strictly above g_ring_tail and TWO-PHASE erase never touches
     * any already-committed record! */
    size_t pos = 0;
    pos += encode_aosl_record(1u, g_durable_seq + 1ull, 3ull, blob_pl, 37u + cand->data_len, g_log_stage + pos);
    pos += encode_aosl_record(2u, g_durable_seq + 2ull, 3ull, com_pl, (u32)cp, g_log_stage + pos);
    size_t raw_gap = (4096u - ((size_t)(g_ring_tail + (u64)pos) & 4095u)) & 4095u;
    if (raw_gap != 0) {
        size_t pad_tot = raw_gap >= 32u ? raw_gap : raw_gap + 4096u;
        static u8 pad_zeros[4128];
        if (pos + pad_tot > sizeof g_log_stage) return CAP_ERR_LIMIT;
        u_memset(pad_zeros, 0, pad_tot - 32u);
        pos += encode_aosl_record(0u, 0ull, 0ull, pad_zeros, (u32)(pad_tot - 32u), g_log_stage + pos);
    }

    /* Enforce log-ring bounds BEFORE issuing any writes. */
    if (g_ring_tail < g_log_start || (u64)pos > g_ring_cap || g_ring_tail - g_log_start > g_ring_cap - (u64)pos)
        return CAP_ERR_LIMIT;

    /* 4. Write log bytes at g_ring_tail across 4 KiB blocks: run full TWO-PHASE erase ONLY on fresh blocks
     * starting strictly at boff == 0 (>= g_ring_tail), never erasing a block containing already-committed records. */
    u64 cur_off = g_ring_tail;
    size_t written = 0;
    while (written < pos) {
        u32 blk = (u32)(cur_off / 4096ull);
        u32 boff = (u32)(cur_off & 4095ull);
        size_t take = 4096u - boff;
        if (take > pos - written) take = pos - written;
        if (boff == 0) u_memset(g_blk_buf, 0xff, 4096);
        else if (!blk_read_4k(blk, g_blk_buf)) {
            g_store_halted = 1;
            return CAP_ERR_DEV_FAULT;
        }
        u_memcpy(g_blk_buf + boff, g_log_stage + written, take);
        if (!blk_twophase_write_verify(blk, g_blk_buf, boff == 0)) {
            g_store_halted = 1;
            return CAP_ERR_DEV_FAULT;
        }
        cur_off += take;
        written += take;
    }

    /* 5. Compute candidate superblock values locally and write BOTH AOSB mirrors with full TWO-PHASE erase + readback! */
    u64 cand_sb_seq = g_sb_seq + 1ull;
    u64 cand_durable_seq = g_durable_seq + 2ull;
    u64 cand_ring_tail = cur_off;
    u32 cand_slots[2] = {g_sb_slot0, g_sb_slot1};

    u8 sb_raw[100];
    encode_aosb_vals(cand_sb_seq, cand_durable_seq, cand_ring_tail, sb_raw);
    for (u32 m = 0; m < 2; ++m) {
        u32 slot = cand_slots[m];
        if (slot >= 7u) {
            u_memset(g_blk_buf, 0xff, 4096);
            slot = 0;
        } else if (!blk_read_4k(m, g_blk_buf)) {
            g_store_halted = 1;
            return CAP_ERR_DEV_FAULT;
        }
        u_memcpy(g_blk_buf + slot * 512u, sb_raw, 100);
        if (!blk_twophase_write_verify(m, g_blk_buf, 1)) {
            g_store_halted = 1;
            return CAP_ERR_DEV_FAULT;
        }
        cand_slots[m] = slot + 1u;
    }

    /* 6. Atomic state commit ONLY AFTER log block(s) AND both superblock mirrors read back cleanly! */
    g_sb_seq = cand_sb_seq;
    g_durable_seq = cand_durable_seq;
    g_ring_tail = cand_ring_tail;
    g_sp3_gen = cand_sgen;
    g_sp3_next_oid = cand->obj_id + 1ull;
    u_memcpy(g_sp3_root, cand_root, 32);
    g_sb_slot0 = cand_slots[0];
    g_sb_slot1 = cand_slots[1];
    *dst_slot = *cand;
    g_sp3_obj_count++;
    return CAP_ERR_OK;
}

static struct fs_obj *find_obj(u64 sid, const u8 *path, u16 plen) {
    for (u32 i = 0; i < MAX_OBJS; ++i)
        if (g_objs[i].used && g_objs[i].space_id == sid && g_objs[i].label_len == plen &&
            u_memeq(g_objs[i].label, path, plen))
            return &g_objs[i];
    return 0;
}

/* ---- V2.1 Encrypted Region-3 AOSKBLK1 CoW Engine (live 4-step KeystoreCap protocol) ---- */
static i64 files_ks_call(u64 op, u64 va, u64 len, u64 *outc) {
    i64 rc = AOS_EAGAIN;
    for (u32 tries = 0; tries < 256u; ++tries) {
        rc = cap_sys_keystore(g_files_ks_cap, op, va, len, outc);
        if (rc != AOS_EAGAIN) return rc;
        (void)sys0(SYS_YIELD);
    }
    return rc;
}

static int aosk_blk_is_blank(const u8 blk[4096]) {
    int all0 = 1, allff = 1;
    for (u32 i = 0; i < 4096u; ++i) {
        if (blk[i] != 0x00u) all0 = 0;
        if (blk[i] != 0xffu) allff = 0;
    }
    return all0 || allff;
}

static int aosk_blk_has_plaintext_sig(const u8 blk[4096]) {
    if (u_memeq(blk, "AOSKBLK1", 8)) return 0;
    for (u32 off = 0; off < 4096u; off += 512u) {
        if (u_memeq(blk + off, "AOSB", 4) || u_memeq(blk + off, "AOSL", 4)) return 1;
    }
    return 0;
}

static int aosk_bseq_in_use(u32 bseq) {
    for (u32 i = 0; i < MAX_OBJS; ++i) {
        if (g_objs[i].used && g_aosk_obj_bseq[i] == bseq) return 1;
    }
    return 0;
}

static u32 aosk_alloc_bseq(void) {
    u32 start = (g_aosk_next_bseq >= 1u && g_aosk_next_bseq <= 254u) ? g_aosk_next_bseq : 1u;
    for (u32 step = 0; step < 254u; ++step) {
        u32 cand = 1u + ((start - 1u + step) % 254u);
        if (!aosk_bseq_in_use(cand)) return cand;
    }
    return 0u;
}

static int aosk_lba_in_use(u32 lba) {
    for (u32 i = 0; i < MAX_OBJS; ++i) {
        if (g_objs[i].used && g_aosk_obj_lba[i] == lba) return 1;
    }
    return 0;
}

static u32 aosk_alloc_cow_lba(u32 avoid_lba) {
    for (u32 lba = 3u; lba < 240u; ++lba) {
        if (lba != avoid_lba && !aosk_lba_in_use(lba)) return lba;
    }
    return 0u;
}

static u32 aosk_alloc_mirror_lba(u32 avoid_lba) {
    for (u32 lba = 240u; lba < 256u; ++lba) {
        if (lba != avoid_lba && !aosk_lba_in_use(lba)) return lba;
    }
    return 0u;
}

static void aosk_abort_tx(u64 tx_token, u64 next_gen) {
    u8 *kb = (u8 *)(uintptr_t)KS_BUF_VA;
    u_p64(kb, 0, tx_token);
    u_p64(kb, 8, next_gen);
    u64 outc = 0;
    (void)files_ks_call(KS_OP_AOSK_ABORT, KS_BUF_VA, 16, &outc);
}

static u16 aosk_persist_object(struct fs_obj *dst_slot, const struct fs_obj *cand) {
    u32 slot_idx = (u32)(dst_slot - g_objs);
    if (slot_idx >= MAX_OBJS) return CAP_ERR_LIMIT;
    u32 bseq = aosk_alloc_bseq();
    if (bseq == 0u) return CAP_ERR_LIMIT;
    u64 next_gen = g_aosk_cur_gen + 1ull;
    u32 data_lba = aosk_alloc_cow_lba(0u);
    u32 mirror_lba = aosk_alloc_mirror_lba(data_lba);
    if (data_lba < 3u || mirror_lba < 3u) return CAP_ERR_LIMIT;
    u32 sb_slot = (next_gen & 1ull) ? 0u : 1u;
    u8 *kb = (u8 *)(uintptr_t)KS_BUF_VA;
    u64 outc = 0;

    /* Step 1: KS_OP_AOSK_RESERVE(next_gen, block_count = 2) */
    u_memset(kb, 0, 24);
    u_p64(kb, 0, next_gen);
    u_p32(kb, 8, 2u);
    u_p32(kb, 12, 0u);
    if (files_ks_call(KS_OP_AOSK_RESERVE, KS_BUF_VA, 24, &outc) != 0 || outc != BOOT_OK) {
        g_store_halted = 1;
        return CAP_ERR_DEV_FAULT;
    }
    u64 tx_tok = u_g64(kb, 0);

    /* Step 2a: Encode AOSKOBJ1 plaintext -> KS_OP_AOSK_SEAL_BLOCK -> blk_write_4k(data_lba). */
    u32 obj_plen = 88u + (u32)cand->label_len + (u32)cand->data_len;
    if (obj_plen > 4032u) {
        aosk_abort_tx(tx_tok, next_gen);
        return CAP_ERR_SIZE;
    }
    u_memset(kb, 0, 4096);
    u_p64(kb, 0, tx_tok);
    u_p32(kb, 8, bseq);
    u_p16(kb, 12, 0u); /* flags = 0 (data block) */
    u_p16(kb, 14, 0u);
    u_p32(kb, 16, obj_plen);
    u_p32(kb, 20, 0u);
    u8 *pt = kb + 24;
    u_memcpy(pt, "AOSKOBJ1", 8);
    u_p64(pt, 8, cand->space_id);
    u_p64(pt, 16, cand->obj_id);
    u_p64(pt, 24, cand->obj_ver);
    u_p64(pt, 32, cand->size);
    u_p32(pt, 40, cand->conf_cls);
    u_p32(pt, 44, cand->allowed_sinks);
    u_p32(pt, 48, cand->obj_meta_epoch);
    u_p16(pt, 52, cand->label_len);
    u_p16(pt, 54, cand->data_len);
    u_memcpy(pt + 56, cand->cid, 32);
    u_memcpy(pt + 88, cand->label, cand->label_len);
    if (cand->data_len > 0) u_memcpy(pt + 88 + cand->label_len, cand->data, cand->data_len);
    if (files_ks_call(KS_OP_AOSK_SEAL_BLOCK, KS_BUF_VA, 4096, &outc) != 0 || outc != BOOT_OK) {
        aosk_abort_tx(tx_tok, next_gen);
        g_store_halted = 1;
        return CAP_ERR_DEV_FAULT;
    }
    u32 data_wctr = u_g32(kb, 0x24);
    u8 data_tag[16];
    u_memcpy(data_tag, kb + 0x30, 16u);
    if (!blk_write_4k(data_lba, kb)) {
        aosk_abort_tx(tx_tok, next_gen);
        g_store_halted = 1;
        return CAP_ERR_DEV_FAULT;
    }

    /* Step 2b: Build candidate AOSKSB01 superblock (40-byte manifest entries binding bseq, lba,
     * bgen, wctr, and tag[16]) -> KS_OP_AOSK_SEAL_BLOCK -> blk_write_4k(sb_slot) + blk_flush. */
    u64 cand_sp_gen[4], cand_sp_next[4];
    u8 cand_sp_root[4][32];
    for (u32 s = 0; s < 4u; ++s) {
        cand_sp_gen[s] = g_sp_gen[s];
        cand_sp_next[s] = g_sp_next_oid[s];
        u_memcpy(cand_sp_root[s], g_sp_root[s], 32);
    }
    u64 sid = cand->space_id;
    cand_sp_gen[sid] = g_sp_gen[sid] + 1ull;
    if (cand->obj_id + 1ull > cand_sp_next[sid]) cand_sp_next[sid] = cand->obj_id + 1ull;
    if (sid == 3ull) {
        u8 ents_cid[32], ec[32];
        sp3_entries_root_with(cand, ents_cid);
        empty_trie_cid(ec);
        space_root_cid(3ull, cand_sp_gen[3], g_sp_root[3], ents_cid, ec, cand_sp_root[3]);
    } else {
        u8 ec[32];
        empty_trie_cid(ec);
        space_root_cid(sid, cand_sp_gen[sid], g_sp_root[sid], cand->cid, ec, cand_sp_root[sid]);
    }

    u_memset(kb, 0, 4096);
    u_p64(kb, 0, tx_tok);
    u_p32(kb, 8, 0u);  /* bseq = 0 (superblock) */
    u_p16(kb, 12, 1u); /* flags = 1 (superblock) */
    u_p16(kb, 14, 0u);
    u_p32(kb, 16, 1192u); /* 232 B header + 24 x 40 B manifest entries */
    u_p32(kb, 20, 0u);
    u8 *sb = kb + 24;
    u_memcpy(sb, "AOSKSB01", 8);
    u_p64(sb, 8, next_gen);
    u_p64(sb, 16, g_sb_seq + 1ull);
    u_p64(sb, 24, g_durable_seq + 2ull);
    u_p32(sb, 32, mirror_lba);
    u32 n_live = 0u;
    for (u32 s = 0; s < 4u; ++s) {
        u_p64(sb, 40u + s * 8u, cand_sp_gen[s]);
        u_p64(sb, 72u + s * 8u, cand_sp_next[s]);
        u_memcpy(sb + 104u + s * 32u, cand_sp_root[s], 32);
    }
    for (u32 i = 0; i < MAX_OBJS; ++i) {
        if (i == slot_idx) {
            u32 off = 232u + n_live * 40u;
            u_p32(sb, off + 0u, bseq);
            u_p32(sb, off + 4u, data_lba);
            u_p64(sb, off + 8u, next_gen);
            u_p32(sb, off + 16u, data_wctr);
            u_p32(sb, off + 20u, 0u);
            u_memcpy(sb + off + 24u, data_tag, 16u);
            n_live++;
        } else if (g_objs[i].used) {
            u32 off = 232u + n_live * 40u;
            u_p32(sb, off + 0u, g_aosk_obj_bseq[i]);
            u_p32(sb, off + 4u, g_aosk_obj_lba[i]);
            u_p64(sb, off + 8u, g_aosk_obj_bgen[i]);
            u_p32(sb, off + 16u, g_aosk_obj_wctr[i]);
            u_p32(sb, off + 20u, 0u);
            u_memcpy(sb + off + 24u, g_aosk_obj_tag[i], 16u);
            n_live++;
        }
    }
    u_p32(sb, 36, n_live);
    if (files_ks_call(KS_OP_AOSK_SEAL_BLOCK, KS_BUF_VA, 4096, &outc) != 0 || outc != BOOT_OK) {
        aosk_abort_tx(tx_tok, next_gen);
        g_store_halted = 1;
        return CAP_ERR_DEV_FAULT;
    }
    u8 sb_root[32];
    fs_sha256(kb, 4096, sb_root);
    if (!blk_write_4k(sb_slot, kb) || !blk_flush()) {
        aosk_abort_tx(tx_tok, next_gen);
        g_store_halted = 1;
        return CAP_ERR_DEV_FAULT;
    }

    /* Step 3: KS_OP_AOSK_STAGE_ROOT(tx_tok, next_gen, sb_root, mirror_lba) */
    u_memset(kb, 0, 56);
    u_p64(kb, 0, tx_tok);
    u_p64(kb, 8, next_gen);
    u_memcpy(kb + 16, sb_root, 32);
    u_p32(kb, 48, mirror_lba);
    u_p32(kb, 52, 0u);
    if (files_ks_call(KS_OP_AOSK_STAGE_ROOT, KS_BUF_VA, 56, &outc) != 0 || outc != BOOT_OK) {
        aosk_abort_tx(tx_tok, next_gen);
        g_store_halted = 1;
        return CAP_ERR_DEV_FAULT;
    }

    /* Step 4: KS_OP_AOSK_COMMIT(tx_tok, next_gen) */
    u_memset(kb, 0, 16);
    u_p64(kb, 0, tx_tok);
    u_p64(kb, 8, next_gen);
    if (files_ks_call(KS_OP_AOSK_COMMIT, KS_BUF_VA, 16, &outc) != 0 || outc != BOOT_OK) {
        g_store_halted = 1;
        return CAP_ERR_DEV_FAULT;
    }

    /* Atomic in-memory commit ONLY AFTER TPM_H_FRESH advances! */
    g_aosk_cur_gen = next_gen;
    g_sb_seq++;
    g_durable_seq += 2ull;
    g_aosk_next_bseq = (bseq >= 254u) ? 1u : (bseq + 1u);
    for (u32 s = 0; s < 4u; ++s) {
        g_sp_gen[s] = cand_sp_gen[s];
        g_sp_next_oid[s] = cand_sp_next[s];
        u_memcpy(g_sp_root[s], cand_sp_root[s], 32);
    }
    *dst_slot = *cand;
    g_aosk_obj_bseq[slot_idx] = bseq;
    g_aosk_obj_lba[slot_idx] = data_lba;
    g_aosk_obj_bgen[slot_idx] = next_gen;
    g_aosk_obj_wctr[slot_idx] = data_wctr;
    u_memcpy(g_aosk_obj_tag[slot_idx], data_tag, 16u);
    if (sid == 3ull) g_sp3_obj_count++;
    return CAP_ERR_OK;
}

static void build_sunset_ppm_data(u8 *out, u16 *out_len) {
    static const char hdr[] = "P6\n24 18\n255\n";
    u32 p = 13u;
    u_memcpy(out, hdr, 13u);
    for (u32 y = 0; y < 18u; ++y) {
        for (u32 x = 0; x < 24u; ++x) {
            out[p++] = (u8)(255u - y * 6u);
            out[p++] = (u8)(90u + x * 5u);
            out[p++] = (u8)(40u + y * 8u);
        }
    }
    *out_len = (u16)p; /* 1309 bytes */
}

static struct fs_obj *alloc_free_obj_slot(void) {
    for (u32 i = 0; i < MAX_OBJS; ++i)
        if (!g_objs[i].used) return &g_objs[i];
    return 0;
}

static int aosk_ensure_seed_objects(void) {
    if (!find_obj(1ull, (const u8 *)"etc/os-release", 14u)) {
        struct fs_obj *sl = alloc_free_obj_slot();
        if (!sl) return -CAP_ERR_LIMIT;
        static struct fs_obj s1_obj;
        u_memset(&s1_obj, 0, sizeof s1_obj);
        s1_obj.used = 1;
        s1_obj.space_id = 1ull;
        s1_obj.obj_id = g_sp_next_oid[1];
        s1_obj.obj_ver = 1ull;
        s1_obj.obj_meta_epoch = 1u;
        s1_obj.conf_cls = 1u;
        s1_obj.allowed_sinks = 31u;
        s1_obj.label_len = 14u;
        u_memcpy(s1_obj.label, "etc/os-release", 14u);
        s1_obj.data_len = 20u;
        s1_obj.size = 20ull;
        u_memcpy(s1_obj.data, "AlienOS Capstone V2\n", 20u);
        aosb1_leaf_cid(s1_obj.data, s1_obj.data_len, s1_obj.cid);
        u16 rc1 = aosk_persist_object(sl, &s1_obj);
        if (rc1 != CAP_ERR_OK) return -(int)rc1;
    }
    if (!find_obj(2ull, (const u8 *)"sunset.ppm", 10u)) {
        struct fs_obj *sl = alloc_free_obj_slot();
        if (!sl) return -CAP_ERR_LIMIT;
        static struct fs_obj s2_obj;
        u_memset(&s2_obj, 0, sizeof s2_obj);
        s2_obj.used = 1;
        s2_obj.space_id = 2ull;
        s2_obj.obj_id = g_sp_next_oid[2];
        s2_obj.obj_ver = 1ull;
        s2_obj.obj_meta_epoch = 1u;
        s2_obj.conf_cls = 1u;
        s2_obj.allowed_sinks = 31u;
        s2_obj.label_len = 10u;
        u_memcpy(s2_obj.label, "sunset.ppm", 10u);
        build_sunset_ppm_data(s2_obj.data, &s2_obj.data_len);
        s2_obj.size = s2_obj.data_len;
        aosb1_leaf_cid(s2_obj.data, s2_obj.data_len, s2_obj.cid);
        u16 rc2 = aosk_persist_object(sl, &s2_obj);
        if (rc2 != CAP_ERR_OK) return -(int)rc2;
    }
    return 1;
}

static int mount_region3_aosk(void) {
    /* 1. V2.1 §1.2 downgrade check: scan ALL 8 x 512B slots of blocks 0..2 for plaintext AOSB / AOSL. */
    static u8 blk0[4096], blk1[4096], blk2[4096];
    if (!blk_read_4k(0u, blk0) || !blk_read_4k(1u, blk1) || !blk_read_4k(2u, blk2)) return 0;
    if (aosk_blk_has_plaintext_sig(blk0) || aosk_blk_has_plaintext_sig(blk1) ||
        aosk_blk_has_plaintext_sig(blk2)) {
        return 0;
    }

    /* 2. Reset in-memory Spaces 1..3 state to genesis. */
    u_memset(g_objs, 0, sizeof g_objs);
    u_memset(g_aosk_obj_bseq, 0, sizeof g_aosk_obj_bseq);
    u_memset(g_aosk_obj_lba, 0, sizeof g_aosk_obj_lba);
    u_memset(g_aosk_obj_bgen, 0, sizeof g_aosk_obj_bgen);
    u_memset(g_aosk_obj_wctr, 0, sizeof g_aosk_obj_wctr);
    u_memset(g_aosk_obj_tag, 0, sizeof g_aosk_obj_tag);
    u8 ec[32], z32[32], gen1_empty[32];
    empty_trie_cid(ec);
    u_memset(z32, 0, 32);
    fs_sha256((const u8 *)"AOSK-GEN1-EMPTY-V1", 18u, gen1_empty);
    for (u64 sid = 1; sid <= 3; ++sid) {
        space_root_cid(sid, 0ull, z32, ec, ec, g_sp_root[sid]);
        g_sp_gen[sid] = 0;
        g_sp_next_oid[sid] = 1;
    }
    g_sp3_obj_count = 0;
    g_aosk_next_bseq = 1u;

    /* 3. Reconcile Region-3 anchor via KS_OP_AOSK_RECONCILE. */
    u8 *kb = (u8 *)(uintptr_t)KS_BUF_VA;
    u64 outc = 0;
    u_memset(kb, 0, 56);
    if (files_ks_call(KS_OP_AOSK_RECONCILE, KS_BUF_VA, 56, &outc) != 0 ||
        (outc != BOOT_OK && outc != BOOT_COMMITTED_REPAIR)) {
        return 0;
    }
    u64 cur_gen = u_g64(kb, 0);
    u8 cur_root[32];
    u_memcpy(cur_root, kb + 16, 32u);
    u8 genesis_done = kb[52];

    if (genesis_done == 0u) {
        /* Fresh V2.1 volume: verify Region 3 slots 0 & 1 are full 4096B blank, run GENESIS,
         * and idempotently seed encrypted Space 1 + Space 2 via live 4-step CoW! */
        if (!aosk_blk_is_blank(blk0) || !aosk_blk_is_blank(blk1)) return 0;
        u_memset(kb, 0, 48);
        if (files_ks_call(KS_OP_AOSK_GENESIS, KS_BUF_VA, 48, &outc) != 0 ||
            outc != BOOT_OK || u_g64(kb, 0) != 1ull) {
            return 0;
        }
        g_aosk_cur_gen = 1ull;
        g_sb_seq = 1ull;
        g_durable_seq = 0ull;
        return aosk_ensure_seed_objects();
    }

    if (cur_gen == 1ull && u_memeq(cur_root, gen1_empty, 32u)) {
        /* Recovered canonical gen-1 empty root (after crash right after GENESIS OR after
         * gen-2 superblock write before STAGE_ROOT): genuine V1 plaintext AOSB/AOSL blocks
         * were already rejected above; stale uncommitted AOSKBLK1 sectors are safe to overwrite. */
        g_aosk_cur_gen = 1ull;
        g_sb_seq = 1ull;
        g_durable_seq = 0ull;
        return aosk_ensure_seed_objects();
    }

    /* Post-genesis cold reboot / respawn replay: verify SHA-256(sb_raw) == cur_root BEFORE unseal! */
    u32 sb_slot = (cur_gen & 1ull) ? 0u : 1u;
    const u8 *sb_raw = (sb_slot == 0u) ? blk0 : blk1;
    if (!u_memeq(sb_raw, "AOSKBLK1", 8)) return 0;
    u8 sb_got_root[32];
    fs_sha256(sb_raw, 4096, sb_got_root);
    if (!u_memeq(sb_got_root, cur_root, 32u)) return 0;
    u_memcpy(kb, sb_raw, 4096);
    if (files_ks_call(KS_OP_AOSK_UNSEAL_BLOCK, KS_BUF_VA, 4096, &outc) != 0 ||
        outc != BOOT_OK) {
        return 0;
    }
    u64 fgen = u_g64(kb, 0);
    u32 bseq = u_g32(kb, 16);
    u32 plen = u_g32(kb, 24);
    const u8 *sb = kb + 32;
    if (fgen != cur_gen || bseq != 0u || plen < 1192u || !u_memeq(sb, "AOSKSB01", 8) ||
        u_g64(sb, 8) != cur_gen) {
        return 0;
    }
    g_aosk_cur_gen = cur_gen;
    g_sb_seq = u_g64(sb, 16);
    g_durable_seq = u_g64(sb, 24);
    u32 n_live = u_g32(sb, 36);
    if (n_live > MAX_OBJS) return 0;
    for (u32 s = 0; s < 4u; ++s) {
        g_sp_gen[s] = u_g64(sb, 40u + s * 8u);
        g_sp_next_oid[s] = u_g64(sb, 72u + s * 8u);
        u_memcpy(g_sp_root[s], sb + 104u + s * 32u, 32);
    }
    u32 dir_bseq[MAX_OBJS], dir_lba[MAX_OBJS], dir_wctr[MAX_OBJS];
    u64 dir_bgen[MAX_OBJS];
    u8 dir_tag[MAX_OBJS][16];
    u32 max_bseq = 0u;
    for (u32 i = 0; i < n_live; ++i) {
        u32 off = 232u + i * 40u;
        dir_bseq[i] = u_g32(sb, off + 0u);
        dir_lba[i] = u_g32(sb, off + 4u);
        dir_bgen[i] = u_g64(sb, off + 8u);
        dir_wctr[i] = u_g32(sb, off + 16u);
        u32 rsv = u_g32(sb, off + 20u);
        u_memcpy(dir_tag[i], sb + off + 24u, 16u);
        if (rsv != 0u || dir_bseq[i] < 1u || dir_bseq[i] >= 256u ||
            dir_lba[i] < 3u || dir_lba[i] >= 256u)
            return 0;
        if (dir_bseq[i] > max_bseq) max_bseq = dir_bseq[i];
    }
    g_aosk_next_bseq = (max_bseq >= 254u) ? 1u : (max_bseq + 1u);

    /* Read & unseal every live encrypted AOSKOBJ1 data block from Region 3. */
    for (u32 i = 0; i < n_live; ++i) {
        if (!blk_read_4k(dir_lba[i], g_blk_buf) || !u_memeq(g_blk_buf, "AOSKBLK1", 8)) return 0;
        if (!u_memeq(g_blk_buf + 0x30, dir_tag[i], 16u)) return 0;
        u_memcpy(kb, g_blk_buf, 4096);
        if (files_ks_call(KS_OP_AOSK_UNSEAL_BLOCK, KS_BUF_VA, 4096, &outc) != 0 ||
            outc != BOOT_OK) {
            return 0;
        }
        u64 ob_bgen = u_g64(kb, 8);
        u32 ob_bseq = u_g32(kb, 16);
        u32 ob_wctr = u_g32(kb, 20);
        u32 ob_plen = u_g32(kb, 24);
        const u8 *pt = kb + 32;
        if (ob_bseq != dir_bseq[i] || ob_bgen != dir_bgen[i] || ob_wctr != dir_wctr[i] ||
            ob_plen < 88u || !u_memeq(pt, "AOSKOBJ1", 8))
            return 0;
        u16 llen = u_g16(pt, 52);
        u16 dlen = u_g16(pt, 54);
        if (llen == 0 || llen > 63u || dlen > 1536u || 88u + (u32)llen + (u32)dlen != ob_plen) return 0;
        u64 o_sid = u_g64(pt, 8);
        u64 o_sz = u_g64(pt, 32);
        if (o_sid < 1ull || o_sid > 3ull || o_sz != (u64)dlen) return 0;
        struct fs_obj *o = &g_objs[i];
        u_memset(o, 0, sizeof *o);
        o->used = 1;
        o->space_id = o_sid;
        o->obj_id = u_g64(pt, 16);
        o->obj_ver = u_g64(pt, 24);
        o->size = o_sz;
        o->conf_cls = u_g32(pt, 40);
        o->allowed_sinks = u_g32(pt, 44);
        o->obj_meta_epoch = u_g32(pt, 48);
        o->label_len = llen;
        o->data_len = dlen;
        u_memcpy(o->cid, pt + 56, 32);
        u_memcpy(o->label, pt + 88, llen);
        if (dlen > 0) u_memcpy(o->data, pt + 88 + llen, dlen);
        u8 got_cid[32];
        aosb1_leaf_cid(o->data, o->data_len, got_cid);
        if (!u_memeq(got_cid, o->cid, 32)) return 0;
        g_aosk_obj_bseq[i] = dir_bseq[i];
        g_aosk_obj_lba[i] = dir_lba[i];
        g_aosk_obj_bgen[i] = dir_bgen[i];
        g_aosk_obj_wctr[i] = dir_wctr[i];
        u_memcpy(g_aosk_obj_tag[i], dir_tag[i], 16u);
        if (o->space_id == 3ull) g_sp3_obj_count++;
    }
    /* Idempotently ensure seed objects exist even if a prior boot crashed mid-seeding! */
    return aosk_ensure_seed_objects();
}

static void send_env_reply(u64 rtok, u16 op, u16 err, u64 outcome, u64 op_id, u16 plen, const u8 *pl) {
    u64 rep_va = U_HEAP + 12288ull;
    if (sys2(SYS_MEM_ALLOC_PAGES, rep_va, 1) != 1) return;
    struct dom_ident_out *id = (struct dom_ident_out *)(uintptr_t)U_HEAP;
    struct cap_ipc_env *env = (struct cap_ipc_env *)(uintptr_t)rep_va;
    u_memset((void *)(uintptr_t)rep_va, 0, 4096);
    env->magic = CAP_IPC_MAGIC_LE;
    env->version = 1;
    env->opcode = op;
    env->err_code = err;
    env->src_dom_id = (u32)id->dom_id;
    env->src_dom_gen = id->dom_gen;
    env->arg0 = outcome;
    env->arg1 = g_sp3_obj_count;
    env->arg3 = op_id;
    if (err == 0 && plen > 0 && pl) u_memcpy((u8 *)(uintptr_t)(rep_va + 72), pl, plen);
    u64 msg = cap_msg_rep_env(op, err, err == 0 ? plen : 0u, (u16)(op_id & 0x3fffu));
    (void)cap_sys_send(0, msg, rep_va, rtok, 0);
    (void)sys2(SYS_MEM_UNMAP, rep_va, 1);
}

i64 user_main(u64 a0, u64 a1, u64 a2) {
    (void)a0;
    (void)a1;
    (void)a2;
    if (sys2(SYS_MEM_ALLOC_PAGES, U_HEAP, 1) != 1) return 1;
    struct dom_ident_out *id = (struct dom_ident_out *)(uintptr_t)U_HEAP;
    if (sys1(SYS_DOM_IDENT, U_HEAP) != 0) return 2;

    g_tpm_mode = (sys1(SYS_CAP_INSPECT, CAP_KEYSTORE) >= 0);
    if (g_tpm_mode) {
        if (sys2(SYS_MEM_ALLOC_PAGES, KS_BUF_VA, 1) != 1) return 1;
        /* Receive reusable REGION3-scoped KeystoreCap minted by init (dom = 2). */
        for (;;) {
            u64 rdx = 0, pva = 0, sgen = 0, rtok = 0;
            i64 msg = cap_sys_recv(1, &rdx, &pva, &sgen, &rtok);
            if (msg < 0) continue;
            u16 op = (u16)(msg & 0xffffu);
            u16 plen = (u16)((msg >> 32) & 0xffffu);
            u32 src_dom = (u32)(rdx >> 32);
            if (!pva) {
                send_env_reply(rtok, op, CAP_ERR_ARG, OUTCOME_CLEAN_NONE, 0, 0, 0);
                continue;
            }
            const struct cap_ipc_env *env = (const struct cap_ipc_env *)(uintptr_t)pva;
            const u8 *pl = (const u8 *)(uintptr_t)(pva + 72);
            u64 op_id = env->arg3;
            if (src_dom != DOM_INIT || op != OP_FS_ATTACH_KEYSTORE || plen != 8u ||
                env->magic != CAP_IPC_MAGIC_LE || env->version != 1) {
                (void)sys2(SYS_MEM_UNMAP, pva, 1);
                send_env_reply(rtok, op, CAP_ERR_PERM, OUTCOME_CLEAN_NONE, op_id, 0, 0);
                continue;
            }
            g_files_ks_cap = u_g64(pl, 0);
            (void)sys2(SYS_MEM_UNMAP, pva, 1);
            send_env_reply(rtok, op, CAP_ERR_OK, OUTCOME_COMMITTED, op_id, 0, 0);
            break;
        }
        int mr = mount_region3_aosk();
        if (mr != 1) return (mr < 0) ? (i64)(-mr) : (i64)CAP_ERR_CORRUPT;
    } else {
        if (!mount_region3()) return g_v1_saw_aosk ? CAP_ERR_CORRUPT : 3;
    }
    for (u64 s = 1; s <= 3; ++s) {
        i64 rr = sys3(SYS_CAP32_OP, CAP32_OP_SPACE_MUT_RECOVER, s, 0);
        if (rr < 0 && rr != AOS_EINVAL) return 5;
    }

    struct svc_ready_obs *obs = (struct svc_ready_obs *)(uintptr_t)(U_HEAP + 512);
    u_memset(obs, 0, sizeof *obs);
    obs->dep_count = id->dep_count;
    for (u32 i = 0; i < id->dep_count && i < 4; ++i) obs->deps[i] = id->deps[i];
    if (sys2(SYS_SVC_READY, U_HEAP + 512, g_tpm_mode ? g_aosk_cur_gen : g_sb_seq) <= 0) return 4;

    for (;;) {
        u64 rdx = 0, pva = 0, sgen = 0, rtok = 0;
        i64 msg = cap_sys_recv(1, &rdx, &pva, &sgen, &rtok);
        if (msg < 0) continue;
        u16 op = (u16)(msg & 0xffffu);
        u16 plen = (u16)((msg >> 32) & 0xffffu);
        if (!pva) {
            send_env_reply(rtok, op, CAP_ERR_ARG, OUTCOME_CLEAN_NONE, 0, 0, 0);
            continue;
        }
        const struct cap_ipc_env *env = (const struct cap_ipc_env *)(uintptr_t)pva;
        const u8 *pl = (const u8 *)(uintptr_t)(pva + 72);
        u64 op_id = env->arg3;
        if (env->magic != CAP_IPC_MAGIC_LE || env->version != 1 || env->opcode != op || plen > 4024u) {
            (void)sys2(SYS_MEM_UNMAP, pva, 1);
            send_env_reply(rtok, op, CAP_ERR_ARG, OUTCOME_CLEAN_NONE, op_id, 0, 0);
            continue;
        }

        u32 src_dom = (u32)(rdx >> 32);

        if (op == OP_FS_CREATE) {
            if (src_dom != DOM_INIT && src_dom != DOM_ALIEN_PIC) {
                (void)sys2(SYS_MEM_UNMAP, pva, 1);
                send_env_reply(rtok, op, CAP_ERR_PERM, OUTCOME_CLEAN_NONE, op_id, 0, 0);
                continue;
            }
            if (g_store_halted) {
                (void)sys2(SYS_MEM_UNMAP, pva, 1);
                send_env_reply(rtok, op, CAP_ERR_DEV_FAULT, OUTCOME_CLEAN_NONE, op_id, 0, 0);
                continue;
            }
            u64 sid = u_g64(pl, 0);
            u32 cls = u_g32(pl, 8);
            u32 sinks = u_g32(pl, 12);
            u16 path_len = u_g16(pl, 16);
            u16 data_len = u_g16(pl, 18);
            if (sid != 3ull || path_len == 0 || path_len > 63 || data_len > 1024 || 20u + path_len + data_len != plen) {
                (void)sys2(SYS_MEM_UNMAP, pva, 1);
                send_env_reply(rtok, op, CAP_ERR_ARG, OUTCOME_CLEAN_NONE, op_id, 0, 0);
                continue;
            }
            if (find_obj(sid, pl + 20, path_len) != 0) {
                (void)sys2(SYS_MEM_UNMAP, pva, 1);
                send_env_reply(rtok, op, CAP_ERR_EXIST, OUTCOME_CLEAN_NONE, op_id, 0, 0);
                continue;
            }
            struct fs_obj *slot = 0;
            for (u32 i = 0; i < MAX_OBJS; ++i)
                if (!g_objs[i].used) {
                    slot = &g_objs[i];
                    break;
                }
            if (!slot) {
                (void)sys2(SYS_MEM_UNMAP, pva, 1);
                send_env_reply(rtok, op, CAP_ERR_QUOTA, OUTCOME_CLEAN_NONE, op_id, 0, 0);
                continue;
            }
            static struct fs_obj cand;
            u_memset(&cand, 0, sizeof cand);
            cand.used = 1;
            cand.space_id = sid;
            cand.obj_id = g_sp3_next_oid;
            cand.obj_ver = 1;
            cand.obj_meta_epoch = 1;
            cand.size = data_len;
            cand.conf_cls = cls ? cls : 1u;
            cand.allowed_sinks = sinks ? sinks : 31u;
            cand.label_len = path_len;
            u_memcpy(cand.label, pl + 20, path_len);
            cand.data_len = data_len;
            u_memcpy(cand.data, pl + 20 + path_len, data_len);
            aosb1_leaf_cid(cand.data, cand.data_len, cand.cid);
            (void)sys2(SYS_MEM_UNMAP, pva, 1);

            if (sys3(SYS_CAP32_OP, CAP32_OP_SPACE_MUT_BEGIN, 3ull, 0ull) < 0) {
                send_env_reply(rtok, op, CAP_ERR_DEV_FAULT, OUTCOME_CLEAN_NONE, op_id, 0, 0);
                continue;
            }
            u16 perr = g_tpm_mode ? aosk_persist_object(slot, &cand) : persist_sp3_create(slot, &cand);
            (void)sys3(SYS_CAP32_OP, CAP32_OP_SPACE_MUT_END, 3ull, 0ull);
            if (perr != CAP_ERR_OK) {
                u64 outc = (perr == CAP_ERR_LIMIT) ? OUTCOME_CLEAN_NONE : OUTCOME_ISSUED_INDETERMINATE;
                send_env_reply(rtok, op, perr, outc, op_id, 0, 0);
                continue;
            }
            u8 rep[48];
            u_p64(rep, 0, slot->obj_id);
            u_p64(rep, 8, slot->obj_ver);
            u_memcpy(rep + 16, slot->cid, 32);
            send_env_reply(rtok, op, CAP_ERR_OK, OUTCOME_COMMITTED, op_id, 48u, rep);
            continue;
        }

        if (op == OP_FS_STAT) {
            if (plen < 12u) {
                (void)sys2(SYS_MEM_UNMAP, pva, 1);
                send_env_reply(rtok, op, CAP_ERR_ARG, OUTCOME_CLEAN_NONE, op_id, 0, 0);
                continue;
            }
            u64 sid = u_g64(pl, 0);
            u16 path_len = u_g16(pl, 8);
            if (sid == 2ull) {
                (void)sys2(SYS_MEM_UNMAP, pva, 1);
                send_env_reply(rtok, op, CAP_ERR_RIGHTS, OUTCOME_CLEAN_NONE, op_id, 0, 0);
                continue;
            }
            struct fs_obj *o = (12u + path_len == plen) ? find_obj(sid, pl + 12, path_len) : 0;
            (void)sys2(SYS_MEM_UNMAP, pva, 1);
            if (!o) {
                send_env_reply(rtok, op, CAP_ERR_ENOENT, OUTCOME_CLEAN_NONE, op_id, 0, 0);
                continue;
            }
            u8 rep[56];
            u_p64(rep, 0, o->obj_id);
            u_p64(rep, 8, o->size);
            u_p64(rep, 16, o->obj_ver);
            u_memcpy(rep + 24, o->cid, 32);
            send_env_reply(rtok, op, CAP_ERR_OK, OUTCOME_CLEAN_NONE, op_id, 56u, rep);
            continue;
        }

        if (op == OP_FS_READ) {
            if (plen < 12u) {
                (void)sys2(SYS_MEM_UNMAP, pva, 1);
                send_env_reply(rtok, op, CAP_ERR_ARG, OUTCOME_CLEAN_NONE, op_id, 0, 0);
                continue;
            }
            u64 sid = u_g64(pl, 0);
            u16 path_len = u_g16(pl, 8);
            if (sid == 2ull) {
                (void)sys2(SYS_MEM_UNMAP, pva, 1);
                send_env_reply(rtok, op, CAP_ERR_RIGHTS, OUTCOME_CLEAN_NONE, op_id, 0, 0);
                continue;
            }
            struct fs_obj *o = (12u + path_len == plen) ? find_obj(sid, pl + 12, path_len) : 0;
            (void)sys2(SYS_MEM_UNMAP, pva, 1);
            if (!o) {
                send_env_reply(rtok, op, CAP_ERR_ENOENT, OUTCOME_CLEAN_NONE, op_id, 0, 0);
                continue;
            }
            static u8 rep[4 + 1536];
            u_p16(rep, 0, o->data_len);
            u_p16(rep, 2, 0u);
            u_memcpy(rep + 4, o->data, o->data_len);
            send_env_reply(rtok, op, CAP_ERR_OK, OUTCOME_CLEAN_NONE, op_id, (u16)(4u + o->data_len), rep);
            continue;
        }

        if (op == OP_FS_LIST) {
            if (plen != 8u) {
                (void)sys2(SYS_MEM_UNMAP, pva, 1);
                send_env_reply(rtok, op, CAP_ERR_ARG, OUTCOME_CLEAN_NONE, op_id, 0, 0);
                continue;
            }
            u64 sid = u_g64(pl, 0);
            (void)sys2(SYS_MEM_UNMAP, pva, 1);
            if (sid == 2ull) {
                send_env_reply(rtok, op, CAP_ERR_RIGHTS, OUTCOME_CLEAN_NONE, op_id, 0, 0);
                continue;
            }
            static u8 lrep[2048];
            u32 cnt = 0;
            size_t lp = 8u;
            for (u32 i = 0; i < MAX_OBJS; ++i) {
                if (!g_objs[i].used || g_objs[i].space_id != sid) continue;
                size_t esz = 68u + g_objs[i].label_len;
                if (lp + esz > sizeof lrep) break;
                u_p64(lrep, lp + 0, g_objs[i].obj_id);
                u_p64(lrep, lp + 8, g_objs[i].obj_ver);
                u_p64(lrep, lp + 16, g_objs[i].size);
                u_p32(lrep, lp + 24, g_objs[i].conf_cls);
                u_p32(lrep, lp + 28, g_objs[i].obj_meta_epoch);
                u_p16(lrep, lp + 32, g_objs[i].label_len);
                u_p16(lrep, lp + 34, 0u);
                u_memcpy(lrep + lp + 36, g_objs[i].cid, 32);
                u_memcpy(lrep + lp + 68, g_objs[i].label, g_objs[i].label_len);
                lp += esz;
                cnt++;
            }
            u_p32(lrep, 0, cnt);
            u_p32(lrep, 4, 0u);
            send_env_reply(rtok, op, CAP_ERR_OK, OUTCOME_CLEAN_NONE, op_id, (u16)lp, lrep);
            continue;
        }

        if (op == OP_FS_BROKER_FETCH) {
            if (src_dom != DOM_KERNEL) {
                (void)sys2(SYS_MEM_UNMAP, pva, 1);
                send_env_reply(rtok, op, CAP_ERR_PERM, OUTCOME_CLEAN_NONE, op_id, 0, 0);
                continue;
            }
            if (plen != 56u) {
                (void)sys2(SYS_MEM_UNMAP, pva, 1);
                send_env_reply(rtok, op, CAP_ERR_ARG, OUTCOME_CLEAN_NONE, op_id, 0, 0);
                continue;
            }
            u64 sid = u_g64(pl, 0);
            u64 oid = u_g64(pl, 8);
            u64 over = u_g64(pl, 16);
            u8 want_cid[32];
            u_memcpy(want_cid, pl + 24, 32);
            (void)sys2(SYS_MEM_UNMAP, pva, 1);

            if (sid != 2ull) {
                send_env_reply(rtok, op, CAP_ERR_RIGHTS, OUTCOME_CLEAN_NONE, op_id, 0, 0);
                continue;
            }
            i64 sep = sys3(SYS_CAP32_OP, CAP32_OP_SNAPSHOT_SPACE_EPOCH, 2ull, 0ull);
            if (sep < 0) {
                send_env_reply(rtok, op, CAP_ERR_STATE, OUTCOME_CLEAN_NONE, op_id, 0, 0);
                continue;
            }
            struct fs_obj *found = 0;
            for (u32 i = 0; i < MAX_OBJS; ++i) {
                if (g_objs[i].used && g_objs[i].space_id == 2ull && g_objs[i].obj_id == oid) {
                    found = &g_objs[i];
                    break;
                }
            }
            if (!found) {
                send_env_reply(rtok, op, CAP_ERR_ENOENT, OUTCOME_CLEAN_NONE, op_id, 0, 0);
                continue;
            }
            if (found->obj_ver != over || !u_memeq(found->cid, want_cid, 32)) {
                send_env_reply(rtok, op, CAP_ERR_STALE, OUTCOME_CLEAN_NONE, op_id, 0, 0);
                continue;
            }
            if (found->data_len > 1384u) {
                send_env_reply(rtok, op, CAP_ERR_SIZE, OUTCOME_CLEAN_NONE, op_id, 0, 0);
                continue;
            }
            static u8 brep[28 + 1384];
            u_p32(brep, 0, found->conf_cls);
            u_p32(brep, 4, 0u); /* origin_foreign = 0 */
            u_p32(brep, 8, found->allowed_sinks);
            u_p32(brep, 12, found->obj_meta_epoch);
            u_p16(brep, 16, found->data_len);
            u_p16(brep, 18, 0u);
            u_p64(brep, 20, (u64)sep);
            u_memcpy(brep + 28, found->data, found->data_len);
            send_env_reply(rtok, op, CAP_ERR_OK, OUTCOME_CLEAN_NONE, op_id, (u16)(28u + found->data_len), brep);
            continue;
        }

        if (op == OP_FS_PICKER_LIST) {
            if (plen != 8u) {
                (void)sys2(SYS_MEM_UNMAP, pva, 1);
                send_env_reply(rtok, op, CAP_ERR_ARG, OUTCOME_CLEAN_NONE, op_id, 0, 0);
                continue;
            }
            u64 sid = u_g64(pl, 0);
            (void)sys2(SYS_MEM_UNMAP, pva, 1);
            if (src_dom != DOM_DISPLAY || sid != 2ull) {
                send_env_reply(rtok, op, CAP_ERR_PERM, OUTCOME_CLEAN_NONE, op_id, 0, 0);
                continue;
            }
            i64 sep = sys3(SYS_CAP32_OP, CAP32_OP_SNAPSHOT_SPACE_EPOCH, 2ull, 0ull);
            if (sep < 0) {
                send_env_reply(rtok, op, CAP_ERR_STATE, OUTCOME_CLEAN_NONE, op_id, 0, 0);
                continue;
            }
            static u8 prep[2048];
            u32 cnt = 0;
            size_t lp = 16u;
            for (u32 i = 0; i < MAX_OBJS; ++i) {
                if (!g_objs[i].used || g_objs[i].space_id != 2ull) continue;
                size_t esz = 68u + g_objs[i].label_len;
                if (lp + esz > sizeof prep) break;
                u_p64(prep, lp + 0, g_objs[i].obj_id);
                u_p64(prep, lp + 8, g_objs[i].obj_ver);
                u_p64(prep, lp + 16, g_objs[i].size);
                u_p32(prep, lp + 24, g_objs[i].conf_cls);
                u_p32(prep, lp + 28, g_objs[i].obj_meta_epoch);
                u_p16(prep, lp + 32, g_objs[i].label_len);
                u_p16(prep, lp + 34, 0u);
                u_memcpy(prep + lp + 36, g_objs[i].cid, 32);
                u_memcpy(prep + lp + 68, g_objs[i].label, g_objs[i].label_len);
                lp += esz;
                cnt++;
            }
            u_p64(prep, 0, (u64)sep);
            u_p32(prep, 8, cnt);
            u_p32(prep, 12, 0u);
            send_env_reply(rtok, op, CAP_ERR_OK, OUTCOME_CLEAN_NONE, op_id, (u16)lp, prep);
            continue;
        }

        if (op == OP_UI_CONSENT_TICKET_NOTIFY) {
            if (src_dom != DOM_DISPLAY) {
                (void)sys2(SYS_MEM_UNMAP, pva, 1);
                send_env_reply(rtok, op, CAP_ERR_PERM, OUTCOME_CLEAN_NONE, op_id, 0, 0);
                continue;
            }
            if (plen != sizeof(struct cap32_mint_req)) {
                (void)sys2(SYS_MEM_UNMAP, pva, 1);
                send_env_reply(rtok, op, CAP_ERR_ARG, OUTCOME_CLEAN_NONE, op_id, 0, 0);
                continue;
            }
            struct cap32_mint_req *mreq = (struct cap32_mint_req *)(uintptr_t)(U_HEAP + 2048);
            u_memcpy(mreq, pl, sizeof *mreq);
            (void)sys2(SYS_MEM_UNMAP, pva, 1);

            if (mreq->space_id != 2ull) {
                send_env_reply(rtok, op, CAP_ERR_RIGHTS, OUTCOME_CLEAN_NONE, op_id, 0, 0);
                continue;
            }
            struct fs_obj *found = 0;
            for (u32 i = 0; i < MAX_OBJS; ++i) {
                if (g_objs[i].used && g_objs[i].space_id == 2ull && g_objs[i].obj_id == mreq->obj_id) {
                    found = &g_objs[i];
                    break;
                }
            }
            if (!found) {
                send_env_reply(rtok, op, CAP_ERR_ENOENT, OUTCOME_CLEAN_NONE, op_id, 0, 0);
                continue;
            }
            if (found->obj_ver != mreq->obj_ver || found->obj_meta_epoch != mreq->obj_meta_epoch ||
                !u_memeq(found->cid, mreq->photo_cid, 32)) {
                send_env_reply(rtok, op, CAP_ERR_STALE, OUTCOME_CLEAN_NONE, op_id, 0, 0);
                continue;
            }
            i64 h = sys3(SYS_CAP32_OP, CAP32_OP_MINT, U_HEAP + 2048, 0ull);
            if (h < 0) {
                u16 cerr = CAP_ERR_PERM;
                if (h == AOS_EAGAIN) cerr = CAP_ERR_STATE;
                else if (h == AOS_EREVOKED) cerr = CAP_ERR_REVOKED;
                else if (h == AOS_ESTALE) cerr = CAP_ERR_STALE;
                else if (h == AOS_ENOMEM) cerr = CAP_ERR_LIMIT;
                send_env_reply(rtok, op, cerr, OUTCOME_CLEAN_NONE, op_id, 0, 0);
                continue;
            }
            u8 hrep[8];
            u_p64(hrep, 0, (u64)h);
            send_env_reply(rtok, op, CAP_ERR_OK, OUTCOME_COMMITTED, op_id, 8u, hrep);
            continue;
        }

        (void)sys2(SYS_MEM_UNMAP, pva, 1);
        send_env_reply(rtok, op, CAP_ERR_NOSYS, OUTCOME_CLEAN_NONE, op_id, 0, 0);
    }
}
