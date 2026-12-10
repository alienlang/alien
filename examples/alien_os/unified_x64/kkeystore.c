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
    while (n > 0 && ((uintptr_t)b & 7u) != 0) {
        *b++ = 0;
        n--;
    }
    volatile u64 *w = (volatile u64 *)b;
    while (n >= 8u) {
        *w++ = 0ULL;
        n -= 8u;
    }
    b = (volatile u8 *)w;
    while (n > 0) {
        *b++ = 0;
        n--;
    }
}
static void ks_cpy(void *dst, const void *src, u64 n) {
    if (n > 0) memcpy(dst, src, (size_t)n);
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
static inline u16 ks_le16(const u8 *p) { u16 v; __builtin_memcpy(&v, p, 2); return v; }
static inline u32 ks_le32(const u8 *p) { u32 v; __builtin_memcpy(&v, p, 4); return v; }
static inline u64 ks_le64(const u8 *p) { u64 v; __builtin_memcpy(&v, p, 8); return v; }
static inline void ks_wr_le16(u8 *p, u16 v) { __builtin_memcpy(p, &v, 2); }
static inline void ks_wr_le32(u8 *p, u32 v) { __builtin_memcpy(p, &v, 4); }
static inline void ks_wr_le64(u8 *p, u64 v) { __builtin_memcpy(p, &v, 8); }

/* --- Constant-Time 4-Block Bitsliced AES-256 (Boyar-Peralta S-box, SWAR ortho, zero tables/SSE/AVX) --- */
static inline u64 rotr64(u64 x, unsigned n) { return (x >> n) | (x << (64u - n)); }

#define KS_SWAPMOVE(a, b, mask, shift) do { \
    u64 _t = (((a) >> (shift)) ^ (b)) & (mask); \
    (a) ^= (_t << (shift)); \
    (b) ^= _t; \
} while (0)

static inline void aes_ortho4(u64 q[8]) {
    KS_SWAPMOVE(q[0], q[1], 0x5555555555555555ULL, 1);
    KS_SWAPMOVE(q[2], q[3], 0x5555555555555555ULL, 1);
    KS_SWAPMOVE(q[4], q[5], 0x5555555555555555ULL, 1);
    KS_SWAPMOVE(q[6], q[7], 0x5555555555555555ULL, 1);
    KS_SWAPMOVE(q[0], q[2], 0x3333333333333333ULL, 2);
    KS_SWAPMOVE(q[1], q[3], 0x3333333333333333ULL, 2);
    KS_SWAPMOVE(q[4], q[6], 0x3333333333333333ULL, 2);
    KS_SWAPMOVE(q[5], q[7], 0x3333333333333333ULL, 2);
    KS_SWAPMOVE(q[0], q[4], 0x0F0F0F0F0F0F0F0FULL, 4);
    KS_SWAPMOVE(q[1], q[5], 0x0F0F0F0F0F0F0F0FULL, 4);
    KS_SWAPMOVE(q[2], q[6], 0x0F0F0F0F0F0F0F0FULL, 4);
    KS_SWAPMOVE(q[3], q[7], 0x0F0F0F0F0F0F0F0FULL, 4);
}

/* Pack 4 AES blocks into 8 row-major bit-planes: pos(row, col, blk) = 16*row + 4*col + blk. */
static inline void aes_pack4(const u8 b0[16], const u8 b1[16], const u8 b2[16], const u8 b3[16], u64 q[8]) {
    q[0] = ks_le64(b0);     q[1] = ks_le64(b1);     q[2] = ks_le64(b2);     q[3] = ks_le64(b3);
    q[4] = ks_le64(b0 + 8); q[5] = ks_le64(b1 + 8); q[6] = ks_le64(b2 + 8); q[7] = ks_le64(b3 + 8);
    aes_ortho4(q);
    for (int b = 0; b < 8; b++) {
        u64 x = q[b], t;
        t = ((x >> 16) ^ x) & 0x00000000FFFF0000ULL; x ^= t ^ (t << 16);
        t = ((x >> 8)  ^ x) & 0x0000FF000000FF00ULL; x ^= t ^ (t << 8);
        t = ((x >> 4)  ^ x) & 0x00F000F000F000F0ULL; x ^= t ^ (t << 4);
        q[b] = x;
    }
}

static inline void aes_unpack4_planes(u64 q[8]) {
    for (int b = 0; b < 8; b++) {
        u64 x = q[b], t;
        t = ((x >> 4)  ^ x) & 0x00F000F000F000F0ULL; x ^= t ^ (t << 4);
        t = ((x >> 8)  ^ x) & 0x0000FF000000FF00ULL; x ^= t ^ (t << 8);
        t = ((x >> 16) ^ x) & 0x00000000FFFF0000ULL; x ^= t ^ (t << 16);
        q[b] = x;
    }
    aes_ortho4(q);
}

static inline void aes_unpack4(u64 q[8], u8 b0[16], u8 b1[16], u8 b2[16], u8 b3[16]) {
    aes_unpack4_planes(q);
    ks_wr_le64(b0, q[0]); ks_wr_le64(b0 + 8, q[4]);
    ks_wr_le64(b1, q[1]); ks_wr_le64(b1 + 8, q[5]);
    ks_wr_le64(b2, q[2]); ks_wr_le64(b2 + 8, q[6]);
    ks_wr_le64(b3, q[3]); ks_wr_le64(b3 + 8, q[7]);
}

/* Pack 4 x 32-bit counters into column 0 (pos(row, 0, blk) = 16*row + blk) of 8 bit-planes. */
static inline void aes_pack4_col0(u32 c0, u32 c1, u32 c2, u32 c3, u64 q[8]) {
    u64 cs[4] = { c0, c1, c2, c3 };
    u64 x[4];
    for (int k = 0; k < 4; k++) {
        u64 t = ((cs[k] & 0xFFFF0000ULL) << 16) | (cs[k] & 0x0000FFFFULL);
        x[k] = ((t & 0x0000FF000000FF00ULL) << 8) | (t & 0x000000FF000000FFULL);
    }
    KS_SWAPMOVE(x[0], x[1], 0x5555555555555555ULL, 1);
    KS_SWAPMOVE(x[2], x[3], 0x5555555555555555ULL, 1);
    KS_SWAPMOVE(x[0], x[2], 0x3333333333333333ULL, 2);
    KS_SWAPMOVE(x[1], x[3], 0x3333333333333333ULL, 2);
    for (int b = 0; b < 4; b++) {
        q[b]     = x[b] & 0x000F000F000F000FULL;
        q[b + 4] = (x[b] >> 4) & 0x000F000F000F000FULL;
    }
}

/* Boyar-Peralta (2010/2012) constant-time AES S-box across 64 bytes (4 AES blocks) in parallel,
 * returning S(x) ^ 0x63 so the 4 affine NOT gates fold into precomputed round keys rk[1..14]. */
static inline void aes_sbox_bs_no_aff(u64 *q0, u64 *q1, u64 *q2, u64 *q3,
                                      u64 *q4, u64 *q5, u64 *q6, u64 *q7) {
    u64 U0 = *q7, U1 = *q6, U2 = *q5, U3 = *q4;
    u64 U4 = *q3, U5 = *q2, U6 = *q1, U7 = *q0;
    u64 y14 = U3 ^ U5, y13 = U0 ^ U6, y9 = U0 ^ U3, y8 = U0 ^ U5;
    u64 t0 = U1 ^ U2, y1 = t0 ^ U7, y4 = y1 ^ U3, y12 = y13 ^ y14;
    u64 y2 = y1 ^ U0, y5 = y1 ^ U6, y3 = y5 ^ y8, t1 = U4 ^ y12;
    u64 y15 = t1 ^ U5, y20 = t1 ^ U1, y6 = y15 ^ U7, y10 = y15 ^ t0;
    u64 y11 = y20 ^ y9, y7 = U7 ^ y11, y17 = y10 ^ y11, y19 = y10 ^ y8;
    u64 y16 = t0 ^ y11, y21 = y13 ^ y16, y18 = U0 ^ y16;

    u64 t2 = y12 & y15, t3 = y3 & y6, t4 = t3 ^ t2;
    u64 t5 = y4 & U7, t6 = t5 ^ t2, t7 = y13 & y16;
    u64 t8 = y5 & y1, t9 = t8 ^ t7, t10 = y2 & y7;
    u64 t11 = t10 ^ t7, t12 = y9 & y11, t13 = y14 & y17;
    u64 t14 = t13 ^ t12, t15 = y8 & y10, t16 = t15 ^ t12;
    u64 t17 = t4 ^ t14, t18 = t6 ^ t16, t19 = t9 ^ t14;
    u64 t20 = t11 ^ t16, t21 = t17 ^ y20, t22 = t18 ^ y19;
    u64 t23 = t19 ^ y21, t24 = t20 ^ y18;
    u64 t25 = t21 ^ t22, t26 = t21 & t23, t27 = t24 ^ t26;
    u64 t28 = t25 & t27, t29 = t28 ^ t22, t30 = t23 ^ t24;
    u64 t31 = t22 ^ t26, t32 = t31 & t30, t33 = t32 ^ t24;
    u64 t34 = t23 ^ t33, t35 = t27 ^ t33, t36 = t24 & t35;
    u64 t37 = t36 ^ t34, t38 = t27 ^ t36, t39 = t29 & t38;
    u64 t40 = t25 ^ t39;
    u64 t41 = t40 ^ t37, t42 = t29 ^ t33, t43 = t29 ^ t40;
    u64 t44 = t33 ^ t37, t45 = t42 ^ t41;

    u64 z0 = t44 & y15, z1 = t37 & y6, z2 = t33 & U7;
    u64 z3 = t43 & y16, z4 = t40 & y1, z5 = t29 & y7;
    u64 z6 = t42 & y11, z7 = t45 & y17, z8 = t41 & y10;
    u64 z9 = t44 & y12, z10 = t37 & y3, z11 = t33 & y4;
    u64 z12 = t43 & y13, z13 = t40 & y5, z14 = t29 & y2;
    u64 z15 = t42 & y9, z16 = t45 & y14, z17 = t41 & y8;

    u64 t46 = z15 ^ z16, t47 = z10 ^ z11, t48 = z5 ^ z13;
    u64 t49 = z9 ^ z10, t50 = z2 ^ z12, t51 = z2 ^ z5;
    u64 t52 = z7 ^ z8, t53 = z0 ^ z3, t54 = z6 ^ z7;
    u64 t55 = z16 ^ z17, t56 = z12 ^ t48, t57 = t50 ^ t53;
    u64 t58 = z4 ^ t46, t59 = z3 ^ t54, t60 = t46 ^ t57;
    u64 t61 = z14 ^ t57;
    u64 t62 = t52 ^ t58, t63 = t49 ^ t58;
    u64 t64 = z4 ^ t59, t65 = t61 ^ t62, t66 = z1 ^ t63;
    u64 s3 = t53 ^ t66;
    *q7 = t59 ^ t63;
    *q6 = t64 ^ s3;
    *q5 = t55 ^ (t64 ^ t65);
    *q4 = s3;
    *q3 = t51 ^ t66;
    *q2 = t47 ^ t65;
    *q1 = t56 ^ t62;
    *q0 = t48 ^ t60;
}

/* 2-step butterfly ShiftRows on a row-major bit-plane (row r = bits 16r..16r+15 rotated right by 4r). */
static inline u64 aes_shift_row_plane(u64 x) {
    x = (x & 0x0000FFFF0000FFFFULL)
      | ((x & 0xFFF00000FFF00000ULL) >> 4)
      | ((x & 0x000F0000000F0000ULL) << 12);
    u32 hi = __builtin_bswap32((u32)(x >> 32));
    hi = (hi << 16) | (hi >> 16);
    return (u64)(u32)x | ((u64)hi << 32);
}

typedef struct {
    u64 rk[15][8]; /* Pre-bitsliced round keys broadcast across all 4 block lanes, with 0x63 folded into rk[1..14]. */
} aes256_bs_rk_t;

static void aes256_expand_key_bs(const u8 key[32], aes256_bs_rk_t *out) {
    u8 rk[240];
    u8 t[4] = {0, 0, 0, 0};
    u64 qs[8] = {0, 0, 0, 0, 0, 0, 0, 0};
    u8 sb[4] = {0, 0, 0, 0};
    ks_cpy(rk, key, 32);
    u8 rcon = 1u;
    for (u32 i = 32; i < 240; i += 4) {
        ks_cpy(t, rk + i - 4, 4);
        if ((i & 31u) == 0u || (i & 31u) == 16u) {
            u32 w = ks_le32(t);
            u64 q0, q1, q2, q3, q4, q5, q6, q7;
            for (int b = 0; b < 8; b++) {
                qs[b] = (u64)(((w >> b) & 1u)
                            | (((w >> (8 + b)) & 1u) << 1)
                            | (((w >> (16 + b)) & 1u) << 2)
                            | (((w >> (24 + b)) & 1u) << 3));
            }
            q0 = qs[0]; q1 = qs[1]; q2 = qs[2]; q3 = qs[3];
            q4 = qs[4]; q5 = qs[5]; q6 = qs[6]; q7 = qs[7];
            aes_sbox_bs_no_aff(&q0, &q1, &q2, &q3, &q4, &q5, &q6, &q7);
            qs[0] = ~q0; qs[1] = ~q1; qs[2] = q2;  qs[3] = q3;
            qs[4] = q4;  qs[5] = ~q5; qs[6] = ~q6; qs[7] = q7;
            sb[0] = 0; sb[1] = 0; sb[2] = 0; sb[3] = 0;
            for (int b = 0; b < 8; b++) {
                u64 v = qs[b];
                sb[0] |= (u8)((v & 1u) << b);
                sb[1] |= (u8)(((v >> 1) & 1u) << b);
                sb[2] |= (u8)(((v >> 2) & 1u) << b);
                sb[3] |= (u8)(((v >> 3) & 1u) << b);
            }
            if ((i & 31u) == 0u) {
                t[0] = (u8)(sb[1] ^ rcon);
                t[1] = sb[2];
                t[2] = sb[3];
                t[3] = sb[0];
                u8 hi = (u8)(-(rcon >> 7));
                rcon = (u8)((rcon << 1) ^ (0x1Bu & hi));
            } else {
                t[0] = sb[0]; t[1] = sb[1]; t[2] = sb[2]; t[3] = sb[3];
            }
        }
        for (int j = 0; j < 4; j++) rk[i + j] = (u8)(rk[i - 32 + j] ^ t[j]);
    }
    for (int r = 0; r < 15; r++) {
        const u8 *p = rk + r * 16;
        aes_pack4(p, p, p, p, out->rk[r]);
        if (r >= 1) {
            out->rk[r][0] ^= ~0ULL;
            out->rk[r][1] ^= ~0ULL;
            out->rk[r][5] ^= ~0ULL;
            out->rk[r][6] ^= ~0ULL;
        }
    }
    ks_zero(t, sizeof t);
    ks_zero(qs, sizeof qs);
    ks_zero(sb, sizeof sb);
    ks_zero(rk, sizeof rk);
}

