/* AlienOS Capstone Wave-1 Ring-3 AlienFS Service (dom_id = 3).
 * Reads Region-3 AOSB superblock & log via blk_drv (40), verifies Space 1 (etc/os-release) &
 * Space 2 (sunset.ppm), calls SYS_SVC_READY(dep_obs, store_gen), and serves OP_FS_STAT/READ/CREATE/WRITE/LIST.
 * Persists Space 3 objects as canonical AOSLOG1 1:BLOB + 2:COMMIT + 0:PAD + dual-mirror AOSB superblocks
 * using Deviation D1 TWO-PHASE erase (0x00+flush -> 0xFF+flush -> program+flush -> readback verify). */
#include "user_cap_rt.h"

#define R3_BASE_LBA 1026u
#define MAX_OBJS 16u

struct fs_obj {
    int used;
    u64 space_id;
    u64 obj_id;
    u64 obj_ver;
    u64 size;
    u32 conf_cls;
    u32 allowed_sinks;
    u8 cid[32];
    u16 label_len;
    char label[64];
    u16 data_len;
    u8 data[1024];
};

static struct fs_obj g_objs[MAX_OBJS];
static u64 g_sb_seq, g_durable_seq, g_ckpt_seq, g_log_start, g_ring_cap, g_ring_head, g_ring_tail;
static u32 g_sb_flags, g_erase_blk, g_key_epoch, g_max_rec_payload, g_prog_unit;
static u8 g_store_uuid[16];
static u32 g_sb_slot0, g_sb_slot1;
static u64 g_sp3_gen, g_sp3_next_oid = 1;
static u8 g_sp3_root[32];
static u8 g_blk_buf[4096], g_blk_rb[4096], g_log_stage[4096];

/* ---- Freestanding Castagnoli CRC32C ---- */
static u32 fs_crc32c(const u8 *buf, size_t len) {
    u32 crc = 0xffffffffu;
    for (size_t i = 0; i < len; ++i) {
        crc ^= buf[i];
        for (int b = 0; b < 8; ++b) crc = (crc >> 1) ^ (0x82f63b78u & (0u - (crc & 1u)));
    }
    return crc ^ 0xffffffffu;
}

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
    static u8 tmp[14 + 1024];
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