static inline void aes256_rounds_4blocks(const aes256_bs_rk_t *ks, u64 q[8]) {
    u64 q0 = q[0], q1 = q[1], q2 = q[2], q3 = q[3];
    u64 q4 = q[4], q5 = q[5], q6 = q[6], q7 = q[7];
    for (int r = 1; r <= 13; r++) {
        aes_sbox_bs_no_aff(&q0, &q1, &q2, &q3, &q4, &q5, &q6, &q7);
        q0 = aes_shift_row_plane(q0); q1 = aes_shift_row_plane(q1);
        q2 = aes_shift_row_plane(q2); q3 = aes_shift_row_plane(q3);
        q4 = aes_shift_row_plane(q4); q5 = aes_shift_row_plane(q5);
        q6 = aes_shift_row_plane(q6); q7 = aes_shift_row_plane(q7);
        u64 s0 = rotr64(q0, 16u), s1 = rotr64(q1, 16u), s2 = rotr64(q2, 16u), s3 = rotr64(q3, 16u);
        u64 s4 = rotr64(q4, 16u), s5 = rotr64(q5, 16u), s6 = rotr64(q6, 16u), s7 = rotr64(q7, 16u);
        u64 d0 = q0 ^ s0, d1 = q1 ^ s1, d2 = q2 ^ s2, d3 = q3 ^ s3;
        u64 d4 = q4 ^ s4, d5 = q5 ^ s5, d6 = q6 ^ s6, d7 = q7 ^ s7;
        const u64 *kr = ks->rk[r];
        q0 = (d7      ^ s0 ^ rotr64(d0, 32u)) ^ kr[0];
        q1 = (d0 ^ d7 ^ s1 ^ rotr64(d1, 32u)) ^ kr[1];
        q2 = (d1      ^ s2 ^ rotr64(d2, 32u)) ^ kr[2];
        q3 = (d2 ^ d7 ^ s3 ^ rotr64(d3, 32u)) ^ kr[3];
        q4 = (d3 ^ d7 ^ s4 ^ rotr64(d4, 32u)) ^ kr[4];
        q5 = (d4      ^ s5 ^ rotr64(d5, 32u)) ^ kr[5];
        q6 = (d5      ^ s6 ^ rotr64(d6, 32u)) ^ kr[6];
        q7 = (d6      ^ s7 ^ rotr64(d7, 32u)) ^ kr[7];
    }
    aes_sbox_bs_no_aff(&q0, &q1, &q2, &q3, &q4, &q5, &q6, &q7);
    const u64 *kr = ks->rk[14];
    q[0] = aes_shift_row_plane(q0) ^ kr[0]; q[1] = aes_shift_row_plane(q1) ^ kr[1];
    q[2] = aes_shift_row_plane(q2) ^ kr[2]; q[3] = aes_shift_row_plane(q3) ^ kr[3];
    q[4] = aes_shift_row_plane(q4) ^ kr[4]; q[5] = aes_shift_row_plane(q5) ^ kr[5];
    q[6] = aes_shift_row_plane(q6) ^ kr[6]; q[7] = aes_shift_row_plane(q7) ^ kr[7];
}

static void aes256_encrypt_4blocks_bs(const aes256_bs_rk_t *ks,
                                      const u8 in0[16], const u8 in1[16],
                                      const u8 in2[16], const u8 in3[16],
                                      u8 out0[16], u8 out1[16],
                                      u8 out2[16], u8 out3[16]) {
    u64 q[8];
    aes_pack4(in0, in1, in2, in3, q);
    for (int b = 0; b < 8; b++) q[b] ^= ks->rk[0][b];
    aes256_rounds_4blocks(ks, q);
    aes_unpack4(q, out0, out1, out2, out3);
    ks_zero(q, sizeof q);
}

static void aes256_encrypt_block_bs(const aes256_bs_rk_t *ks, const u8 in[16], u8 out[16]) {
    u8 dummy[16];
    aes256_encrypt_4blocks_bs(ks, in, in, in, in, out, dummy, dummy, dummy);
    ks_zero(dummy, sizeof dummy);
}

/* --- Constant-Time 5-Bit Spaced mulq Karatsuba 4-Block Aggregated POLYVAL (RFC 8452, zero tables/SSE/AVX) --- */
typedef unsigned __int128 ks_u128;
#define PV_M5   0x1084210842108421ULL
#define PV_M5_1 (PV_M5 << 1)
#define PV_M5_2 (PV_M5 << 2)
#define PV_M5_3 (PV_M5 << 3)
#define PV_M5_4 (PV_M5 << 4)

typedef struct { u64 y[5]; } pv5_limb_t;
typedef struct { pv5_limb_t yl, yh, ym; } pv5_key_t;

static inline void pv5_prep_limb(u64 y, pv5_limb_t *p) {
    p->y[0] = y & PV_M5;
    p->y[1] = y & PV_M5_1;
    p->y[2] = y & PV_M5_2;
    p->y[3] = y & PV_M5_3;
    p->y[4] = y & PV_M5_4;
}

static inline void pv5_prep_key(u64 yl, u64 yh, pv5_key_t *k) {
    pv5_prep_limb(yl, &k->yl);
    pv5_prep_limb(yh, &k->yh);
    pv5_prep_limb(yl ^ yh, &k->ym);
}

static inline void clmul64_5bit_ct(u64 a, const pv5_limb_t *b, u64 *lo_out, u64 *hi_out) {
    u64 a0 = a & PV_M5, a1 = a & PV_M5_1, a2 = a & PV_M5_2, a3 = a & PV_M5_3, a4 = a & PV_M5_4;
    ks_u128 z0 = ((ks_u128)a0 * b->y[0]) ^ ((ks_u128)a1 * b->y[4]) ^ ((ks_u128)a2 * b->y[3]) ^
                 ((ks_u128)a3 * b->y[2]) ^ ((ks_u128)a4 * b->y[1]);
    ks_u128 z1 = ((ks_u128)a0 * b->y[1]) ^ ((ks_u128)a1 * b->y[0]) ^ ((ks_u128)a2 * b->y[4]) ^
                 ((ks_u128)a3 * b->y[3]) ^ ((ks_u128)a4 * b->y[2]);
    ks_u128 z2 = ((ks_u128)a0 * b->y[2]) ^ ((ks_u128)a1 * b->y[1]) ^ ((ks_u128)a2 * b->y[0]) ^
                 ((ks_u128)a3 * b->y[4]) ^ ((ks_u128)a4 * b->y[3]);
    ks_u128 z3 = ((ks_u128)a0 * b->y[3]) ^ ((ks_u128)a1 * b->y[2]) ^ ((ks_u128)a2 * b->y[1]) ^
                 ((ks_u128)a3 * b->y[0]) ^ ((ks_u128)a4 * b->y[4]);
    ks_u128 z4 = ((ks_u128)a0 * b->y[4]) ^ ((ks_u128)a1 * b->y[3]) ^ ((ks_u128)a2 * b->y[2]) ^
                 ((ks_u128)a3 * b->y[1]) ^ ((ks_u128)a4 * b->y[0]);
    *lo_out = ((u64)z0 & PV_M5) | ((u64)z1 & PV_M5_1) | ((u64)z2 & PV_M5_2) |
              ((u64)z3 & PV_M5_3) | ((u64)z4 & PV_M5_4);
    *hi_out = ((u64)(z0 >> 64) & PV_M5_1) | ((u64)(z1 >> 64) & PV_M5_2) | ((u64)(z2 >> 64) & PV_M5_3) |
              ((u64)(z3 >> 64) & PV_M5_4) | ((u64)(z4 >> 64) & PV_M5);
}

static inline void pv5_mul_acc(u64 xl, u64 xh, const pv5_key_t *k,
                               u64 *c0, u64 *c1, u64 *c2, u64 *c3) {
    u64 lo0, lo1, hi0, hi1, mid0, mid1;
    clmul64_5bit_ct(xl, &k->yl, &lo0, &lo1);
    clmul64_5bit_ct(xh, &k->yh, &hi0, &hi1);
    clmul64_5bit_ct(xl ^ xh, &k->ym, &mid0, &mid1);
    mid0 ^= lo0 ^ hi0;
    mid1 ^= lo1 ^ hi1;
    *c0 ^= lo0;
    *c1 ^= lo1 ^ mid0;
    *c2 ^= hi0 ^ mid1;
    *c3 ^= hi1;
}

static inline void pv5_reduce(u64 c0, u64 c1, u64 c2, u64 c3, u64 *sl, u64 *sh) {
    /* Exact 2-step Montgomery reduction mod (x^128 + x^127 + x^126 + x^121 + 1). */
    c1 ^= (c0 << 63) ^ (c0 << 62) ^ (c0 << 57);
    c2 ^= c0 ^ (c0 >> 1) ^ (c0 >> 2) ^ (c0 >> 7);
    c2 ^= (c1 << 63) ^ (c1 << 62) ^ (c1 << 57);
    c3 ^= c1 ^ (c1 >> 1) ^ (c1 >> 2) ^ (c1 >> 7);
    *sl = c2;
    *sh = c3;
}

static inline void polyval_mul_pre(u64 *sl, u64 *sh, const pv5_key_t *k) {
    u64 c0 = 0, c1 = 0, c2 = 0, c3 = 0;
    pv5_mul_acc(*sl, *sh, k, &c0, &c1, &c2, &c3);
    pv5_reduce(c0, c1, c2, c3, sl, sh);
}

static void polyval_update_pre(u64 *sl, u64 *sh, const pv5_key_t hk[4], int has_h4,
                               const u8 *data, u64 len) {
    u64 off = 0;
    if (has_h4) {
        while (off + 64ULL <= len) {
            u64 c0 = 0, c1 = 0, c2 = 0, c3 = 0;
            pv5_mul_acc(*sl ^ ks_le64(data + off),      *sh ^ ks_le64(data + off + 8),  &hk[3], &c0, &c1, &c2, &c3);
            pv5_mul_acc(ks_le64(data + off + 16),       ks_le64(data + off + 24),       &hk[2], &c0, &c1, &c2, &c3);
            pv5_mul_acc(ks_le64(data + off + 32),       ks_le64(data + off + 40),       &hk[1], &c0, &c1, &c2, &c3);
            pv5_mul_acc(ks_le64(data + off + 48),       ks_le64(data + off + 56),       &hk[0], &c0, &c1, &c2, &c3);
            pv5_reduce(c0, c1, c2, c3, sl, sh);
            off += 64ULL;
        }
    }
    while (off + 16ULL <= len) {
        *sl ^= ks_le64(data + off);
        *sh ^= ks_le64(data + off + 8);
        polyval_mul_pre(sl, sh, &hk[0]);
        off += 16ULL;
    }
    if (off < len) {
        u8 blk[16];
        ks_zero(blk, 16);
        ks_cpy(blk, data + off, len - off);
        *sl ^= ks_le64(blk);
        *sh ^= ks_le64(blk + 8);
        polyval_mul_pre(sl, sh, &hk[0]);
        ks_zero(blk, 16);
    }
}

static void aes256_gcm_siv_derive_keys(const u8 key[32], const u8 nonce[12],
                                       u8 auth_key[16], u8 enc_key[32]) {
    aes256_bs_rk_t rk;
    aes256_expand_key_bs(key, &rk);
    u8 in[6][16], out[8][16];
    for (u32 i = 0; i < 6; i++) {
        ks_wr_le32(in[i], i);
        ks_cpy(in[i] + 4, nonce, 12);
    }
    aes256_encrypt_4blocks_bs(&rk, in[0], in[1], in[2], in[3], out[0], out[1], out[2], out[3]);
    aes256_encrypt_4blocks_bs(&rk, in[4], in[5], in[5], in[5], out[4], out[5], out[6], out[7]);
    ks_cpy(auth_key + 0, out[0], 8);
    ks_cpy(auth_key + 8, out[1], 8);
    ks_cpy(enc_key + 0, out[2], 8);
    ks_cpy(enc_key + 8, out[3], 8);
    ks_cpy(enc_key + 16, out[4], 8);
    ks_cpy(enc_key + 24, out[5], 8);
    ks_zero(in, sizeof in);
    ks_zero(out, sizeof out);
    ks_zero(&rk, sizeof rk);
}

static void aes256_gcm_siv_ctr(const aes256_bs_rk_t *enc_rk, const u8 tag[16],
                               const u8 *in, u8 *out, u64 len) {
    u8 base[16];
    ks_cpy(base, tag, 16);
    base[15] |= 0x80u;
    u32 c = ks_le32(base);
    ks_wr_le32(base, 0u);
    u64 base_q[8], cq[8], q[8];
    aes_pack4(base, base, base, base, base_q);
    for (int b = 0; b < 8; b++) base_q[b] ^= enc_rk->rk[0][b];

    u64 off = 0;
    while (off + 64ULL <= len) {
        aes_pack4_col0(c, c + 1u, c + 2u, c + 3u, cq);
        for (int b = 0; b < 8; b++) q[b] = base_q[b] ^ cq[b];
        aes256_rounds_4blocks(enc_rk, q);
        aes_unpack4_planes(q);
        ks_wr_le64(out + off +  0, ks_le64(in + off +  0) ^ q[0]);
        ks_wr_le64(out + off +  8, ks_le64(in + off +  8) ^ q[4]);
        ks_wr_le64(out + off + 16, ks_le64(in + off + 16) ^ q[1]);
        ks_wr_le64(out + off + 24, ks_le64(in + off + 24) ^ q[5]);
        ks_wr_le64(out + off + 32, ks_le64(in + off + 32) ^ q[2]);
        ks_wr_le64(out + off + 40, ks_le64(in + off + 40) ^ q[6]);
        ks_wr_le64(out + off + 48, ks_le64(in + off + 48) ^ q[3]);
        ks_wr_le64(out + off + 56, ks_le64(in + off + 56) ^ q[7]);
        c += 4u;
        off += 64ULL;
    }
    if (off < len) {
        u8 ks_blk[4][16];
        aes_pack4_col0(c, c + 1u, c + 2u, c + 3u, cq);
        for (int b = 0; b < 8; b++) q[b] = base_q[b] ^ cq[b];
        aes256_rounds_4blocks(enc_rk, q);
        aes_unpack4(q, ks_blk[0], ks_blk[1], ks_blk[2], ks_blk[3]);
        for (int k = 0; k < 4 && off < len; k++) {
            u64 rem = len - off;
            u64 take = rem < 16ULL ? rem : 16ULL;
            for (u64 i = 0; i < take; i++) out[off + i] = (u8)(in[off + i] ^ ks_blk[k][i]);
            off += take;
        }
        ks_zero(ks_blk, sizeof ks_blk);
    }
    ks_zero(base, sizeof base);
    ks_zero(base_q, sizeof base_q);
    ks_zero(cq, sizeof cq);
    ks_zero(q, sizeof q);
}

static void polyval_eval_tag(const u8 auth_key[16], const u8 nonce[12],
                             const u8 *aad, u64 aad_len, const u8 *msg, u64 msg_len,
                             u8 s_out[16]) {
    pv5_key_t hk[4];
    u64 yl = ks_le64(auth_key), yh = ks_le64(auth_key + 8);
    pv5_prep_key(yl, yh, &hk[0]);
    int has_h4 = (aad_len >= 64ULL || msg_len >= 64ULL);
    if (has_h4) {
        u64 h2l = yl, h2h = yh; polyval_mul_pre(&h2l, &h2h, &hk[0]); pv5_prep_key(h2l, h2h, &hk[1]);
        u64 h3l = h2l, h3h = h2h; polyval_mul_pre(&h3l, &h3h, &hk[0]); pv5_prep_key(h3l, h3h, &hk[2]);
        u64 h4l = h3l, h4h = h3h; polyval_mul_pre(&h4l, &h4h, &hk[0]); pv5_prep_key(h4l, h4h, &hk[3]);
    }
    u64 sl = 0ULL, sh = 0ULL;
    polyval_update_pre(&sl, &sh, hk, has_h4, aad, aad_len);
    polyval_update_pre(&sl, &sh, hk, has_h4, msg, msg_len);
    sl ^= aad_len * 8ULL;
    sh ^= msg_len * 8ULL;
    polyval_mul_pre(&sl, &sh, &hk[0]);
    ks_wr_le64(s_out, sl);
    ks_wr_le64(s_out + 8, sh);
    for (int i = 0; i < 12; i++) s_out[i] ^= nonce[i];
    s_out[15] &= 0x7Fu;
    ks_zero(hk, sizeof hk);
}

int cap_aes256_gcm_siv_seal(const u8 key[32], const u8 nonce[12],
                            const u8 *aad, u64 aad_len,
                            const u8 *pt, u64 pt_len,
                            u8 *ct_out, u8 tag_out[16]) {
    /* RFC 8452 Section 4: plaintext and AAD lengths must each be <= 2^36 bytes. */
    if (pt_len > (1ULL << 36) || aad_len > (1ULL << 36)) return -1;
    u8 auth_key[16], enc_key[32], s[16];
    aes256_bs_rk_t enc_rk;
    aes256_gcm_siv_derive_keys(key, nonce, auth_key, enc_key);
    aes256_expand_key_bs(enc_key, &enc_rk);
    polyval_eval_tag(auth_key, nonce, aad, aad_len, pt, pt_len, s);
    aes256_encrypt_block_bs(&enc_rk, s, tag_out);
    aes256_gcm_siv_ctr(&enc_rk, tag_out, pt, ct_out, pt_len);
    ks_zero(s, sizeof s);
    ks_zero(auth_key, sizeof auth_key);
    ks_zero(enc_key, sizeof enc_key);
    ks_zero(&enc_rk, sizeof enc_rk);
    return 0;
}

int cap_aes256_gcm_siv_open(const u8 key[32], const u8 nonce[12],
                            const u8 *aad, u64 aad_len,
                            const u8 *ct, u64 ct_len,
                            const u8 tag[16], u8 *pt_out) {
    /* RFC 8452 Section 4: ciphertext and AAD lengths must each be <= 2^36 bytes. */
    if (ct_len > (1ULL << 36) || aad_len > (1ULL << 36)) return -1;
    u8 auth_key[16], enc_key[32], s[16], exp_tag[16];
    aes256_bs_rk_t enc_rk;
    aes256_gcm_siv_derive_keys(key, nonce, auth_key, enc_key);
    aes256_expand_key_bs(enc_key, &enc_rk);
    aes256_gcm_siv_ctr(&enc_rk, tag, ct, pt_out, ct_len);
    polyval_eval_tag(auth_key, nonce, aad, aad_len, pt_out, ct_len, s);
    aes256_encrypt_block_bs(&enc_rk, s, exp_tag);
    int ok = ks_ct_eq(exp_tag, tag, 16);
    if (!ok) ks_zero(pt_out, ct_len);
    ks_zero(s, sizeof s);
    ks_zero(exp_tag, sizeof exp_tag);
    ks_zero(auth_key, sizeof auth_key);
    ks_zero(enc_key, sizeof enc_key);
    ks_zero(&enc_rk, sizeof enc_rk);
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
#define AOSK_MANIFEST_BSEQ 0xFFFFFFu   /* Disjoint from all data/SB block_seq [0..255] */
static inline u64 aosk_manifest_disk_sec(u64 gen) {
    return (gen & 1ULL) ? CAP_R3_MANIFEST_SLOT_A : CAP_R3_MANIFEST_SLOT_B;
}
static u64 g_cur_seq_gen[256];
static u8  g_cur_seq_lba[256];
static u32 g_cur_seq_wctr[256];
static u8  g_cur_seq_tag[256][16];
static u64 g_staged_seq_gen[256];
static u8  g_staged_seq_lba[256];
static u32 g_staged_seq_wctr[256];
static u8  g_staged_seq_tag[256][16];
static u64 g_tx_sealed_mask[4];
static u64 g_tx_alloc_bitmap[4];
static u8  g_tx_sealed_lba[256];
static u32 g_tx_sealed_wctr[256];
static u8  g_tx_sealed_tag[256][16];
static u32 g_cur_mirror_lba = 0;
static u32 g_staged_mirror_lba = 0;

/* Active-reservation seal log (<= 64 blocks per reservation) for R9-01 binding. */
typedef struct {
    u32 bseq;
    u32 wctr;
    u8  tag[16];
    u8  sha256[32];
} AoskTxSealRec;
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
static AoskTxWriteRec g_r3_tx_writes[256];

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
    const u8 *src_pt = pt;
    if (payload_len < 4032u) {
        ks_cpy(pt_pad, pt, payload_len);
        ks_zero(pt_pad + payload_len, 4032u - payload_len);
        src_pt = pt_pad;
    }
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
    int seal_rc = cap_aes256_gcm_siv_seal(key, nonce, aad, aad_len, src_pt, 4032u, out4096 + 0x40, tag);
    if (payload_len < 4032u) ks_zero(pt_pad, payload_len);
    if (seal_rc != 0) {
        ks_zero(nonce, sizeof nonce);
        ks_zero(aad, sizeof aad);
        ks_zero(tag, sizeof tag);
        return AOS_EAOSK_STALE;
    }
    ks_cpy(out4096 + 0x30, tag, 16);
    ks_zero(nonce, sizeof nonce);
    ks_zero(aad, sizeof aad);
    ks_zero(tag, sizeof tag);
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
    int open_rc = cap_aes256_gcm_siv_open(key, nonce, aad, aad_len, in4096 + 0x40, 4032u,
                                          in4096 + 0x30, pt_out);
    ks_zero(nonce, sizeof nonce);
    ks_zero(aad, sizeof aad);
    if (open_rc != 0)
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

/* Preloaded / tracked alternating A/B Region-3 superblock slots (8208 = slot 0, 8216 = slot 1)
 * for live Ring-3 files (where blk_drv owns VirtIO-Blk after Stage-1 handoff). */
static u8  g_r3_disk_slot[2][4096];
static u8  g_r3_disk_slot_valid[2];
static u8  g_r3_disk_slot_flushed[2];
static u8  g_r3_slot_blocks_verified[2];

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

/* Alternating A/B Region-3 bitmap for live Ring-3 files: protects the active A/B superblock slot
 * ((gen & 1) ? 0 : 1), reserved block 2, and every live data block LBA in [3..255], leaving the
 * inactive alternating superblock slot writable for gen + 1. */
static void aosk_rebuild_bitmap_r3(u64 gen, const u64 seq_gen[256], const u8 seq_lba[256], u64 out_bm[4]) {
    for (int bi = 0; bi < 4; bi++) out_bm[bi] = 0ULL;
    u32 active_slot = (gen & 1ULL) ? 0u : 1u;
    out_bm[0] |= (1ULL << active_slot) | (1ULL << 2u);
    for (u32 s = 0; s < 256u; s++) {
        if (seq_gen[s] != 0ULL) {
            u32 lba = seq_lba[s];
            out_bm[lba >> 6] |= (1ULL << (lba & 63u));
        }
    }
}

/* Parse authenticated Ring-3 AOSKSB01 superblock plaintext (1192 B: 232 B hdr + 24 x 40 B entries
 * binding bseq, lba, bgen, wctr, and 16-byte AEAD tag) into manifest arrays. */
static int aosk_parse_sb01_manifest(const u8 pt[4032], u32 plen, u64 expected_gen,
                                    u64 out_seq_gen[256], u8 out_seq_lba[256],
                                    u32 out_seq_wctr[256], u8 out_seq_tag[256][16], u32 *out_mirror) {
    if (plen < 1192u || !ks_ct_eq(pt, (const u8 *)"AOSKSB01", 8)) return 0;
    if (ks_le64(pt + 8) != expected_gen) return 0;
    u32 mlba = ks_le32(pt + 32);
    u32 n_live = ks_le32(pt + 36);
    int mlba_ok = (expected_gen == 1ULL) ? (mlba == 0u) : (mlba >= 3u && mlba < 256u);
    if (!mlba_ok || n_live > 24u) return 0;
    ks_zero(out_seq_gen, 256u * sizeof(u64));
    ks_zero(out_seq_lba, 256u);
    ks_zero(out_seq_wctr, 256u * sizeof(u32));
    ks_zero(out_seq_tag, 256u * 16u);
    u64 seen_lba[4] = { 0x7ULL, 0ULL, 0ULL, 0ULL };
    if (mlba >= 3u) seen_lba[mlba >> 6] |= (1ULL << (mlba & 63u));
    for (u32 i = 0; i < n_live; i++) {
        u32 off = 232u + i * 40u;
        u32 bseq = ks_le32(pt + off + 0u);
        u32 lba = ks_le32(pt + off + 4u);
        u64 bgen = ks_le64(pt + off + 8u);
        u32 wctr = ks_le32(pt + off + 16u);
        u32 rsv = ks_le32(pt + off + 20u);
        if (rsv != 0u || bseq < 1u || bseq >= 256u || lba < 3u || lba >= 256u ||
            bgen < 1ULL || bgen > expected_gen || wctr >= (1u << 24))
            return 0;
        if (out_seq_gen[bseq] != 0ULL) return 0; /* duplicate bseq */
        u64 lbit = 1ULL << (lba & 63u);
        if ((seen_lba[lba >> 6] & lbit) != 0ULL) return 0; /* duplicate LBA or mirror/reserved collision */
        seen_lba[lba >> 6] |= lbit;
        out_seq_gen[bseq] = bgen;
        out_seq_lba[bseq] = (u8)lba;
        out_seq_wctr[bseq] = wctr;
        ks_cpy(out_seq_tag[bseq], pt + off + 24u, 16u);
    }
    *out_mirror = mlba;
    return 1;
}

static int aosk_parse_man2_manifest(const u8 pt[4032], u32 plen, u64 expected_gen,
                                    u64 out_seq_gen[256], u8 out_seq_lba[256],
                                    u32 out_seq_wctr[256], u8 out_seq_tag[256][16], u32 *out_mirror) {
    if (plen < 16u || !ks_ct_eq(pt, (const u8 *)"AOSKMAN2", 8)) return 0;
    u32 mlba = ks_le32(pt + 8);
    u32 n_live = ks_le32(pt + 12);
    int mlba_ok = (expected_gen == 1ULL) ? (mlba == 0u) : (mlba >= 3u && mlba < 256u);
    if (!mlba_ok || n_live > 64u || 16u + n_live * 40u != plen) return 0;
    ks_zero(out_seq_gen, 256u * sizeof(u64));
    ks_zero(out_seq_lba, 256u);
    ks_zero(out_seq_wctr, 256u * sizeof(u32));
    ks_zero(out_seq_tag, 256u * 16u);
    u64 seen_lba[4] = { 0x7ULL, 0ULL, 0ULL, 0ULL };
    if (mlba >= 3u) seen_lba[mlba >> 6] |= (1ULL << (mlba & 63u));
    for (u32 i = 0; i < n_live; i++) {
        u32 off = 16u + i * 40u;
        u32 bseq = ks_le32(pt + off + 0u);
        u32 lba = ks_le32(pt + off + 4u);
        u64 bgen = ks_le64(pt + off + 8u);
        u32 wctr = ks_le32(pt + off + 16u);
        u32 rsv = ks_le32(pt + off + 20u);
        if (rsv != 0u || bseq < 1u || bseq >= 256u || lba < 3u || lba >= 256u ||
            bgen < 1ULL || bgen > expected_gen || wctr >= (1u << 24))
            return 0;
        if (out_seq_gen[bseq] != 0ULL) return 0; /* duplicate bseq */
        u64 lbit = 1ULL << (lba & 63u);
        if ((seen_lba[lba >> 6] & lbit) != 0ULL) return 0; /* duplicate LBA or mirror/reserved collision */
        seen_lba[lba >> 6] |= lbit;
        out_seq_gen[bseq] = bgen;
        out_seq_lba[bseq] = (u8)lba;
        out_seq_wctr[bseq] = wctr;
        ks_cpy(out_seq_tag[bseq], pt + off + 24u, 16u);
    }
    *out_mirror = mlba;
    return 1;
}

/* Authenticate a 4 KiB manifest/superblock sector against expected_root and parse AOSKSB01 (bseq=0)
 * or kernel-internal domain-separated AOSKMAN2 (bseq=AOSK_MANIFEST_BSEQ). */
static int aosk_auth_parse_manifest_buf(const u8 sec[4096], u64 expected_gen, const u8 expected_root[32],
                                        u64 out_seq_gen[256], u8 out_seq_lba[256],
                                        u32 out_seq_wctr[256], u8 out_seq_tag[256][16], u32 *out_mirror) {
    static u8 pt[4032], got_root[32], sc[512];
    int ok = 0;
    if (cap_sha256(sec, 4096, got_root, 32, sc, sizeof sc) == 0 &&
        ks_ct_eq(got_root, expected_root, 32)) {
        u64 fgen = 0, bgen = 0; u32 bseq = 0, wctr = 0, plen = 0; u16 fl = 0;
        if (aosk_unseal_sector(g_aosk_r3_key, STORE_REGION3, sec, &fgen, &bgen, &bseq, &wctr, &plen, &fl, pt) == 0 &&
            fgen == expected_gen && bgen == expected_gen && fl == 1u) {
            if (bseq == 0u && plen >= 1192u && ks_ct_eq(pt, (const u8 *)"AOSKSB01", 8))
                ok = aosk_parse_sb01_manifest(pt, plen, expected_gen, out_seq_gen, out_seq_lba,
                                              out_seq_wctr, out_seq_tag, out_mirror);
            else if (bseq == AOSK_MANIFEST_BSEQ && plen >= 16u && ks_ct_eq(pt, (const u8 *)"AOSKMAN2", 8))
                ok = aosk_parse_man2_manifest(pt, plen, expected_gen, out_seq_gen, out_seq_lba,
                                              out_seq_wctr, out_seq_tag, out_mirror);
        }
    }
    ks_zero(pt, sizeof pt);
    ks_zero(got_root, sizeof got_root);
    ks_zero(sc, sizeof sc);
    return ok;
}

void kkeystore_bind_init_gen(u64 init_gen) {
    /* Called under PermitLock inside spawn_from_snapshot. */
    g_ks_caps[0].owner_gen = (u32)init_gen;
}

void kkeystore_stage1_preload_r3(void) {
    g_r3_disk_slot_valid[0] = g_r3_disk_slot_valid[1] = 0;
    g_r3_disk_slot_flushed[0] = g_r3_disk_slot_flushed[1] = 0;
    g_r3_slot_blocks_verified[0] = g_r3_slot_blocks_verified[1] = 0;
    ks_zero(g_r3_tx_writes, sizeof g_r3_tx_writes);
    static u8 pt[4032], db_sec[4096], db_pt[4032];
    static u64 s_gen[256];
    static u8  s_lba[256];
    static u32 s_wctr[256];
    static u8  s_tag[256][16];
    /* Coalesce Region-3 superblock slots A & B (8 KiB contiguous) into ONE bounded DMA transfer. */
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
        if (!g_r3_disk_slot_valid[slot_idx]) continue;
        if (!ks_ct_eq(g_r3_disk_slot[slot_idx], (const u8 *)"AOSKBLK1", 8)) continue;
        /* If this slot holds an authenticated AOSKSB01 superblock, verify EVERY referenced
         * live data block directly from disk before handing VirtIO-Blk off to blk_drv! */
        u64 fgen = 0, bgen = 0; u32 bseq = 0, wctr = 0, plen = 0; u16 fl = 0;
        if (aosk_unseal_sector(g_aosk_r3_key, STORE_REGION3, g_r3_disk_slot[slot_idx],
                               &fgen, &bgen, &bseq, &wctr, &plen, &fl, pt) == 0 &&
            bseq == 0u && fl == 1u && fgen == bgen && fgen >= 1ULL &&
            (((fgen & 1ULL) ? 0u : 1u) == slot_idx)) {
            u32 mlba = 0;
            if (aosk_parse_sb01_manifest(pt, plen, fgen, s_gen, s_lba, s_wctr, s_tag, &mlba)) {
                u32 min_lba = 256u, max_lba = 0u, live_cnt = 0u;
                for (u32 s = 1u; s < 256u; s++) {
                    if (s_gen[s] == 0ULL) continue;
                    if (s_lba[s] < min_lba) min_lba = s_lba[s];
                    if (s_lba[s] > max_lba) max_lba = s_lba[s];
                    live_cnt++;
                }
                int all_ok = 1;
                int batch_ok = 0;
                if (live_cnt > 1u && max_lba >= min_lba &&
                    ((u64)(max_lba - min_lba + 1u) * 4096ULL) <= G_DMA_STAGE_LEN) {
                    u64 span_bytes = (u64)(max_lba - min_lba + 1u) * 4096ULL;
                    if (blk_kernel_read_timeout(CAP_R3_MANIFEST_SLOT_A + (u64)min_lba * 8ULL,
                                                span_bytes, 500) == 0) {
                        batch_ok = 1;
                    }
                }
                for (u32 s = 1u; all_ok && s < 256u; s++) {
                    if (s_gen[s] == 0ULL) continue;
                    if (batch_ok) {
                        /* Copy out of G_DMA_STAGE into non-DMA db_sec BEFORE unsealing (TOCTOU safe). */
                        ks_cpy(db_sec,
                               (const u8 *)(uintptr_t)(G_DMA_STAGE + (u64)(s_lba[s] - min_lba) * 4096ULL),
                               4096);
                    } else {
                        u64 dsec = CAP_R3_MANIFEST_SLOT_A + (u64)s_lba[s] * 8ULL;
                        if (blk_kernel_rw4k_timeout(dsec, db_sec, 0, 500) != 0) { all_ok = 0; break; }
                    }
                    u64 df = 0, db = 0; u32 ds = 0, dw = 0, dp = 0; u16 dfl = 0;
                    if (aosk_unseal_sector(g_aosk_r3_key, STORE_REGION3, db_sec,
                                           &df, &db, &ds, &dw, &dp, &dfl, db_pt) != 0 ||
                        ds != s || db != s_gen[s] || df != s_gen[s] || dw != s_wctr[s] ||
                        !ks_ct_eq(db_sec + 0x30, s_tag[s], 16u)) {
                        all_ok = 0;
                    }
                }
                if (all_ok) g_r3_slot_blocks_verified[slot_idx] = 1u;
            }
        }
    }
    ks_zero(pt, sizeof pt);
    ks_zero(db_sec, sizeof db_sec);
    ks_zero(db_pt, sizeof db_pt);
    ks_zero(s_gen, sizeof s_gen);
    ks_zero(s_lba, sizeof s_lba);
    ks_zero(s_wctr, sizeof s_wctr);
    ks_zero(s_tag, sizeof s_tag);
}