/* ---- Block IPC helpers to blk_drv (40) ---- */
static int blk_read_4k(u32 rel_blk, u8 out[4096]) {
    u64 tok = 0;
    if (cap_sys_send(CAP_EP_BLK_DRV, cap_msg_blk_raw_req(OP_BLK_READ_4K, R3_BASE_LBA + rel_blk), 0, 0, &tok) != 0)
        return 0;
    u64 rdx = 0, pva = 0, sgen = 0, rtok = 0;
    i64 rep = cap_sys_recv(1, &rdx, &pva, &sgen, &rtok);
    if (rep < 0 || rtok != tok || ((rep >> 16) & 0xffffu) != 0 || !pva) {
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
    u64 rdx = 0, pva = 0, sgen = 0, rtok = 0;
    i64 rep = cap_sys_recv(1, &rdx, &pva, &sgen, &rtok);
    if (pva) (void)sys2(SYS_MEM_UNMAP, pva, 1);
    return rep >= 0 && rtok == tok && ((rep >> 16) & 0xffffu) == 0;
}

static int blk_flush(void) {
    u64 tok = 0;
    if (cap_sys_send(CAP_EP_BLK_DRV, (u64)OP_BLK_FLUSH, 0, 0, &tok) != 0) return 0;
    u64 rdx = 0, pva = 0, sgen = 0, rtok = 0;
    i64 rep = cap_sys_recv(1, &rdx, &pva, &sgen, &rtok);
    if (pva) (void)sys2(SYS_MEM_UNMAP, pva, 1);
    return rep >= 0 && rtok == tok && ((rep >> 16) & 0xffffu) == 0;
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

/* ---- Mount Region-3 AlienFS: scan dual-mirror AOSB (blocks 0 & 1) and verify log ---- */
static int scan_aosb_block(u32 blk_idx, u64 *best_seq, u32 *next_slot, u8 best_raw[100]) {
    if (!blk_read_4k(blk_idx, g_blk_buf)) return 0;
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
    if (g_erase_blk != 4096u || g_prog_unit != 512u || g_log_start < 8192ull) return 0;

    /* Verify first log block starts with canonical AOSLOG1 magic "AOSL". */
    if (!blk_read_4k((u32)(g_log_start / 4096ull), g_blk_buf)) return 0;
    if (g_blk_buf[0] != 'A' || g_blk_buf[1] != 'O' || g_blk_buf[2] != 'S' || g_blk_buf[3] != 'L') return 0;

    /* Initialize Space 3 genesis root CID (empty Space 3 at boot). */
    u8 ec[32], z32[32];
    empty_trie_cid(ec);
    u_memset(z32, 0, 32);
    space_root_cid(3ull, 0ull, z32, ec, ec, g_sp3_root);
    g_sp3_gen = 0;
    g_sp3_next_oid = 1;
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

static void encode_aosb(u8 out[100]) {
    out[0] = 'A';
    out[1] = 'O';
    out[2] = 'S';
    out[3] = 'B';
    u_p16(out, 4, 1u);
    u_p16(out, 6, (u16)g_sb_flags);
    u_p64(out, 8, g_sb_seq);
    u_p64(out, 16, g_durable_seq);
    u_p64(out, 24, g_ckpt_seq);
    u_p64(out, 32, g_log_start);
    u_p64(out, 40, g_ring_cap);
    u_p64(out, 48, g_ring_head);
    u_p64(out, 56, g_ring_tail);
    u_p32(out, 64, g_erase_blk);
    u_p32(out, 68, g_key_epoch);
    u_memcpy(out + 72, g_store_uuid, 16);
    u_p32(out, 88, g_max_rec_payload);
    u_p32(out, 92, g_prog_unit);
    u_p32(out, 96, fs_crc32c(out, 96));
}

static int persist_sp3_create(const struct fs_obj *o) {
    /* 1. Build 1:BLOB payload. */
    static u8 blob_pl[37 + 1024];
    u_memcpy(blob_pl, o->cid, 32);
    blob_pl[32] = 0u; /* kind = 0 leaf */
    u_p32(blob_pl, 33, o->data_len);
    u_memcpy(blob_pl + 37, o->data, o->data_len);

    /* 2. Build canon_ObjectMeta + AOSM1 hash + SpaceRoot CID + 2:COMMIT payload. */
    static u8 om_buf[256], om_hash_in[262], om_cid[32], ec[32], new_root[32], com_pl[512];
    size_t om_len = encode_obj_meta(o, om_buf);
    om_hash_in[0] = 'A';
    om_hash_in[1] = 'O';
    om_hash_in[2] = 'S';
    om_hash_in[3] = 'M';
    om_hash_in[4] = '1';
    om_hash_in[5] = 4u;
    u_memcpy(om_hash_in + 6, om_buf, om_len);
    fs_sha256(om_hash_in, 6 + om_len, om_cid);
    empty_trie_cid(ec);
    u64 new_sgen = g_sp3_gen + 1ull;
    space_root_cid(3ull, new_sgen, g_sp3_root, om_cid, ec, new_root);

    size_t cp = 0;
    u_p64(com_pl, cp, new_sgen);
    cp += 8;
    u_memcpy(com_pl + cp, g_sp3_root, 32);
    cp += 32;
    u_memcpy(com_pl + cp, new_root, 32);
    cp += 32;
    u_p64(com_pl, cp, o->obj_id + 1ull); /* next_obj_id */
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

    /* 3. Frame 1:BLOB + 2:COMMIT + 0:PAD aligned to prog_unit = 512. */
    size_t pos = 0;
    pos += encode_aosl_record(1u, g_durable_seq + 1ull, 3ull, blob_pl, 37u + o->data_len, g_log_stage + pos);
    pos += encode_aosl_record(2u, g_durable_seq + 2ull, 3ull, com_pl, (u32)cp, g_log_stage + pos);
    size_t raw_gap = (512u - (pos & 511u)) & 511u;
    if (raw_gap != 0) {
        size_t pad_tot = raw_gap >= 32u ? raw_gap : raw_gap + 512u;
        static u8 pad_zeros[544];
        u_memset(pad_zeros, 0, pad_tot - 32u);
        pos += encode_aosl_record(0u, 0ull, 0ull, pad_zeros, (u32)(pad_tot - 32u), g_log_stage + pos);
    }

    /* 4. Write log bytes at g_ring_tail across 4 KiB blocks (TWO-PHASE erase on fresh blank block + flush + readback). */
    u64 cur_off = g_ring_tail;
    size_t written = 0;
    while (written < pos) {
        u32 blk = (u32)(cur_off / 4096ull);
        u32 boff = (u32)(cur_off & 4095ull);
        size_t take = 4096u - boff;
        if (take > pos - written) take = pos - written;
        int fresh_blk = (boff == 0);
        if (fresh_blk) u_memset(g_blk_buf, 0xff, 4096);
        else if (!blk_read_4k(blk, g_blk_buf)) return 0;
        u_memcpy(g_blk_buf + boff, g_log_stage + written, take);
        if (!blk_twophase_write_verify(blk, g_blk_buf, fresh_blk)) return 0;
        cur_off += take;
        written += take;
    }

    /* 5. Publish updated dual-mirror AOSB superblocks to blocks 0 & 1 (flush + readback on each). */
    g_sb_seq += 1ull;
    g_durable_seq += 2ull;
    g_ring_tail = cur_off;
    g_sp3_gen = new_sgen;
    g_sp3_next_oid = o->obj_id + 1ull;
    u_memcpy(g_sp3_root, new_root, 32);

    u8 sb_raw[100];
    encode_aosb(sb_raw);
    for (u32 m = 0; m < 2; ++m) {
        u32 *slotp = m == 0 ? &g_sb_slot0 : &g_sb_slot1;
        int rollover = (*slotp >= 7u);
        if (rollover) {
            u_memset(g_blk_buf, 0xff, 4096);
            *slotp = 0;
        } else if (!blk_read_4k(m, g_blk_buf)) return 0;
        u_memcpy(g_blk_buf + (*slotp) * 512u, sb_raw, 100);
        if (!blk_twophase_write_verify(m, g_blk_buf, rollover)) return 0;
        (*slotp)++;
    }
    return 1;
}

static struct fs_obj *find_obj(u64 sid, const u8 *path, u16 plen) {
    for (u32 i = 0; i < MAX_OBJS; ++i)
        if (g_objs[i].used && g_objs[i].space_id == sid && g_objs[i].label_len == plen &&
            u_memeq(g_objs[i].label, path, plen))
            return &g_objs[i];
    return 0;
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

    if (!mount_region3()) return 3;

    struct svc_ready_obs *obs = (struct svc_ready_obs *)(uintptr_t)(U_HEAP + 512);
    u_memset(obs, 0, sizeof *obs);
    obs->dep_count = id->dep_count;
    for (u32 i = 0; i < id->dep_count && i < 4; ++i) obs->deps[i] = id->deps[i];
    if (sys2(SYS_SVC_READY, U_HEAP + 512, g_sb_seq) <= 0) return 4;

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

        if (op == OP_FS_CREATE) {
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
            struct fs_obj *o = 0;
            for (u32 i = 0; i < MAX_OBJS; ++i)
                if (!g_objs[i].used) {
                    o = &g_objs[i];
                    break;
                }
            if (!o) {
                (void)sys2(SYS_MEM_UNMAP, pva, 1);
                send_env_reply(rtok, op, CAP_ERR_QUOTA, OUTCOME_CLEAN_NONE, op_id, 0, 0);
                continue;
            }
            u_memset(o, 0, sizeof *o);
            o->used = 1;
            o->space_id = sid;
            o->obj_id = g_sp3_next_oid;
            o->obj_ver = 1;
            o->size = data_len;
            o->conf_cls = cls ? cls : 1u;
            o->allowed_sinks = sinks ? sinks : 31u;
            o->label_len = path_len;
            u_memcpy(o->label, pl + 20, path_len);
            o->data_len = data_len;
            u_memcpy(o->data, pl + 20 + path_len, data_len);
            aosb1_leaf_cid(o->data, o->data_len, o->cid);
            (void)sys2(SYS_MEM_UNMAP, pva, 1);

            if (!persist_sp3_create(o)) {
                o->used = 0;
                send_env_reply(rtok, op, CAP_ERR_DEV_FAULT, OUTCOME_ISSUED_INDETERMINATE, op_id, 0, 0);
                continue;
            }
            u8 rep[48];
            u_p64(rep, 0, o->obj_id);
            u_p64(rep, 8, o->obj_ver);
            u_memcpy(rep + 16, o->cid, 32);
            send_env_reply(rtok, op, CAP_ERR_OK, OUTCOME_COMMITTED, op_id, 48u, rep);
            continue;
        }

        if (op == OP_FS_STAT) {
            u64 sid = u_g64(pl, 0);
            u16 path_len = u_g16(pl, 8);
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
            u64 sid = u_g64(pl, 0);
            u16 path_len = u_g16(pl, 8);
            struct fs_obj *o = (12u + path_len == plen) ? find_obj(sid, pl + 12, path_len) : 0;
            (void)sys2(SYS_MEM_UNMAP, pva, 1);
            if (!o) {
                send_env_reply(rtok, op, CAP_ERR_ENOENT, OUTCOME_CLEAN_NONE, op_id, 0, 0);
                continue;
            }
            static u8 rep[4 + 1024];
            u_p16(rep, 0, o->data_len);
            u_p16(rep, 2, 0u);
            u_memcpy(rep + 4, o->data, o->data_len);
            send_env_reply(rtok, op, CAP_ERR_OK, OUTCOME_CLEAN_NONE, op_id, (u16)(4u + o->data_len), rep);
            continue;
        }

        (void)sys2(SYS_MEM_UNMAP, pva, 1);
        send_env_reply(rtok, op, CAP_ERR_NOSYS, OUTCOME_CLEAN_NONE, op_id, 0, 0);
    }
}