void kkeystore_r3_on_blk_write(u32 rel_lba, const u8 sec4k[4096]) {
    if (rel_lba >= 256u || !sec4k) return;
    u8 sha[32], sc[512];
    int has_sha = (cap_sha256(sec4k, 4096, sha, 32, sc, sizeof sc) == 0);
    int is_blk = ks_ct_eq(sec4k, (const u8 *)"AOSKBLK1", 8);
    u64 fgen = is_blk ? ks_le64(sec4k + 0x10) : 0ULL;
    u64 bgen = is_blk ? ks_le64(sec4k + 0x18) : 0ULL;
    u32 bseq = is_blk ? ks_le32(sec4k + 0x20) : 0u;
    u32 wctr = is_blk ? ks_le32(sec4k + 0x24) : 0u;
    u64 rf = spin_lock_irqsave(&frame_lock);
    if (rel_lba < 2u) {
        ks_cpy(g_r3_disk_slot[rel_lba], sec4k, 4096);
        g_r3_disk_slot_valid[rel_lba] = 1u;
        g_r3_disk_slot_flushed[rel_lba] = 0u;
        g_r3_slot_blocks_verified[rel_lba] = 0u;
    }
    AoskTxWriteRec *wr = &g_r3_tx_writes[rel_lba];
    wr->written = (u8)(has_sha && is_blk);
    wr->flushed = 0u;
    wr->bseq = bseq;
    wr->wctr = wctr;
    wr->fgen = fgen;
    wr->bgen = bgen;
    if (is_blk) ks_cpy(wr->tag, sec4k + 0x30, 16u);
    else ks_zero(wr->tag, 16u);
    if (has_sha) ks_cpy(wr->sha256, sha, 32u);
    else ks_zero(wr->sha256, 32u);
    spin_unlock_irqrestore(&frame_lock, rf);
    ks_zero(sha, sizeof sha);
    ks_zero(sc, sizeof sc);
}

void kkeystore_r3_on_blk_flush(void) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    if (g_r3_disk_slot_valid[0]) g_r3_disk_slot_flushed[0] = 1u;
    if (g_r3_disk_slot_valid[1]) g_r3_disk_slot_flushed[1] = 1u;
    for (u32 i = 0; i < 256u; i++) {
        if (g_r3_tx_writes[i].written) g_r3_tx_writes[i].flushed = 1u;
    }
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

/* Seal authenticated manifest ("AOSKMAN2", mirror_lba, n_live, entries[40 B]) into a 4096-byte
 * AOSKBLK1 sector using domain-separated AOSK_MANIFEST_BSEQ (disjoint from [0..255]), compute
 * SHA-256(sector) -> out_root[32], and write to VirtIO-Blk disk_sector. */
static int aosk_persist_manifest_sector(u64 disk_sector, u64 gen, u32 mirror_lba,
                                        const u64 seq_gen[256], const u8 seq_lba[256],
                                        const u32 seq_wctr[256], const u8 seq_tag[256][16],
                                        u32 wctr, u8 out_root[32]) {
    static u8 pt[4032], sec[4096], sc[512];
    int ok = 0;
    ks_zero(pt, sizeof pt);
    ks_cpy(pt, "AOSKMAN2", 8);
    ks_wr_le32(pt + 8, mirror_lba);
    u32 n_live = 0u;
    int overflow = 0;
    for (u32 s = 1u; s < 256u; s++) {
        if (seq_gen[s] == 0ULL) continue;
        if (n_live >= 64u) { overflow = 1; break; }
        u32 off = 16u + n_live * 40u;
        ks_wr_le32(pt + off + 0u, s);
        ks_wr_le32(pt + off + 4u, seq_lba[s]);
        ks_wr_le64(pt + off + 8u, seq_gen[s]);
        ks_wr_le32(pt + off + 16u, seq_wctr[s]);
        ks_wr_le32(pt + off + 20u, 0u);
        ks_cpy(pt + off + 24u, seq_tag[s], 16u);
        n_live++;
    }
    ks_wr_le32(pt + 12, n_live);
    u32 plen = 16u + n_live * 40u;
    if (!overflow &&
        aosk_seal_sector(g_aosk_r3_key, STORE_REGION3, gen, gen, AOSK_MANIFEST_BSEQ, wctr, 1u, plen, pt, sec) == 0 &&
        cap_sha256(sec, 4096, out_root, 32, sc, sizeof sc) == 0) {
        ok = (blk_kernel_rw4k_timeout(disk_sector, sec, 1, 500) == 0);
    }
    ks_zero(pt, sizeof pt);
    ks_zero(sec, sizeof sec);
    ks_zero(sc, sizeof sc);
    return ok;
}

/* Read manifest sector from persistent VirtIO-Blk disk, verify SHA-256(sec) == expected_root[32]
 * (binding manifest strictly to TPM_H_FRESH anchor), and unseal/authenticate via AES-256-GCM-SIV! */
static int aosk_load_manifest_from_disk(u64 disk_sector, u64 expected_gen, const u8 expected_root[32],
                                        u64 out_seq_gen[256], u8 out_seq_lba[256],
                                        u32 out_seq_wctr[256], u8 out_seq_tag[256][16], u32 *out_mirror) {
    static u8 sec[4096];
    int ok = 0;
    if (blk_kernel_rw4k_timeout(disk_sector, sec, 0, 500) == 0) {
        ok = aosk_auth_parse_manifest_buf(sec, expected_gen, expected_root,
                                          out_seq_gen, out_seq_lba, out_seq_wctr, out_seq_tag, out_mirror);
    }
    ks_zero(sec, sizeof sec);
    return ok;
}

/* Authenticate a candidate generation/root (recognizing canonical gen-1 empty root without disk I/O). */
static int aosk_verify_candidate_state(unsigned caller_slot, u64 gen, const u8 root[32],
                                       u64 out_seq_gen[256], u8 out_seq_lba[256],
                                       u32 out_seq_wctr[256], u8 out_seq_tag[256][16], u32 *out_mirror) {
    u8 gen1_empty[32];
    aosk_gen1_empty_root(gen1_empty);
    if (gen == 1ULL && ks_ct_eq(root, gen1_empty, 32)) {
        ks_zero(out_seq_gen, 256u * sizeof(u64));
        ks_zero(out_seq_lba, 256u);
        ks_zero(out_seq_wctr, 256u * sizeof(u32));
        ks_zero(out_seq_tag, 256u * 16u);
        *out_mirror = 0u;
        return 1;
    }
    if (caller_slot >= ST_ND) {
        u64 disk_sec = aosk_manifest_disk_sec(gen);
        return aosk_load_manifest_from_disk(disk_sec, gen, root, out_seq_gen, out_seq_lba,
                                            out_seq_wctr, out_seq_tag, out_mirror);
    }
    u32 slot_idx = (gen & 1ULL) ? 0u : 1u;
    return g_r3_disk_slot_valid[slot_idx] && g_r3_disk_slot_flushed[slot_idx] &&
           g_r3_slot_blocks_verified[slot_idx] &&
           aosk_auth_parse_manifest_buf(g_r3_disk_slot[slot_idx], gen, root,
                                        out_seq_gen, out_seq_lba, out_seq_wctr, out_seq_tag, out_mirror);
}

void kkeystore_init_root(u64 aosu1_svn) {
    u64 prf = spin_lock_irqsave(&permit_lock);
    ks_zero(g_ks_caps, sizeof g_ks_caps);
    ks_zero(g_dom_ks_dead_gen, sizeof g_dom_ks_dead_gen);
    g_aosu1_svn = aosu1_svn;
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
    spin_unlock_irqrestore(&permit_lock, prf);

    u64 frf = spin_lock_irqsave(&frame_lock);
    g_r3_bitmap_ready = 0;
    g_r3_write_frozen = 0;
    g_r3_inflight_writes = 0;
    ks_zero(g_r3_live_bitmap, sizeof g_r3_live_bitmap);
    ks_zero(g_r3_staged_bitmap, sizeof g_r3_staged_bitmap);
    ks_zero(g_r3_tx_writes, sizeof g_r3_tx_writes);
    spin_unlock_irqrestore(&frame_lock, frf);

    ks_zero(g_cur_seq_gen, sizeof g_cur_seq_gen);
    ks_zero(g_cur_seq_lba, sizeof g_cur_seq_lba);
    ks_zero(g_cur_seq_wctr, sizeof g_cur_seq_wctr);
    ks_zero(g_cur_seq_tag, sizeof g_cur_seq_tag);
    ks_zero(g_staged_seq_gen, sizeof g_staged_seq_gen);
    ks_zero(g_staged_seq_lba, sizeof g_staged_seq_lba);
    ks_zero(g_staged_seq_wctr, sizeof g_staged_seq_wctr);
    ks_zero(g_staged_seq_tag, sizeof g_staged_seq_tag);
    ks_zero(g_tx_seal_log, sizeof g_tx_seal_log);
    g_tx_seal_count = 0;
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
        ks_zero(g_staged_seq_gen, sizeof g_staged_seq_gen);
        ks_zero(g_staged_seq_lba, sizeof g_staged_seq_lba);
        ks_zero(g_staged_seq_wctr, sizeof g_staged_seq_wctr);
        ks_zero(g_staged_seq_tag, sizeof g_staged_seq_tag);
        ks_zero(g_tx_sealed_lba, sizeof g_tx_sealed_lba);
        ks_zero(g_tx_sealed_wctr, sizeof g_tx_sealed_wctr);
        ks_zero(g_tx_sealed_tag, sizeof g_tx_sealed_tag);
        ks_zero(g_tx_seal_log, sizeof g_tx_seal_log);
        g_tx_seal_count = 0;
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
    int settled = 0;
    if (ktpm_fresh_write_settled(cur, next, &settled) != 0) {
        g_tpm_frozen = 1;
        g_aosk_seal_open = 0;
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
    ks_zero(g_staged_seq_gen, sizeof g_staged_seq_gen);
    ks_zero(g_staged_seq_lba, sizeof g_staged_seq_lba);
    ks_zero(g_staged_seq_wctr, sizeof g_staged_seq_wctr);
    ks_zero(g_staged_seq_tag, sizeof g_staged_seq_tag);
    ks_zero(g_tx_sealed_lba, sizeof g_tx_sealed_lba);
    ks_zero(g_tx_sealed_wctr, sizeof g_tx_sealed_wctr);
    ks_zero(g_tx_sealed_tag, sizeof g_tx_sealed_tag);
    ks_zero(g_tx_seal_log, sizeof g_tx_seal_log);
    g_tx_seal_count = 0;
    g_aosk_seal_open = 0;
    g_aosk_tx_token = 0;
    g_aosk_owner_gen = 0;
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
static int ks_copy_in(unsigned caller_slot, u32 caller_dom, u64 caller_gen,
                      void *dst, u64 buf_va, u64 len) {
    if (buf_va == 0) return 0;
    if (caller_slot >= ST_ND) {
        ks_cpy(dst, (const void *)buf_va, len);
        return 1;
    }
    if (buf_va < U_LO || len > (U_HI - U_LO) || buf_va > (U_HI - len)) return 0;
    u64 frf = spin_lock_irqsave(&frame_lock);
    u64 prf = spin_lock_irqsave(&permit_lock);
    u64 srf = spin_lock_irqsave(&sched_lock);
    int live_ok = !ks_is_dom_dead(caller_dom, caller_gen) &&
                  cap_dom_is_live_slot(caller_slot) &&
                  doms[caller_slot].dom_id == caller_dom &&
                  doms[caller_slot].dom_gen == caller_gen;
    int ok = live_ok;
    u8 *pt = live_ok ? dom_pt(caller_slot) : 0;
    u64 done = 0;
    while (ok && done < len) {
        u64 cur_va = buf_va + done;
        u64 pg = cur_va & ~(PG - 1ULL);
        u64 off = cur_va & (PG - 1ULL);
        u64 chunk = PG - off;
        if (chunk > len - done) chunk = len - done;
        i64 pa = upt_lookup(pt, PG, (i64)pg, 0);
        if (pa < 0) { ok = 0; break; }
        ks_cpy((u8 *)dst + done, (const u8 *)(u64)pa + off, chunk);
        done += chunk;
    }
    spin_unlock_irqrestore(&sched_lock, srf);
    spin_unlock_irqrestore(&permit_lock, prf);
    spin_unlock_irqrestore(&frame_lock, frf);
    if (!ok) ks_zero(dst, len);
    return ok;
}

static int ks_copy_out(unsigned caller_slot, u32 caller_dom, u64 caller_gen,
                       u64 buf_va, const void *src, u64 len) {
    if (buf_va == 0) return 0;
    if (caller_slot >= ST_ND) {
        ks_cpy((void *)buf_va, src, len);
        return 1;
    }
    if (buf_va < U_LO || len > (U_HI - U_LO) || buf_va > (U_HI - len)) return 0;
    /* Strict lock order (V2.1 §2.3): hold FrameLock -> PermitLock -> SchedLock across
     * liveness check, full destination page-table validation, AND <= 4 KiB physical copy! */
    u64 frf = spin_lock_irqsave(&frame_lock);
    u64 prf = spin_lock_irqsave(&permit_lock);
    u64 srf = spin_lock_irqsave(&sched_lock);
    int live_ok = !ks_is_dom_dead(caller_dom, caller_gen) &&
                  cap_dom_is_live_slot(caller_slot) &&
                  doms[caller_slot].dom_id == caller_dom &&
                  doms[caller_slot].dom_gen == caller_gen;
    int ok = live_ok;
    u8 *pt = live_ok ? dom_pt(caller_slot) : 0;
    /* Pass 1: validate every destination page is mapped and writable BEFORE any store. */
    u64 done = 0;
    while (ok && done < len) {
        u64 cur_va = buf_va + done;
        u64 pg = cur_va & ~(PG - 1ULL);
        u64 off = cur_va & (PG - 1ULL);
        u64 chunk = PG - off;
        if (chunk > len - done) chunk = len - done;
        if (upt_lookup(pt, PG, (i64)pg, 1) < 0) ok = 0;
        done += chunk;
    }
    /* Pass 2: perform <= 4 KiB direct physical copy while all three locks remain held. */
    done = 0;
    while (ok && done < len) {
        u64 cur_va = buf_va + done;
        u64 pg = cur_va & ~(PG - 1ULL);
        u64 off = cur_va & (PG - 1ULL);
        u64 chunk = PG - off;
        if (chunk > len - done) chunk = len - done;
        i64 pa = upt_lookup(pt, PG, (i64)pg, 1);
        ks_cpy((u8 *)(u64)pa + off, (const u8 *)src + done, chunk);
        done += chunk;
    }
    spin_unlock_irqrestore(&sched_lock, srf);
    spin_unlock_irqrestore(&permit_lock, prf);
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

static int aosk_tx_seal_log_has(u32 bseq, u32 wctr, const u8 tag[16], const u8 sha256[32]) {
    for (u32 i = 0; i < g_tx_seal_count && i < 64u; i++) {
        if (g_tx_seal_log[i].bseq == bseq && g_tx_seal_log[i].wctr == wctr &&
            ks_ct_eq(g_tx_seal_log[i].tag, tag, 16u) &&
            ks_ct_eq(g_tx_seal_log[i].sha256, sha256, 32u))
            return 1;
    }
    return 0;
}

static int aosk_c8_fresh_admit(u64 disk_gen, u64 anchor_gen, int root_match, int blocks_valid) {
    u8 c8_args[80];
    ks_zero(c8_args, sizeof c8_args);
    ks_wr_le64(c8_args + 0, 1ULL);
    ks_wr_le64(c8_args + 32, disk_gen);
    ks_wr_le64(c8_args + 40, anchor_gen);
    ks_wr_le64(c8_args + 48, root_match ? 1ULL : 0ULL);
    ks_wr_le64(c8_args + 56, blocks_valid ? 1ULL : 0ULL);
    ks_wr_le64(c8_args + 72, g_tpm_frozen ? 1ULL : 0ULL);
    return cap_aosk_fresh_admit(c8_args, sizeof c8_args) == 1;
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
    ks_zero(admit_args, sizeof admit_args);
    int store_match = (op <= 4u) ? 1 : ks_ct_eq(cap_snap.store_id, STORE_REGION3, 16);
    ks_wr_le64(admit_args + 0, op);
    ks_wr_le64(admit_args + 8, caller_dom);
    ks_wr_le64(admit_args + 16, caller_gen);
    ks_wr_le64(admit_args + 24, cap_snap.live);
    ks_wr_le64(admit_args + 32, anc_ok ? 1ULL : 0ULL);
    ks_wr_le64(admit_args + 40, cap_snap.owner_dom);
    ks_wr_le64(admit_args + 48, cap_snap.owner_gen);
    ks_wr_le64(admit_args + 56, cap_snap.slot_epoch);
    ks_wr_le64(admit_args + 64, req_ep);
    ks_wr_le64(admit_args + 72, cap_snap.op_mask);
    ks_wr_le64(admit_args + 80, cap_snap.flags);
    ks_wr_le64(admit_args + 104, store_match ? 1ULL : 0ULL);
    ks_wr_le64(admit_args + 144, bm_ready_snap ? 1ULL : 0ULL);
    ks_wr_le64(admit_args + 152, g_aosk_tx_token != 0 ? 1ULL : 0ULL);
    ks_wr_le64(admit_args + 160, g_tpm_frozen ? 1ULL : 0ULL);
    ks_wr_le64(admit_args + 168, ks_is_dom_dead(caller_dom, caller_gen) ? 1ULL : 0ULL);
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
        if (!ks_copy_in(caller_slot, caller_dom, caller_gen, g_ks_req_buf, buf_va, 8)) {
            ks_mutex_unlock(); return AOS_EFAULT;
        }
        u64 target_svn = ks_le64(g_ks_req_buf);
        ks_wr_le64(admit_args + 112, target_svn);
        ks_wr_le64(admit_args + 120, g_aosu1_svn);
        ks_wr_le64(admit_args + 128, g_tpm_effective_svn);
        if (cap_ks_op_admit(admit_args, sizeof admit_args) != 1) {
            ks_zero(g_ks_req_buf, 8);
            ks_mutex_unlock();
            return AOS_EPERM;
        }
        if (target_svn != g_aosu1_svn || g_aosu1_svn < g_tpm_effective_svn ||
            (g_aosu1_svn - g_tpm_effective_svn) > 16ULL) {
            ks_zero(g_ks_req_buf, 8);
            ks_mutex_unlock();
            return AOS_EPERM;
        }
        u64 delta = g_aosu1_svn - g_tpm_effective_svn;
        if (delta == 0ULL) {
            /* L2: no advance happened; return success without transitioning HEALTH_LIVE -> HEALTH_COMMITTED. */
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
        /* Neon H4: enforce kernel critical-service health gate (HEALTH_LIVE -> HEALTH_ADVANCING
         * + all_crit_ready + g_health_dirty == 0) BEFORE burning any oneshot cap or TPM increment! */
        if (!cap_health_begin_advance()) {
            ks_zero(g_ks_req_buf, 8);
            ks_mutex_unlock();
            return AOS_EPERM;
        }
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
                if (rdx_out) *rdx_out = BOOT_ERR_INDET;
                ks_zero(g_ks_req_buf, 8);
                ks_mutex_unlock();
                return AOS_ETPM_FAULT;
            }
            g_tpm_effective_svn++;
        }
        cap_health_finish_advance(1);
        ks_wr_le64(g_ks_rsp_buf, g_tpm_effective_svn);
        if (!ks_copy_out(caller_slot, caller_dom, caller_gen, buf_va, g_ks_rsp_buf, 8)) {
            ks_zero(g_ks_req_buf, 8); ks_zero(g_ks_rsp_buf, 8);
            if (rdx_out && (delta > 0 || burned_oneshot)) *rdx_out = BOOT_COMMITTED_REPAIR;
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
        if (!ks_copy_in(caller_slot, caller_dom, caller_gen, g_ks_req_buf, buf_va, 32)) {
            ks_mutex_unlock(); return AOS_EFAULT;
        }
        u32 tgt_dom = ks_le32(g_ks_req_buf + 0);
        u32 req_mask = ks_le32(g_ks_req_buf + 4);
        u32 req_flags = ks_le32(g_ks_req_buf + 8);
        u32 rsv = ks_le32(g_ks_req_buf + 12);
        const u8 *req_store = g_ks_req_buf + 16;
        if (rsv != 0u || tgt_dom >= 16u) { ks_zero(g_ks_req_buf, 32); ks_mutex_unlock(); return AOS_EINVAL; }
        int sm = ks_is_zero(cap_snap.store_id, 16) ||
                 ks_ct_eq(cap_snap.store_id, req_store, 16);
        ks_wr_le64(admit_args + 88, req_mask);
        ks_wr_le64(admit_args + 96, req_flags);
        ks_wr_le64(admit_args + 104, sm ? 1ULL : 0ULL);
        if (cap_ks_op_admit(admit_args, sizeof admit_args) != 1) {
            ks_zero(g_ks_req_buf, 32);
            ks_mutex_unlock();
            return (req_flags & ~KS_CAP_FLAG_ONESHOT) ? AOS_EINVAL : AOS_EPERM;
        }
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
                for (u32 i = 1; i < 32u; i++) {
                    if (!g_ks_caps[i].live && !g_ks_caps[i].retired) { free_slot = i; break; }
                }
                if (free_slot < 32u) {
                    new_ep = g_ks_caps[free_slot].slot_epoch + 1u;
                    if (new_ep == 0u) new_ep = 1u;
                    g_ks_caps[free_slot].boot_id = 1;
                    g_ks_caps[free_slot].owner_dom = tgt_dom;
                    g_ks_caps[free_slot].owner_gen = (u32)tgt_gen;
                    g_ks_caps[free_slot].slot_epoch = new_ep;
                    g_ks_caps[free_slot].parent_slot = slot;
                    g_ks_caps[free_slot].parent_epoch = cap_snap.slot_epoch;
                    ks_cpy(g_ks_caps[free_slot].store_id, req_store, 16);
                    g_ks_caps[free_slot].op_mask = cap_snap.op_mask & req_mask;
                    g_ks_caps[free_slot].flags = req_flags;
                    g_ks_caps[free_slot].live = 1;
                }
            }
            spin_unlock_irqrestore(&permit_lock, prf);
        }
        if (parent_dead) { ks_zero(g_ks_req_buf, 32); ks_mutex_unlock(); return AOS_EREVOKED; }
        if (tgt_dead) { ks_zero(g_ks_req_buf, 32); ks_mutex_unlock(); return AOS_ESTALE; }
        if (free_slot >= 32u) { ks_zero(g_ks_req_buf, 32); ks_mutex_unlock(); return AOS_ENOMEM; }
        u64 new_cap = ((u64)new_ep << 32) | (u64)free_slot;
        ks_wr_le64(g_ks_rsp_buf, new_cap);
        if (!ks_copy_out(caller_slot, caller_dom, caller_gen, buf_va, g_ks_rsp_buf, 8)) {
            /* Roll back newly minted slot on copyout fault (preserving bumped slot_epoch). */
            u64 prf = spin_lock_irqsave(&permit_lock);
            if (g_ks_caps[free_slot].live && g_ks_caps[free_slot].slot_epoch == new_ep) {
                g_ks_caps[free_slot].live = 0;
                g_ks_caps[free_slot].owner_dom = 0;
                g_ks_caps[free_slot].owner_gen = 0;
                g_ks_caps[free_slot].op_mask = 0;
                g_ks_caps[free_slot].flags = 0;
                ks_zero(g_ks_caps[free_slot].store_id, 16);
            }
            spin_unlock_irqrestore(&permit_lock, prf);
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
        if (!ks_copy_in(caller_slot, caller_dom, caller_gen, g_ks_req_buf, buf_va, 8)) {
            ks_mutex_unlock(); return AOS_EFAULT;
        }
        u64 tgt_cap = ks_le64(g_ks_req_buf);
        u32 tslot = (u32)(tgt_cap & 0xFFFFFFFFu);
        u32 treq_ep = (u32)(tgt_cap >> 32);
        int tgt_live = 0, is_desc = 0;
        {
            u64 prf = spin_lock_irqsave(&permit_lock);
            if (tslot < 32u && g_ks_caps[tslot].live && g_ks_caps[tslot].slot_epoch == treq_ep) {
                tgt_live = 1;
                is_desc = ks_is_descendant(slot, cap_snap.slot_epoch, tslot);
            }
            spin_unlock_irqrestore(&permit_lock, prf);
        }
        if (!tgt_live) {
            ks_zero(g_ks_req_buf, 8);
            ks_mutex_unlock();
            return AOS_EREVOKED;
        }
        ks_wr_le64(admit_args + 136, is_desc ? 1ULL : 0ULL);
        if (cap_ks_op_admit(admit_args, sizeof admit_args) != 1) {
            ks_zero(g_ks_req_buf, 8);
            ks_mutex_unlock();
            return AOS_EPERM;
        }
        {
            u64 prf = spin_lock_irqsave(&permit_lock);
            if (g_ks_caps[tslot].live && g_ks_caps[tslot].slot_epoch == treq_ep)
                ks_revoke_subtree(tslot);
            spin_unlock_irqrestore(&permit_lock, prf);
        }
        ks_zero(g_ks_req_buf, 8);
        if (rdx_out) *rdx_out = BOOT_OK;
        ks_mutex_unlock();
        return 0;
    }

    if (op == KS_OP_AOSK_ATTACH_READ) {
        if (buf_len < 56u || buf_va == 0) { ks_mutex_unlock(); return AOS_EINVAL; }
        if (bm_ready_snap == 0 || g_aosk_tx_token != 0) { ks_mutex_unlock(); return AOS_EBUSY; }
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
        if (bm_ready_snap != 0 || g_aosk_tx_token != 0) { ks_mutex_unlock(); return AOS_EBUSY; }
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
                int settled = 0;
                if (ktpm_fresh_write_settled(anchor, next, &settled) != 0) {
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
            /* 4-case RECONCILE matrix (Sol H4 + Opus H1):
             *   - PEND_STAGED: if pend candidate is valid -> Case 2 promote pend->cur;
             *                  else if cur candidate is valid -> Case 3 retain cur & durably burn pend floor;
             *                  else -> fail closed!
             *   - PEND_NONE / PEND_RESERVED: authenticate cur (recognizing canonical gen-1 empty root);
             *                                if PEND_RESERVED -> Case 3 burn pend floor! */
            static u64 rec_gen[256];
            static u8  rec_lba[256];
            static u32 rec_wctr[256];
            static u8  rec_tag[256][16];
            u32 rec_mirror = 0u;
            u64 cur_gen = ks_le64(anchor + 8);
            u64 pend_gen = ks_le64(anchor + 64);
            int promote_pend = 0;
            int retain_cur = 0;
            if (pstate == AOSK_PEND_STAGED) {
                int pend_ok = aosk_verify_candidate_state(caller_slot, pend_gen, anchor + 72,
                                                          rec_gen, rec_lba, rec_wctr, rec_tag, &rec_mirror);
                if (pend_ok && aosk_c8_fresh_admit(pend_gen, pend_gen, 1, 1)) {
                    promote_pend = 1;
                } else {
                    int cur_ok = aosk_verify_candidate_state(caller_slot, cur_gen, anchor + 16,
                                                             rec_gen, rec_lba, rec_wctr, rec_tag, &rec_mirror);
                    if (cur_ok && aosk_c8_fresh_admit(cur_gen, cur_gen, 1, 1))
                        retain_cur = 1;
                }
            } else {
                int cur_ok = aosk_verify_candidate_state(caller_slot, cur_gen, anchor + 16,
                                                         rec_gen, rec_lba, rec_wctr, rec_tag, &rec_mirror);
                if (cur_ok && aosk_c8_fresh_admit(cur_gen, cur_gen, 1, 1))
                    retain_cur = 1;
            }
            if (!promote_pend && !retain_cur) {
                ks_zero(rec_gen, sizeof rec_gen);
                ks_zero(rec_lba, sizeof rec_lba);
                ks_zero(rec_wctr, sizeof rec_wctr);
                ks_zero(rec_tag, sizeof rec_tag);
                g_tpm_frozen = 1;
                u64 rf = spin_lock_irqsave(&frame_lock);
                g_r3_write_frozen = 1;
                g_r3_bitmap_ready = 0;
                spin_unlock_irqrestore(&frame_lock, rf);
                if (rdx_out) *rdx_out = BOOT_ERR_INDET;
                ks_mutex_unlock();
                return AOS_EAOSK_STALE;
            }
            if (promote_pend) {
                u8 next[112];
                ks_zero(next, 112);
                next[0] = 1u;
                ks_wr_le64(next + 8, pend_gen);
                ks_cpy(next + 16, anchor + 72, 32);
                ks_wr_le64(next + 48, ks_le64(anchor + 104));
                int settled = 0;
                if (ktpm_fresh_write_settled(anchor, next, &settled) != 0) {
                    ks_zero(rec_gen, sizeof rec_gen);
                    ks_zero(rec_lba, sizeof rec_lba);
                    ks_zero(rec_wctr, sizeof rec_wctr);
                    ks_zero(rec_tag, sizeof rec_tag);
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
            } else if (pstate == AOSK_PEND_RESERVED || pstate == AOSK_PEND_STAGED) {
                /* Case 3: retain valid cur and durably burn abandoned/damaged pend floor. */
                u8 next[112];
                ks_cpy(next, anchor, 112);
                u64 cfloor = ks_le64(anchor + 48);
                u64 pfloor = ks_le64(anchor + 104);
                ks_wr_le64(next + 48, pfloor > cfloor ? pfloor : cfloor);
                ks_wr_le64(next + 56, AOSK_PEND_NONE);
                ks_wr_le64(next + 64, 0);
                ks_zero(next + 72, 32);
                ks_wr_le64(next + 104, 0);
                int settled = 0;
                if (ktpm_fresh_write_settled(anchor, next, &settled) != 0) {
                    ks_zero(rec_gen, sizeof rec_gen);
                    ks_zero(rec_lba, sizeof rec_lba);
                    ks_zero(rec_wctr, sizeof rec_wctr);
                    ks_zero(rec_tag, sizeof rec_tag);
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
            ks_cpy(g_cur_seq_gen, rec_gen, sizeof g_cur_seq_gen);
            ks_cpy(g_cur_seq_lba, rec_lba, sizeof g_cur_seq_lba);
            ks_cpy(g_cur_seq_wctr, rec_wctr, sizeof g_cur_seq_wctr);
            ks_cpy(g_cur_seq_tag, rec_tag, sizeof g_cur_seq_tag);
            g_cur_mirror_lba = rec_mirror;
            ks_zero(rec_gen, sizeof rec_gen);
            ks_zero(rec_lba, sizeof rec_lba);
            ks_zero(rec_wctr, sizeof rec_wctr);
            ks_zero(rec_tag, sizeof rec_tag);
            ks_zero(g_staged_seq_gen, sizeof g_staged_seq_gen);
            ks_zero(g_staged_seq_lba, sizeof g_staged_seq_lba);
            ks_zero(g_staged_seq_wctr, sizeof g_staged_seq_wctr);
            ks_zero(g_staged_seq_tag, sizeof g_staged_seq_tag);
            ks_zero(g_tx_sealed_lba, sizeof g_tx_sealed_lba);
            ks_zero(g_tx_sealed_wctr, sizeof g_tx_sealed_wctr);
            ks_zero(g_tx_sealed_tag, sizeof g_tx_sealed_tag);
            ks_zero(g_tx_seal_log, sizeof g_tx_seal_log);
            g_tx_seal_count = 0;
            u64 active_gen = ks_le64(anchor + 8);
            u64 rebuilt_bm[4];
            if (caller_slot >= ST_ND && active_gen > 1ULL)
                aosk_rebuild_bitmap_from_manifest(g_cur_seq_gen, g_cur_seq_lba, g_cur_mirror_lba, rebuilt_bm);
            else
                aosk_rebuild_bitmap_r3(active_gen, g_cur_seq_gen, g_cur_seq_lba, rebuilt_bm);
            u64 rf = spin_lock_irqsave(&frame_lock);
            for (int bi = 0; bi < 4; bi++) g_r3_live_bitmap[bi] = rebuilt_bm[bi];
            aosk_clear_tx_state_locked();
            g_r3_write_frozen = 0;
            g_r3_bitmap_ready = 1;
            spin_unlock_irqrestore(&frame_lock, rf);
        }
        encode_reconcile_out(g_aosk_cur_anchor, g_ks_rsp_buf);
        if (!ks_copy_out(caller_slot, caller_dom, caller_gen, buf_va, g_ks_rsp_buf, 56)) {
            ks_zero(g_ks_rsp_buf, 56);
            if (rdx_out)
                *rdx_out = (outcome == BOOT_COMMITTED_REPAIR) ? BOOT_COMMITTED_REPAIR : BOOT_ERR_CLEAN;
            ks_mutex_unlock(); return AOS_EFAULT;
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
        int settled1 = 0;
        if (ktpm_fresh_write_settled(anchor, w1, &settled1) != 0) {
            g_tpm_frozen = 1;
            if (rdx_out) *rdx_out = BOOT_ERR_INDET;
            ks_mutex_unlock();
            return AOS_ETPM_FAULT;
        }
        /* Canonical gen-1 empty root (Opus H1 / Sol H1 / Neon C1): survives immediate crash/reboot
         * before gen-2 commit without relying on unpersisted RAM slot state! */
        u8 gen_root[32];
        aosk_gen1_empty_root(gen_root);
        /* Write 2: commit genesis_done = 1, cur_gen = 1, cur_root = AOSK-GEN1-EMPTY-V1. */
        u8 w2[112];
        ks_zero(w2, 112);
        w2[0] = 1u;
        ks_wr_le64(w2 + 8, 1ULL);
        ks_cpy(w2 + 16, gen_root, 32);
        ks_wr_le64(w2 + 48, old_floor + 3ULL);
        int settled2 = 0;
        if (ktpm_fresh_write_settled(w1, w2, &settled2) != 0) {
            g_tpm_frozen = 1;
            if (rdx_out) *rdx_out = BOOT_ERR_INDET;
            ks_mutex_unlock();
            return AOS_ETPM_FAULT;
        }
        ks_cpy(g_aosk_cur_anchor, w2, 112);
        ks_zero(g_cur_seq_gen, sizeof g_cur_seq_gen);
        ks_zero(g_cur_seq_lba, sizeof g_cur_seq_lba);
        ks_zero(g_cur_seq_wctr, sizeof g_cur_seq_wctr);
        ks_zero(g_cur_seq_tag, sizeof g_cur_seq_tag);
        g_cur_mirror_lba = 0u;
        u64 rebuilt_bm[4];
        aosk_rebuild_bitmap_r3(1ULL, g_cur_seq_gen, g_cur_seq_lba, rebuilt_bm);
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
        if (!ks_copy_out(caller_slot, caller_dom, caller_gen, buf_va, g_ks_rsp_buf, 48)) {
            ks_zero(g_ks_rsp_buf, 48);
            if (rdx_out) *rdx_out = BOOT_COMMITTED_REPAIR;
            ks_mutex_unlock(); return AOS_EFAULT;
        }
        ks_zero(g_ks_rsp_buf, 48);
        if (rdx_out) *rdx_out = BOOT_OK;
        ks_mutex_unlock();
        return 0;
    }

    if (op == KS_OP_AOSK_RESERVE) {
        if (buf_len < 24u || buf_va == 0) { ks_mutex_unlock(); return AOS_EINVAL; }
        if (bm_ready_snap != 1 || g_aosk_tx_token != 0) { ks_mutex_unlock(); return AOS_EBUSY; }
        if (cap_ks_op_admit(admit_args, sizeof admit_args) != 1) { ks_mutex_unlock(); return AOS_EPERM; }
        if (!ks_copy_in(caller_slot, caller_dom, caller_gen, g_ks_req_buf, buf_va, 16)) {
            ks_mutex_unlock(); return AOS_EFAULT;
        }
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
        int settled = 0;
        if (ktpm_fresh_write_settled(anchor, next, &settled) != 0) {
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
            /* Abort reservation on copyout fault so tx_token is never leaked/wedged! */
            i64 ab = aosk_internal_abort_pending();
            ks_zero(g_ks_req_buf, 16); ks_zero(g_ks_rsp_buf, 24);
            if (rdx_out) *rdx_out = (ab == 0) ? BOOT_ERR_CLEAN : BOOT_ERR_INDET;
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
        if (!ks_copy_in(caller_slot, caller_dom, caller_gen, g_ks_req_buf, buf_va, 4056)) {
            ks_mutex_unlock(); return AOS_EFAULT;
        }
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
            g_aosk_next_wctr >= g_aosk_limit_wctr || g_tx_seal_count >= 64u) {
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
        u8 sec_sha[32], sc[512];
        if (cap_sha256(g_ks_rsp_buf, 4096, sec_sha, 32, sc, sizeof sc) != 0) {
            ks_zero(sec_sha, sizeof sec_sha); ks_zero(sc, sizeof sc);
            ks_zero(g_ks_req_buf, 4056); ks_zero(g_ks_rsp_buf, 4096);
            ks_mutex_unlock(); return AOS_EAOSK_STALE;
        }
        ks_zero(sc, sizeof sc);
        int free_lba = -1;
        if (caller_slot >= ST_ND && bseq >= 1u) {
            u64 rf = spin_lock_irqsave(&frame_lock);
            free_lba = aosk_alloc_free_lba(wctr);
            spin_unlock_irqrestore(&frame_lock, rf);
            if (free_lba < 0) {
                ks_zero(sec_sha, sizeof sec_sha);
                ks_zero(g_ks_req_buf, 4056); ks_zero(g_ks_rsp_buf, 4096);
                ks_mutex_unlock(); return AOS_ENOMEM;
            }
        }
        if (!ks_copy_out(caller_slot, caller_dom, caller_gen, buf_va, g_ks_rsp_buf, 4096)) {
            if (free_lba >= 0) {
                u64 rf = spin_lock_irqsave(&frame_lock);
                g_tx_alloc_bitmap[(u32)free_lba >> 6] &= ~(1ULL << ((u32)free_lba & 63u));
                spin_unlock_irqrestore(&frame_lock, rf);
            }
            ks_zero(sec_sha, sizeof sec_sha);
            ks_zero(g_ks_req_buf, 4056); ks_zero(g_ks_rsp_buf, 4096);
            ks_mutex_unlock(); return AOS_EFAULT;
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
        ks_zero(g_ks_req_buf, 4056);
        ks_zero(g_ks_rsp_buf, 4096);
        if (rdx_out) *rdx_out = BOOT_OK;
        ks_mutex_unlock();
        return 0;
    }

    if (op == KS_OP_AOSK_UNSEAL_BLOCK) {
        if (buf_len < 4096u || buf_va == 0) { ks_mutex_unlock(); return AOS_EINVAL; }
        if (cap_ks_op_admit(admit_args, sizeof admit_args) != 1) { ks_mutex_unlock(); return AOS_EPERM; }
        /* R239 / Opus H2 / Sol H3 / Neon H1: require reconciled live manifest before unsealing! */
        if (bm_ready_snap != 1) { ks_mutex_unlock(); return AOS_EBUSY; }
        if (!ks_copy_in(caller_slot, caller_dom, caller_gen, g_ks_req_buf, buf_va, 4096)) {
            ks_mutex_unlock(); return AOS_EFAULT;
        }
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
            ks_zero(g_ks_req_buf, 4096); ks_zero(g_ks_rsp_buf, 4064);
            ks_mutex_unlock(); return rc;
        }
        /* Committed membership check:
         *   bseq == 0: MUST match exact cur_gen & SHA-256(sector) == cur_root!
         *   bseq >= 1: MUST match exact committed (bseq, bgen, wctr, tag[16]) in g_cur_seq_*! */
        u64 cur_gen = ks_le64(g_aosk_cur_anchor + 8);
        int member_ok = 0;
        if (bseq < 256u && fgen <= cur_gen && bgen <= cur_gen) {
            if (bseq == 0u) {
                member_ok = (fgen == cur_gen && bgen == cur_gen &&
                             ks_ct_eq(sec_sha, g_aosk_cur_anchor + 16, 32u));
            } else {
                member_ok = (g_cur_seq_gen[bseq] != 0ULL &&
                             fgen == g_cur_seq_gen[bseq] &&
                             bgen == g_cur_seq_gen[bseq] &&
                             wctr == g_cur_seq_wctr[bseq] &&
                             ks_ct_eq(sec_tag, g_cur_seq_tag[bseq], 16u));
            }
        }
        ks_zero(sec_sha, sizeof sec_sha);
        ks_zero(sec_tag, sizeof sec_tag);
        if (!member_ok) {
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
        if (!ks_copy_in(caller_slot, caller_dom, caller_gen, g_ks_req_buf, buf_va, 56)) {
            ks_mutex_unlock(); return AOS_EFAULT;
        }
        u64 tok = ks_le64(g_ks_req_buf + 0);
        u64 next_gen = ks_le64(g_ks_req_buf + 8);
        const u8 *pend_root = g_ks_req_buf + 16;
        u32 mirror_lba = ks_le32(g_ks_req_buf + 48);
        u32 rsv = ks_le32(g_ks_req_buf + 52);
        u64 live_bm_snap[4], alloc_bm_snap[4];
        {
            u64 rf = spin_lock_irqsave(&frame_lock);
            for (int bi = 0; bi < 4; bi++) {
                live_bm_snap[bi] = g_r3_live_bitmap[bi];
                alloc_bm_snap[bi] = g_tx_alloc_bitmap[bi];
            }
            spin_unlock_irqrestore(&frame_lock, rf);
        }
        int mirror_bad = (mirror_lba < 3u || mirror_lba >= 256u);
        if (!mirror_bad) {
            u64 mbit = 1ULL << (mirror_lba & 63u);
            if (((live_bm_snap[mirror_lba >> 6] | alloc_bm_snap[mirror_lba >> 6]) & mbit) != 0ULL)
                mirror_bad = 1;
        }
        if (rsv != 0u || ks_is_zero(pend_root, 32) || mirror_bad) {
            ks_zero(g_ks_req_buf, 56); ks_mutex_unlock(); return AOS_EINVAL;
        }
        if (tok == 0 || tok != g_aosk_tx_token || caller_dom != g_aosk_owner_dom ||
            caller_gen != g_aosk_owner_gen || next_gen != g_aosk_tx_gen || !g_aosk_seal_open) {
            ks_zero(g_ks_req_buf, 56); ks_mutex_unlock(); return AOS_EAOSK_STALE;
        }
        /* Freeze writes under FrameLock and drain g_r3_inflight_writes == 0. */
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
        u32 stage_lo = g_aosk_old_floor;
        u32 stage_hi = g_aosk_limit_wctr;
        if (stage_hi <= stage_lo || (stage_hi - stage_lo) > 64u) {
            (void)aosk_internal_abort_pending();
            ks_zero(g_ks_req_buf, 56); ks_mutex_unlock(); return AOS_EINVAL;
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
            for (u32 s = 1u; s < 256u; s++) {
                if ((g_tx_sealed_mask[s >> 6] >> (s & 63u)) & 1ULL) {
                    g_staged_seq_gen[s] = next_gen;
                    g_staged_seq_lba[s] = g_tx_sealed_lba[s];
                    g_staged_seq_wctr[s] = g_tx_sealed_wctr[s];
                    ks_cpy(g_staged_seq_tag[s], g_tx_sealed_tag[s], 16u);
                } else {
                    g_staged_seq_gen[s] = g_cur_seq_gen[s];
                    g_staged_seq_lba[s] = g_cur_seq_lba[s];
                    g_staged_seq_wctr[s] = g_cur_seq_wctr[s];
                    ks_cpy(g_staged_seq_tag[s], g_cur_seq_tag[s], 16u);
                }
            }
            g_staged_seq_gen[0] = 0ULL;
            g_staged_seq_lba[0] = 0u;
            g_staged_seq_wctr[0] = 0u;
            ks_zero(g_staged_seq_tag[0], 16u);
            g_staged_mirror_lba = mirror_lba;
            int persist_ok = aosk_persist_manifest_sector(aosk_manifest_disk_sec(next_gen), next_gen, mirror_lba,
                                                          g_staged_seq_gen, g_staged_seq_lba,
                                                          g_staged_seq_wctr, g_staged_seq_tag,
                                                          stage_hi - 1u, manifest_root);
            verified_disk_gen = persist_ok ? next_gen : 0ULL;
            verified_root_match = persist_ok && !ks_is_zero(manifest_root, 32);
            verified_blocks_ok = persist_ok;
        } else {
            /* Live Ring-3 files: authenticate flushed superblock from kernel-owned DMA bounce snapshot,
             * verify sb_mlba == mirror_lba, verify EVERY new block against flushed g_r3_tx_writes &
             * g_tx_seal_log (wctr in [stage_lo, stage_hi), disjoint from g_r3_live_bitmap), and verify
             * EVERY retained block matches committed (bseq, bgen, wctr, tag, lba)! */
            u32 slot_idx = (next_gen & 1ULL) ? 0u : 1u;
            static u8 sb_pt[4032], got_root[32], sb_sc[512];
            int sb_ok = g_r3_disk_slot_valid[slot_idx] && g_r3_disk_slot_flushed[slot_idx];
            if (sb_ok && cap_sha256(g_r3_disk_slot[slot_idx], 4096, got_root, 32, sb_sc, sizeof sb_sc) != 0)
                sb_ok = 0;
            verified_root_match = sb_ok && ks_ct_eq(got_root, pend_root, 32u);
            if (!verified_root_match) sb_ok = 0;
            u64 s_fgen = 0, s_bgen = 0; u32 s_bseq = 0, s_wctr = 0, s_plen = 0; u16 s_fl = 0;
            if (sb_ok && aosk_unseal_sector(g_aosk_r3_key, STORE_REGION3, g_r3_disk_slot[slot_idx],
                                            &s_fgen, &s_bgen, &s_bseq, &s_wctr, &s_plen, &s_fl, sb_pt) != 0)
                sb_ok = 0;
            if (sb_ok && (s_fgen != next_gen || s_bgen != next_gen || s_bseq != 0u || s_fl != 1u ||
                          s_wctr < stage_lo || s_wctr >= stage_hi ||
                          !aosk_tx_seal_log_has(0u, s_wctr, g_r3_disk_slot[slot_idx] + 0x30, got_root)))
                sb_ok = 0;
            u32 sb_mlba = 0;
            if (sb_ok && !aosk_parse_sb01_manifest(sb_pt, s_plen, next_gen,
                                                   g_staged_seq_gen, g_staged_seq_lba,
                                                   g_staged_seq_wctr, g_staged_seq_tag, &sb_mlba))
                sb_ok = 0;
            if (sb_ok && sb_mlba != mirror_lba) sb_ok = 0;
            for (u32 s = 1u; sb_ok && s < 256u; s++) {
                if (g_staged_seq_gen[s] == 0ULL) continue;
                u32 lba = g_staged_seq_lba[s];
                if (lba == sb_mlba) { sb_ok = 0; break; }
                if (g_staged_seq_gen[s] == next_gen) {
                    /* New block: MUST be disjoint from live bitmap, sealed in [stage_lo, stage_hi),
                     * and written+flushed via kernel-owned bounce buffer to this exact LBA! */
                    if (((live_bm_snap[lba >> 6] >> (lba & 63u)) & 1ULL) != 0ULL) { sb_ok = 0; break; }
                    u32 bw = g_staged_seq_wctr[s];
                    if (bw < stage_lo || bw >= stage_hi) { sb_ok = 0; break; }
                    const AoskTxWriteRec *wr = &g_r3_tx_writes[lba];
                    if (!wr->written || !wr->flushed || wr->bseq != s || wr->fgen != next_gen ||
                        wr->bgen != next_gen || wr->wctr != bw ||
                        !ks_ct_eq(wr->tag, g_staged_seq_tag[s], 16u) ||
                        !aosk_tx_seal_log_has(s, bw, g_staged_seq_tag[s], wr->sha256)) {
                        sb_ok = 0; break;
                    }
                } else {
                    /* Retained block: MUST match committed (bseq, bgen, lba, wctr, tag) identically! */
                    if (g_staged_seq_gen[s] != g_cur_seq_gen[s] ||
                        g_staged_seq_lba[s] != g_cur_seq_lba[s] ||
                        g_staged_seq_wctr[s] != g_cur_seq_wctr[s] ||
                        !ks_ct_eq(g_staged_seq_tag[s], g_cur_seq_tag[s], 16u)) {
                        sb_ok = 0; break;
                    }
                }
            }
            verified_disk_gen = sb_ok ? s_fgen : 0ULL;
            verified_blocks_ok = sb_ok;
            if (sb_ok) {
                g_staged_mirror_lba = sb_mlba;
                ks_cpy(manifest_root, got_root, 32u);
            }
            ks_zero(sb_pt, sizeof sb_pt);
            ks_zero(got_root, sizeof got_root);
            ks_zero(sb_sc, sizeof sb_sc);
        }
        /* Pass REAL verified booleans into extracted C8 leaf cap_aosk_fresh_admit(mode=1)! */
        if (!aosk_c8_fresh_admit(verified_disk_gen, ks_le64(anchor + 64),
                                 verified_root_match, verified_blocks_ok)) {
            (void)aosk_internal_abort_pending();
            ks_zero(g_ks_req_buf, 56); ks_mutex_unlock(); return AOS_EAOSK_STALE;
        }
        rf = spin_lock_irqsave(&frame_lock);
        if (caller_slot >= ST_ND) {
            aosk_rebuild_bitmap_from_manifest(g_staged_seq_gen, g_staged_seq_lba, mirror_lba, g_r3_staged_bitmap);
        } else {
            u32 slot_idx = (next_gen & 1ULL) ? 0u : 1u;
            g_r3_slot_blocks_verified[slot_idx] = 1u;
            aosk_rebuild_bitmap_r3(next_gen, g_staged_seq_gen, g_staged_seq_lba, g_r3_staged_bitmap);
        }
        spin_unlock_irqrestore(&frame_lock, rf);

        u8 next[112];
        ks_cpy(next, anchor, 112);
        ks_wr_le64(next + 56, AOSK_PEND_STAGED);
        ks_cpy(next + 72, manifest_root, 32);
        int settled = 0;
        if (ktpm_fresh_write_settled(anchor, next, &settled) != 0) {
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
        if (!ks_copy_in(caller_slot, caller_dom, caller_gen, g_ks_req_buf, buf_va, 16)) {
            ks_mutex_unlock(); return AOS_EFAULT;
        }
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
        int settled = 0;
        if (ktpm_fresh_write_settled(anchor, next, &settled) != 0) {
            g_tpm_frozen = 1; if (rdx_out) *rdx_out = BOOT_ERR_INDET;
            ks_zero(g_ks_req_buf, 16); ks_mutex_unlock(); return AOS_ETPM_FAULT;
        }
        ks_cpy(g_aosk_cur_anchor, next, 112);
        ks_cpy(g_cur_seq_gen, g_staged_seq_gen, sizeof g_cur_seq_gen);
        ks_cpy(g_cur_seq_lba, g_staged_seq_lba, sizeof g_cur_seq_lba);
        ks_cpy(g_cur_seq_wctr, g_staged_seq_wctr, sizeof g_cur_seq_wctr);
        ks_cpy(g_cur_seq_tag, g_staged_seq_tag, sizeof g_cur_seq_tag);
        g_cur_mirror_lba = g_staged_mirror_lba;
        ks_zero(g_staged_seq_gen, sizeof g_staged_seq_gen);
        ks_zero(g_staged_seq_lba, sizeof g_staged_seq_lba);
        ks_zero(g_staged_seq_wctr, sizeof g_staged_seq_wctr);
        ks_zero(g_staged_seq_tag, sizeof g_staged_seq_tag);
        ks_zero(g_tx_sealed_lba, sizeof g_tx_sealed_lba);
        ks_zero(g_tx_sealed_wctr, sizeof g_tx_sealed_wctr);
        ks_zero(g_tx_sealed_tag, sizeof g_tx_sealed_tag);
        ks_zero(g_tx_seal_log, sizeof g_tx_seal_log);
        g_tx_seal_count = 0;
        u64 rf = spin_lock_irqsave(&frame_lock);
        for (int bi = 0; bi < 4; bi++) g_r3_live_bitmap[bi] = g_r3_staged_bitmap[bi];
        aosk_clear_tx_state_locked();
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
        if (!ks_copy_in(caller_slot, caller_dom, caller_gen, g_ks_req_buf, buf_va, 16)) {
            ks_mutex_unlock(); return AOS_EFAULT;
        }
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
        /* Differential 64-byte PT + 18-byte AAD KAT vs lib/crypto_safe.aln (exercises 4-block CTR + POLYVAL). */
        u8 k2[32], n2[12], aad2[18], pt2[64], ct2[64], dec2[64], tag2[16];
        for (u32 i = 0; i < 32u; i++) k2[i] = (u8)(1u + i);
        for (u32 i = 0; i < 12u; i++) n2[i] = (u8)(3u + i);
        for (u32 i = 0; i < 18u; i++) aad2[i] = (u8)(1u + i);
        for (u32 i = 0; i < 64u; i++) pt2[i] = (u8)(2u + i);
        static const u8 exp_ct2[64] = {
            0x2c,0x1b,0xaf,0x73,0x8f,0x3d,0xc4,0xd5,0x63,0xf3,0x39,0x94,0xa0,0x0c,0xa0,0x18,
            0xb7,0x5a,0x6d,0x9b,0x73,0x46,0x3f,0xea,0x36,0x82,0x34,0x71,0x35,0xee,0x1e,0x4f,
            0x0f,0x6f,0x28,0x81,0xa9,0x62,0xf5,0x55,0xc8,0x65,0x83,0xe7,0x9f,0x39,0x2b,0x34,
            0x56,0xc4,0x03,0x1d,0xd4,0x35,0x85,0x92,0x04,0x80,0x8f,0x68,0xd4,0x64,0x72,0x09
        };
        static const u8 exp_tag2[16] = {
            0x01,0xcb,0x98,0x50,0xa2,0xcc,0x0e,0x9b,0x3a,0xa4,0xdb,0x9b,0x02,0xdd,0xf4,0x93
        };
        cap_aes256_gcm_siv_seal(k2, n2, aad2, 18, pt2, 64, ct2, tag2);
        if (!ks_ct_eq(ct2, exp_ct2, 64) || !ks_ct_eq(tag2, exp_tag2, 16))
            ks_test_halt(0, "rfc8452_kat2_seal");
        if (cap_aes256_gcm_siv_open(k2, n2, aad2, 18, ct2, 64, tag2, dec2) != 0 || !ks_ct_eq(dec2, pt2, 64))
            ks_test_halt(0, "rfc8452_kat2_open");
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
        ks_zero(g_cur_seq_wctr, sizeof g_cur_seq_wctr);
        ks_zero(g_cur_seq_tag, sizeof g_cur_seq_tag);
        ks_zero(g_staged_seq_gen, sizeof g_staged_seq_gen);
        ks_zero(g_staged_seq_lba, sizeof g_staged_seq_lba);
        ks_zero(g_staged_seq_wctr, sizeof g_staged_seq_wctr);
        ks_zero(g_staged_seq_tag, sizeof g_staged_seq_tag);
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
        ks_zero(g_cur_seq_wctr, sizeof g_cur_seq_wctr);
        ks_zero(g_cur_seq_tag, sizeof g_cur_seq_tag);
        ks_zero(g_staged_seq_gen, sizeof g_staged_seq_gen);
        ks_zero(g_staged_seq_lba, sizeof g_staged_seq_lba);
        ks_zero(g_staged_seq_wctr, sizeof g_staged_seq_wctr);
        ks_zero(g_staged_seq_tag, sizeof g_staged_seq_tag);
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
         * (the committed write counter + tag are bound per bseq in the manifest and survive RECONCILE). */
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
            /* Same verdicts after a full RAM wipe + RECONCILE (seq_wctr + seq_tag reloaded from the authenticated manifest). */
            ks_zero(g_cur_seq_gen, sizeof g_cur_seq_gen); ks_zero(g_cur_seq_lba, sizeof g_cur_seq_lba);
            ks_zero(g_cur_seq_wctr, sizeof g_cur_seq_wctr); ks_zero(g_cur_seq_tag, sizeof g_cur_seq_tag);
            g_r3_bitmap_ready = 0;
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
        /* Simulate files Cut-2 respawn: defers to kkeystore_reap_step() (M-3) and clears g_r3_bitmap_ready. */
        if (kkeystore_on_dom_cut2(3u, 1ULL) != 0 || kkeystore_reap_step() != 2 || g_r3_bitmap_ready != 0)
            ks_test_halt(0, "neg10b_cut2_clear");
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

        /* GENESIS -> gen 1 */
        u8 gen_out[48];
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_GENESIS, 0, 0, (u64)gen_out, 48, &rdx) != 0)
            ks_test_halt(0, "h2h4_genesis");

        /* Gen 2: seal uncommitted blk_sub for bseq=1 in aborted gen-2 tx, then seal & commit blk_real for bseq=1! */
        u8 res_buf[24], stage_in[56], com_in[16], ab_in2[16];
        ks_wr_le64(res_buf + 0, 2ULL); ks_wr_le32(res_buf + 8, 2u); ks_wr_le32(res_buf + 12, 0u);
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_RESERVE, 0, 0, (u64)res_buf, 24, &rdx) != 0)
            ks_test_halt(0, "h2h4_res2a");
        u64 tok2a = ks_le64(res_buf);
        ks_zero(blk_sub, 4096); ks_wr_le64(blk_sub, tok2a); ks_wr_le32(blk_sub + 8, 1u);
        ks_wr_le32(blk_sub + 16, 7u); ks_cpy(blk_sub + 24, "EVILSUB", 7);
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_SEAL_BLOCK, 0, 0, (u64)blk_sub, 4096, &rdx) != 0)
            ks_test_halt(0, "h2h4_seal_sub");
        ks_wr_le64(ab_in2, tok2a); ks_wr_le64(ab_in2 + 8, 2ULL);
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_ABORT, 0, 0, (u64)ab_in2, 16, &rdx) != 0)
            ks_test_halt(0, "h2h4_abort2a");
        ks_wr_le64(res_buf + 0, 2ULL); ks_wr_le32(res_buf + 8, 2u); ks_wr_le32(res_buf + 12, 0u);
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_RESERVE, 0, 0, (u64)res_buf, 24, &rdx) != 0)
            ks_test_halt(0, "h2h4_res2");
        u64 tok2 = ks_le64(res_buf);
        ks_zero(blk_real, 4096); ks_wr_le64(blk_real, tok2); ks_wr_le32(blk_real + 8, 1u);
        ks_wr_le32(blk_real + 16, 7u); ks_cpy(blk_real + 24, "REALBLK", 7);
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_SEAL_BLOCK, 0, 0, (u64)blk_real, 4096, &rdx) != 0)
            ks_test_halt(0, "h2h4_seal_real");
        ks_zero(stage_in, 56); ks_wr_le64(stage_in, tok2); ks_wr_le64(stage_in + 8, 2ULL);
        aosk_compute_manifest_root(2ULL, blk_real + 0x30, NULL, 0u, stage_in + 16);
        ks_wr_le32(stage_in + 48, 248u);
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_STAGE_ROOT, 0, 0, (u64)stage_in, 56, &rdx) != 0)
            ks_test_halt(0, "h2h4_stage2");
        ks_wr_le64(com_in, tok2); ks_wr_le64(com_in + 8, 2ULL);
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_COMMIT, 0, 0, (u64)com_in, 16, &rdx) != 0)
            ks_test_halt(0, "h2h4_commit2");
        /* Save gen-2 manifest sector (bseq=0) from disk before moving to gen 3. */
        if (blk_kernel_rw4k_timeout(aosk_manifest_disk_sec(2ULL), sb_g2, 0, 500) != 0)
            ks_test_halt(0, "h2h4_read_sb2");
        /* (3) Uncommitted same-gen blk_sub MUST fail UNSEAL_BLOCK; committed blk_real MUST succeed! */
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_UNSEAL_BLOCK, 0, 0, (u64)blk_sub, 4096, &rdx) != AOS_EAOSK_STALE)
            ks_test_halt(0, "h2h4_unseal_same_gen_sub_reject");
        static u8 blk_real_copy[4096];
        ks_cpy(blk_real_copy, blk_real, 4096);
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_UNSEAL_BLOCK, 0, 0, (u64)blk_real_copy, 4096, &rdx) != 0 ||
            !ks_ct_eq(blk_real_copy + 32, (const u8 *)"REALBLK", 7))
            ks_test_halt(0, "h2h4_unseal_real_ok");

        /* Gen 3: commit bseq=2 cleanly. */
        ks_wr_le64(res_buf + 0, 3ULL); ks_wr_le32(res_buf + 8, 2u); ks_wr_le32(res_buf + 12, 0u);
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_RESERVE, 0, 0, (u64)res_buf, 24, &rdx) != 0)
            ks_test_halt(0, "h2h4_res3");
        u64 tok3 = ks_le64(res_buf);
        ks_zero(blk_g3, 4096); ks_wr_le64(blk_g3, tok3); ks_wr_le32(blk_g3 + 8, 2u);
        ks_wr_le32(blk_g3 + 16, 4u); ks_cpy(blk_g3 + 24, "GEN3", 4);
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_SEAL_BLOCK, 0, 0, (u64)blk_g3, 4096, &rdx) != 0)
            ks_test_halt(0, "h2h4_seal3");
        ks_zero(stage_in, 56); ks_wr_le64(stage_in, tok3); ks_wr_le64(stage_in + 8, 3ULL);
        aosk_compute_manifest_root(3ULL, blk_g3 + 0x30, NULL, 0u, stage_in + 16);
        ks_wr_le32(stage_in + 48, 249u);
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_STAGE_ROOT, 0, 0, (u64)stage_in, 56, &rdx) != 0)
            ks_test_halt(0, "h2h4_stage3");
        ks_wr_le64(com_in, tok3); ks_wr_le64(com_in + 8, 3ULL);
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_COMMIT, 0, 0, (u64)com_in, 16, &rdx) != 0)
            ks_test_halt(0, "h2h4_commit3");
        u32 lba_b1_g3 = g_cur_seq_lba[1];

        /* (4) Stale gen-2 superblock (bseq=0) MUST fail UNSEAL_BLOCK at gen 3! */
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_UNSEAL_BLOCK, 0, 0, (u64)sb_g2, 4096, &rdx) != AOS_EAOSK_STALE)
            ks_test_halt(0, "h2h4_stale_sb_unseal_reject");

        /* (5) Sol H4: Stage gen 4 (PEND_STAGED), corrupt gen-4 disk slot while gen-3 slot stays intact,
         * wipe RAM, and verify RECONCILE falls back to Case 3 (retains gen 3, burns gen-4 floor)! */
        ks_wr_le64(res_buf + 0, 4ULL); ks_wr_le32(res_buf + 8, 3u); ks_wr_le32(res_buf + 12, 0u);
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_RESERVE, 0, 0, (u64)res_buf, 24, &rdx) != 0)
            ks_test_halt(0, "h2h4_res4");
        u64 tok4 = ks_le64(res_buf);
        u64 g4_pend_floor = ks_le64(res_buf + 16);
        static u8 blk_g4[4096], bad_sb4[4096];
        ks_zero(blk_g4, 4096); ks_wr_le64(blk_g4, tok4); ks_wr_le32(blk_g4 + 8, 3u);
        ks_wr_le32(blk_g4 + 16, 4u); ks_cpy(blk_g4 + 24, "GEN4", 4);
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_SEAL_BLOCK, 0, 0, (u64)blk_g4, 4096, &rdx) != 0)
            ks_test_halt(0, "h2h4_seal4");
        ks_zero(stage_in, 56); ks_wr_le64(stage_in, tok4); ks_wr_le64(stage_in + 8, 4ULL);
        aosk_compute_manifest_root(4ULL, blk_g4 + 0x30, NULL, 0u, stage_in + 16);
        ks_wr_le32(stage_in + 48, 250u);
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_STAGE_ROOT, 0, 0, (u64)stage_in, 56, &rdx) != 0)
            ks_test_halt(0, "h2h4_stage4");
        /* Corrupt gen-4's alternating manifest slot on disk (slot B = 8216), leaving gen-3's slot A intact! */
        if (blk_kernel_rw4k_timeout(aosk_manifest_disk_sec(4ULL), bad_sb4, 0, 500) != 0)
            ks_test_halt(0, "h2h4_read_sb4");
        bad_sb4[128] ^= 0x5Au;
        if (blk_kernel_rw4k_timeout(aosk_manifest_disk_sec(4ULL), bad_sb4, 1, 500) != 0)
            ks_test_halt(0, "h2h4_corrupt_sb4");
        /* Simulate crash wipe of RAM state, then RECONCILE -> Case 3 fallback to valid cur (gen 3)! */
        ks_zero(g_r3_live_bitmap, sizeof g_r3_live_bitmap);
        ks_zero(g_r3_staged_bitmap, sizeof g_r3_staged_bitmap);
        ks_zero(g_cur_seq_gen, sizeof g_cur_seq_gen);
        ks_zero(g_cur_seq_lba, sizeof g_cur_seq_lba);
        ks_zero(g_cur_seq_wctr, sizeof g_cur_seq_wctr);
        ks_zero(g_cur_seq_tag, sizeof g_cur_seq_tag);
        g_aosk_tx_token = 0; g_r3_write_frozen = 0; g_r3_bitmap_ready = 0;
        u8 rec[56];
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_RECONCILE, 0, 0, (u64)rec, 56, &rdx) != 0 ||
            rdx != BOOT_COMMITTED_REPAIR || ks_le64(rec) != 3ULL || ks_le64(rec + 8) < g4_pend_floor ||
            g_r3_bitmap_ready != 1)
            ks_test_halt(0, "h2h4_case3_fallback_reconcile");
        /* Retained gen-2 blk_real MUST still unseal & stay write-protected; damaged gen-4 blk_g4 rejected! */
        ks_cpy(blk_real_copy, blk_real, 4096);
        if (kkeystore_r3_write_admit(lba_b1_g3) != 0 ||
            kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_UNSEAL_BLOCK, 0, 0, (u64)blk_real_copy, 4096, &rdx) != 0 ||
            !ks_ct_eq(blk_real_copy + 32, (const u8 *)"REALBLK", 7))
            ks_test_halt(0, "h2h4_case3_retained_ok");
        if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_UNSEAL_BLOCK, 0, 0, (u64)blk_g4, 4096, &rdx) != AOS_EAOSK_STALE)
            ks_test_halt(0, "h2h4_case3_g4_rejected");

        /* (6) L6: CAP_MINT targeting an already-dead domain must return AOS_ESTALE and leak 0 slots! */
        u32 live_before = 0u;
        for (u32 i = 0; i < 32u; i++) if (g_ks_caps[i].live) live_before++;
        kkeystore_on_dom_cut1(7u, 1ULL);
        u8 dead_mint[32];
        ks_zero(dead_mint, 32);
        ks_wr_le32(dead_mint + 0, 7u);
        ks_wr_le32(dead_mint + 4, KS_OP_MASK_R3);
        ks_wr_le32(dead_mint + 8, 0u);
        ks_cpy(dead_mint + 16, STORE_REGION3, 16);
        if (kkeystore_syscall(ST_ND, 2u, 1ULL, root_cap, KS_OP_CAP_MINT, 0, 0, (u64)dead_mint, 32, &rdx) != AOS_ESTALE)
            ks_test_halt(0, "h2h4_l6_mint_dead_dom");
        u32 live_after = 0u;
        for (u32 i = 0; i < 32u; i++) if (g_ks_caps[i].live) live_after++;
        if (live_after != live_before) ks_test_halt(0, "h2h4_l6_mint_leaked_slot");

        ks_test_halt(1, "h2_h4_regressions");
    }
}

void kkeystore_run_v21_genesis_crash_setup(u64 rel_svn) {
    /* Opus H1: commit GENESIS (gen 1, canonical empty root AOSK-GEN1-EMPTY-V1) to TPM_H_FRESH
     * and halt immediately BEFORE any gen-2 commit so the next cold boot of release unified.elf
     * exercises real gen-1 empty-root crash recovery + idempotent seeding! */
    kkeystore_init_root(rel_svn);
    u64 root_cap = ((u64)1u << 32) | 0u;
    u64 rdx = 0;
    u8 mint_buf[32];
    ks_zero(mint_buf, 32);
    ks_wr_le32(mint_buf + 0, 3u);
    ks_wr_le32(mint_buf + 4, KS_OP_MASK_R3);
    ks_wr_le32(mint_buf + 8, 0u);
    ks_cpy(mint_buf + 16, STORE_REGION3, 16);
    if (kkeystore_syscall(ST_ND, 2u, 1ULL, root_cap, KS_OP_CAP_MINT, 0, 0, (u64)mint_buf, 32, &rdx) != 0)
        ks_test_halt(0, "genesis_crash_mint");
    u64 files_cap = ks_le64(mint_buf);
    u8 rec[56];
    if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_RECONCILE, 0, 0, (u64)rec, 56, &rdx) != 0 ||
        rec[52] != 0u)
        ks_test_halt(0, "genesis_crash_reconcile");
    u8 gen_out[48];
    if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_GENESIS, 0, 0, (u64)gen_out, 48, &rdx) != 0 ||
        ks_le64(gen_out) != 1ULL)
        ks_test_halt(0, "genesis_crash_genesis");
    ks_test_halt(1, "genesis_crash_setup");
}

void kkeystore_run_v21_gen1_sb_crash_setup(u64 rel_svn) {
    /* R2 H-1 + L9: commit GENESIS (gen 1), RESERVE gen 2 (PEND_RESERVED in TPM_H_FRESH),
     * seal & write gen-2 data block (lba 3) AND gen-2 AOSKBLK1 superblock to slot 1 (blk1),
     * plus place an uncommitted AOSKBLK1 block whose ciphertext contains "AOSB"/"AOSL" at
     * 512B boundaries in slot 0 (blk0), then crash BEFORE STAGE_ROOT! */
    kkeystore_init_root(rel_svn);
    u64 root_cap = ((u64)1u << 32) | 0u;
    u64 rdx = 0;
    u8 mint_buf[32];
    ks_zero(mint_buf, 32);
    ks_wr_le32(mint_buf + 0, 3u);
    ks_wr_le32(mint_buf + 4, KS_OP_MASK_R3);
    ks_wr_le32(mint_buf + 8, 0u);
    ks_cpy(mint_buf + 16, STORE_REGION3, 16);
    if (kkeystore_syscall(ST_ND, 2u, 1ULL, root_cap, KS_OP_CAP_MINT, 0, 0, (u64)mint_buf, 32, &rdx) != 0)
        ks_test_halt(0, "gen1_sb_mint");
    u64 files_cap = ks_le64(mint_buf);
    u8 rec[56];
    if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_RECONCILE, 0, 0, (u64)rec, 56, &rdx) != 0 ||
        rec[52] != 0u)
        ks_test_halt(0, "gen1_sb_reconcile");
    u8 gen_out[48];
    if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_GENESIS, 0, 0, (u64)gen_out, 48, &rdx) != 0 ||
        ks_le64(gen_out) != 1ULL)
        ks_test_halt(0, "gen1_sb_genesis");
    /* RESERVE gen 2 (2 blocks: data + superblock) -> TPM_H_FRESH has PEND_RESERVED, cur_gen = 1. */
    u8 res_buf[24];
    ks_zero(res_buf, 24);
    ks_wr_le64(res_buf + 0, 2ULL);
    ks_wr_le32(res_buf + 8, 2u);
    ks_wr_le32(res_buf + 12, 0u);
    if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_RESERVE, 0, 0, (u64)res_buf, 24, &rdx) != 0)
        ks_test_halt(0, "gen1_sb_reserve");
    u64 tok2 = ks_le64(res_buf);
    /* Seal & write gen-2 data block to rel_lba 3. */
    static u8 sec_buf[4096];
    ks_zero(sec_buf, 4096);
    ks_wr_le64(sec_buf, tok2);
    ks_wr_le32(sec_buf + 8, 1u);
    ks_wr_le16(sec_buf + 12, 0u);
    ks_wr_le32(sec_buf + 16, 16u);
    ks_cpy(sec_buf + 24, "AOSKOBJ1PRECRASH", 16);
    if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_SEAL_BLOCK, 0, 0, (u64)sec_buf, 4096, &rdx) != 0)
        ks_test_halt(0, "gen1_sb_seal_data");
    if (blk_kernel_rw4k_timeout(CAP_R3_MANIFEST_SLOT_A + 3ULL * 8ULL, sec_buf, 1, 500) != 0)
        ks_test_halt(0, "gen1_sb_write_data");
    /* Seal & write gen-2 superblock (AOSKBLK1) to slot 1 (CAP_R3_MANIFEST_SLOT_B). */
    ks_zero(sec_buf, 4096);
    ks_wr_le64(sec_buf, tok2);
    ks_wr_le32(sec_buf + 8, 0u);
    ks_wr_le16(sec_buf + 12, 1u);
    ks_wr_le32(sec_buf + 16, 1192u);
    ks_cpy(sec_buf + 24, "AOSKSB01", 8);
    ks_wr_le64(sec_buf + 24 + 8, 2ULL);
    if (kkeystore_syscall(ST_ND, 3u, 1ULL, files_cap, KS_OP_AOSK_SEAL_BLOCK, 0, 0, (u64)sec_buf, 4096, &rdx) != 0)
        ks_test_halt(0, "gen1_sb_seal_sb");
    if (blk_kernel_rw4k_timeout(CAP_R3_MANIFEST_SLOT_B, sec_buf, 1, 500) != 0)
        ks_test_halt(0, "gen1_sb_write_sb");
    /* L9: also write an uncommitted AOSKBLK1 sector in slot 0 whose ciphertext body contains
     * "AOSB" at offset 512 and "AOSL" at offset 1024 to prove AOSKBLK1 skips plaintext scanning! */
    ks_zero(sec_buf, 4096);
    ks_cpy(sec_buf, "AOSKBLK1", 8);
    ks_cpy(sec_buf + 512, "AOSB", 4);
    ks_cpy(sec_buf + 1024, "AOSL", 4);
    if (blk_kernel_rw4k_timeout(CAP_R3_MANIFEST_SLOT_A, sec_buf, 1, 500) != 0)
        ks_test_halt(0, "gen1_sb_write_l9");
    /* Crash BEFORE STAGE_ROOT! */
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
    u32 sl = 32u;
    for (u32 i = 1u; i < 32u; i++) {
        if (!g_ks_caps[i].live && !g_ks_caps[i].retired) { sl = i; break; }
    }
    u64 cap = 0ULL;
    if (sl < 32u) {
        u32 ep = g_ks_caps[sl].slot_epoch + 1u;
        if (ep == 0u) ep = 1u;
        g_ks_caps[sl].boot_id = 1u;
        g_ks_caps[sl].owner_dom = 3u;
        g_ks_caps[sl].owner_gen = (u32)fgen;
        g_ks_caps[sl].slot_epoch = ep;
        g_ks_caps[sl].parent_slot = 0xFFFFFFFFu;
        g_ks_caps[sl].parent_epoch = 0u;
        ks_cpy(g_ks_caps[sl].store_id, STORE_REGION3, 16u);
        g_ks_caps[sl].op_mask = KS_OP_MASK_R3;
        g_ks_caps[sl].flags = 0u;
        g_ks_caps[sl].live = 1u;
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
