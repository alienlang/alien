/* AMPK Metal text STEP compute kernels (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 5, 6.3, 8.4).
 * Dual-compile subset: valid MSL 3.x and C++17 (through tests/ml_mobile/msl_cpu_emu.cpp shim).
 * Never calls MSL '/' or 'sqrt' in exact paths; uses fma ONLY inside ampk_f32_div / ampk_f32_sqrt. */
#if defined(__METAL_VERSION__)
#include <metal_stdlib>
#include <metal_simdgroup_matrix>
using namespace metal;
#pragma STDC FP_CONTRACT OFF
#define TG threadgroup
#define TGP threadgroup
#else
#if defined(__clang__)
#pragma STDC FP_CONTRACT OFF
#pragma clang fp contract(off)
#endif
#define TG static
#define TGP
#endif

#ifndef AMPK_METAL_ABI_H
struct ampk_mtl_gpu_ctrl { uint status, argmax_idx; float argmax_val; uint reserved[13]; };
struct ampk_mtl_op_args {
    ulong status_off, in0_off, in1_off, out_off, wq_off, ws_off, aux_off, kv_base_off, kv_side_stride, kv_head_stride;
    uint in0_stride, in1_stride, out_stride, op, flags, n_rows, pos, dim0, dim1, dim2, dt, layout, kv_row_bytes;
    float f0; uint pad0, pad1;
};
struct ampk_mtl_probe_args { uint mode, count, base, fault_tg, fault_lane, fault_code, pad0, pad1; };
#endif

typedef float V;
typedef uint I;
typedef ulong L;
typedef ushort H;
typedef uchar B;
typedef bool K0;
typedef uint2 U2;
typedef simdgroup_float8x8 M8;
#define SI static inline
#define KV kernel void
#define R return
#define EL else
#define CN continue
#define DV device const
#define DU device B
#define DC DV B
#define DF device V
#define CF DV V
#define DI device I
#define CI DV I
#define AU device atomic_uint
#define TH thread
#define TC TH const
#define TI TH int
#define F(x) as_type<V>(x)
#define U(x) as_type<I>(x)
#define D ampk_f32_div
#define Q ampk_f32_sqrt
#define E3 0x7F800000u
#define A3 0x7FFFFFFFu
#define M2 0x7FFFFFu
#define O3 0x3F800000u
#define T3 0x3FFFFFFFu
#define QN 0x7FC00000u
#define SN 0x80000000u
#define MF 0x0F0F0F0Fu
#define H7 0x7C00u
#define H8 0x8000u
#define H9 0x7FFFu
#define B2 (1u << 23)
#define MR memory_order_relaxed
#define AL(x) atomic_load_explicit((x), MR)
#define AS(x, v) atomic_store_explicit((x), (v), MR)
#define TB threadgroup_barrier(mem_flags::mem_threadgroup)
#define SB simdgroup_barrier(mem_flags::mem_threadgroup)
#define SX(x, k) simd_shuffle_xor(x, k)
#define Z4(x) ((x) = (x) + SX(x, 1), (x) = (x) + SX(x, 2))
#define LP(i, n) for (I i = 0; i < I(n); i++)
#define L2 LP(i, 2) LP(j, 2)
#define FR(i, s, n, d) for (I i = (s); i < I(n); i += I(d))
#define I0(r) (S + a.in0_off + L(r) * IS)
#define O0(r) (S + a.out_off + L(r) * OS)
#define WQ (W + a.wq_off)
#define AX (X + a.aux_off)
#define SO a.status_off
#define IS a.in0_stride
#define OS a.out_stride
#define AF a.flags
#define NR a.n_rows
#define LY a.layout
#define N0 a.dim0
#define D1 a.dim1
#define D2 a.dim2
#define WS a.ws_off
#define L1(p) f16(W2(p))
#define L3(p) F(W4(p))
#define S8(x) V(s8(x))
#define B8(w, j) B((w) >> ((j) * 8))
#define R8(p) (((p[0] + p[1]) + (p[2] + p[3])) + ((p[4] + p[5]) + (p[6] + p[7])))
#define FL(c) fail(S, SO, c)
#define FE FL(5); AS(&er, 1u)
#define FI(k) F(iu[k])
#define NN(x) if ((U(x) & A3) > E3) R F(QN)
#define KA DU *S [[buffer(0)]], DC *W [[buffer(1)]], DC *X [[buffer(2)]], constant ampk_mtl_op_args &a [[buffer(3)]]
#define G1 I g [[threadgroup_position_in_grid]], I t [[thread_index_in_threadgroup]], I p [[threads_per_threadgroup]]
#define GS I s [[simdgroup_index_in_threadgroup]], I l [[thread_index_in_simdgroup]]
#define G2 U2 g [[threadgroup_position_in_grid]], I t [[thread_index_in_threadgroup]], GS
#define AB TG I ab[1]; if (!t) ab[0] = AL((AU *)(S + SO)); TB; if (ab[0]) R
#define AR AB; if (g >= NR) R
#define AE TG I ab[1]; TG atomic_uint er; if (!t) { ab[0] = AL((AU *)(S + SO)); AS(&er, 0u); } TB

/* ---- Low-level loads/stores, finiteness, and atomic status publication ---- */

SI int s8(B b) { R int(int8_t(b)); }
SI int s16(H v) { R int(int16_t(v)); }
#if defined(__METAL_VERSION__)
SI H W2(DC *p) { R *(DV H *)p; }
SI I W4(DC *p) { R as_type<I>(*(DV packed_ushort2 *)p); }
SI U2 W8(DC *p) { R as_type<U2>(*(DV packed_ushort4 *)p); }
#define C4(x) int4(as_type<char4>(x))
SI int p4(int4 x, int4 y) { R x.x * y.x + x.y * y.y + x.z * y.z + x.w * y.w; }
SI int d4(I w, I a) { R p4(C4(w), C4(a)); }
SI int u4(I w, I a) { R p4(int4(as_type<uchar4>(w)), C4(a)); }
SI int s4(I a) { R p4(C4(a), 1); }
#else
SI H W2(DC *p) { R H(p[0]) | (H(p[1]) << 8); }
SI I W4(DC *p) { R I(W2(p)) | (I(W2(p + 2)) << 16); }
SI U2 W8(DC *p) { R U2{W4(p), W4(p + 4)}; }
SI int p4(I w, I a, K0 u) { int r = 0; LP(k, 4) r += (u ? int(B8(w, k)) : s8(B8(w, k))) * s8(B8(a, k)); R r; }
SI int d4(I w, I a) { R p4(w, a, 0); }
SI int u4(I w, I a) { R p4(w, a, 1); }
SI int s4(I a) { R p4(0x01010101u, a, 1); }
#endif
SI int q4d(I z, I a, I b) { R u4(z & MF, a) + u4((z >> 4) & MF, b); }
SI I m6(I w, I h, I s) { R (w & MF) | (((h >> s) & 0x03030303u) << 4); }
SI void st16(DU *p, H v) { p[0] = B(v); p[1] = B(v >> 8); }
SI K0 fin(V f) { R (U(f) & E3) != E3; }
SI int od(I u) { R !(u & A3) ? 0 : ((u & SN) ? -int(u & A3) : int(u)); }
SI K0 gt(I bi, int bo, I i, int o) { R bi == ~0u || o > bo || (o == bo && i < bi); }
SI int cl8(int q) { R q > 127 ? 127 : (q < -127 ? -127 : q); }
SI I clm(I k) { R k < O3 ? O3 : (k > T3 ? T3 : k); }

SI void fail(DU *S, L o, I c) {
    AU *st = (AU *)(S + o); I e = 0;
    while (!atomic_compare_exchange_weak_explicit(st, &e, c, MR, MR) && !e) {}
}

SI V nrm(I a, TI *e) {
    int x = int(a >> 23) - 127; I s = a & M2;
    if (x == -127) { x = -126; while (!(s & B2)) { s <<= 1; x--; } s &= M2; }
    *e = x; R F(O3 | s);
}

/* ---- Correctly rounded binary32 div and sqrt using ONLY +, -, *, fma (Section 8.4) ---- */

SI V ampk_f32_div(V a, V b) {
    I x = U(a), y = U(b), g = (x ^ y) & SN, u = x & A3, v = y & A3;
    if (u > E3 || v > E3 || (!u && !v) || (u == E3 && v == E3)) R F(QN);
    if (u == E3 || !v) R F(g | E3);
    if (!u || v == E3) R F(g);
    int c = 0, d = 0; V f = nrm(u, &c), h = nrm(v, &d); int e = c - d;
    if (f < h) { f = f * 2.f; e--; }
    V z = F(0x7EF127EAu - U(h));
    LP(i, 3) z = fma(fma(-h, z, 1.f), z, z);
    V q = f * z; q = fma(fma(-q, h, f), z, q);
    I k = clm(U(q));
    V r = fma(-F(k), h, f);
    while (r < 0.f) r = fma(-F(--k), h, f);
    while (k < T3) { V w = fma(-F(k + 1), h, f); if (w >= 0.f) { k++; r = w; } EL break; }
    I m = B2 | (k & M2);
    if (e > 127) R F(g | E3);
    if (e >= -126) {
        V o = h * F(0x33800000u);
        if (r > o || (r == o && (m & 1))) { m++; if (m == (1u << 24)) { m = B2; e++; } }
        R e > 127 ? F(g | E3) : F(g | (I(e + 127) << 23) | (m & M2));
    }
    I j = I(-126 - e);
    if (j > 24) R F(g);
    if (j == 24) R F(g | (((m & M2) || r != 0.f) ? 1u : 0u));
    I t = m >> j, w = 1u << (j - 1);
    if ((m & w) && ((m & (w - 1)) || r != 0.f || (t & 1))) t++;
    R F(g | t);
}

SI V ampk_f32_sqrt(V x) {
    I u = U(x);
    if (!(u & A3)) R x;
    if ((u & A3) > E3 || (u & SN)) R F(QN);
    if (u == E3) R x;
    int e = 0; I a = U(nrm(u, &e)) & M2, b = I(e + 150), c = ((127 + (b & 1)) << 23) | a;
    V m = F(c), y = F(0x5F375A86u - (c >> 1)), h = 0.5f * m;
    LP(i, 2) y = y * fma(-h, y * y, 1.5f);
    V s = m * y; s = fma(fma(-s, s, m), 0.5f * y, s);
    I k = clm(U(s));
    s = F(k);
    while (k < T3 && fma(-s, F(k + 1), m) > 0.f) s = F(++k);
    while (k > O3 && fma(-s, F(k - 1), m) <= 0.f) s = F(--k);
    R F((((b >> 1) + 52) << 23) | (k & M2));
}

/* ---- Exact CPU numerics & elementary polynomials (no fma, no MSL / or sqrt) ---- */

SI V fn(H h) { I s = I(h & H8) << 16, a = h & H9; R F(s | (a ? ((a + 0x1C000u) << 13) : 0u)); }
SI K0 fk(H h) { I a = h & H9; R !a || I(a - 1024u) < 0x7800u; }
#define SH(m, n) if (a < m) { a <<= n; k += n; }
SI V f16(H h) {
    I s = I(h & H8) << 16, a = h & H9;
    if (I(a - 1024u) < 0x7800u) R F(s | ((a + 0x1C000u) << 13));
    if (!a) R F(s);
    if (a >= H7) R F(s | E3 | ((a & 1023) << 13));
    I k = 1; SH(32, 5) SH(128, 3) SH(256, 2) SH(512, 1)
    R F(s | ((113 - k) << 23) | ((a & 511) << 14));
}

SI H t16(I x) {
    I a = x & A3; H s = H((x >> 16) & H8);
    if (a > E3) R 0x7E00u;
    if (a >= 0x477FF000u) R H(s | H7);
    if (a >= 0x38800000u) {
        I m = a & M2, h = (((a >> 23) - 112) << 10) | (m >> 13), r = m & 0x1FFFu;
        if (r > 0x1000u || (r == 0x1000u && (h & 1))) h++;
        R H(s | h);
    }
    if (a < 0x33000000u) R s;
    I m = (a & M2) | B2, c = 126 - (a >> 23), h = m >> c, r = m & ((1u << c) - 1), f = 1u << (c - 1);
    if (r > f || (r == f && (h & 1))) h++;
    R H(s | h);
}

SI V rne(V v) { V t = v + 12582912.f; R t - 12582912.f; }
SI V fmx(V a, V b) { R a > b ? a : (b > a ? b : (a == 0.f ? 0.f : a)); }

SI V sp2(V p, int k) {
    if (k > 127) R (p * F(191u << 23)) * F(I(63 + k) << 23);
    if (k < -126) { V s = F(63u << 23); int r = k + 64; R r < -126 ? ((p * s) * s) * F(I(191 + r) << 23) : (p * s) * F(I(127 + r) << 23); }
    R p * F(I(127 + k) << 23);
}

SI V exf(V x) {
    NN(x); if (x == 0.f) R 1.f; if (x <= -103.972076f) R 0.f; if (x >= 88.722839f) R F(E3);
    V k = rne(x * F(0x3FB8AA3Bu)), r = (x - k * F(0x3F317200u)) - k * F(0x35BFBE8Eu), p = F(0x3AB60B61u);
    p = p * r + F(0x3C088889u); p = p * r + F(0x3D2AAAABu); p = p * r + F(0x3E2AAAABu);
    p = p * r + 0.5f; p = p * r + 1.f; p = p * r + 1.f;
    R sp2(p, int(k));
}

SI V exd(V a, V b) { if (a == b) R 1.f; V d = a - b; R (!fin(d) || d <= -103.972076f) ? 0.f : exf(d); }
SI V sigf(V x) { NN(x); if (x >= 0.f) { V e = exf(-x); R D(1.f, 1.f + e); } V e = exf(x); R D(e, 1.f + e); }
SI V silf(V x) { R x * sigf(x); }

SI V tnf(V x) {
    I u = U(x); NN(x); V a = F(u & A3); if (a >= 9.0109138f) R (u & SN) ? -1.f : 1.f;
    if (a == 0.f) R x;
    V e = exf(-2.f * a), r = D(1.f - e, 1.f + e); R (u & SN) ? -r : r;
}

SI V erff(V x) {
    I u = U(x); NN(x); V a = F(u & A3); if (a >= 4.f) R (u & SN) ? -1.f : 1.f;
    V t = D(1.f, 1.f + 0.3275911f * a), p = 1.061405429f;
    p = p * t - 1.453152027f; p = p * t + 1.421413741f; p = p * t - 0.284496736f; p = p * t + 0.254829592f;
    V y = 1.f - (p * t) * exf(-(a * a)); R (u & SN) ? -y : y;
}

/* ---- Shared quantizers, Q4_K header decode, and unified weight decoders ---- */

SI void q4(DC *s, I i, TI *o, TI *m) {
    if (i < 4) { *o = int(s[i] & 63); *m = int(s[i + 4] & 63); }
    EL { *o = int((s[i + 4] & 15) | ((s[i - 4] >> 6) << 4)); *m = int((s[i + 4] >> 4) | ((s[i] >> 6) << 4)); }
}

SI I q32(TC V *x, TH B *o, K0 v) {
    I u = 0; LP(j, 32) { I a = U(x[j]) & A3; if ((a & E3) == E3) R 5; if (a > u) u = a; }
    V m = F(u); H h = t16(U(D(m, 127.f))); if (h == H7) R 6;
    I n = v ? 34 : 36; if (!h) { LP(j, n) o[j] = 0; R 0; }
    V d = D(127.f, m); int s = 0; I q = v ? 2 : 4;
    LP(j, 32) { int e = cl8(int(rne(x[j] * d))); o[q + j] = B(e); s += e; }
    o[0] = B(h); o[1] = B(h >> 8);
    if (!v) { H z = H(s); o[2] = B(z); o[3] = B(z >> 8); }
    R 0;
}

SI I q3(TC V *m, DU *d, K0 v) { B o[36]; I r = q32(m, o, v); if (!r) LP(j, v ? 34 : 36) d[j] = o[j]; R r; }

struct QC { CF *x, *w, *b; V m, d; I k, N; K0 h; };

SI V evv(TC QC &c, I i, TH K0 *o) {
    if (!c.k) { V v = c.x[i]; if (!fin(v)) *o = 0; R v; }
    if (c.k == 1) { V v = D(c.x[i] - c.m, c.d) * c.w[i]; v = c.h ? (v + c.b[i]) : v; if (!fin(v)) *o = 0; R v; }
    V g = c.x[i], u = c.x[c.N + i]; if (!fin(g) || !fin(u)) { *o = 0; R 0.f; }
    V v = silf(g) * u; if (!fin(v)) *o = 0; R v;
}

SI void qr(DU *S, L o, I f, TC QC &c, DU *d, I t, I p) {
    if (f & 1) {
        FR(k, t, c.N >> 5, p) {
            V m[32]; K0 z = 1; LP(j, 32) { m[j] = evv(c, k * 32 + j, &z); if (!z) break; }
            I r = z ? q3(m, d + L(k) * 36, 0) : 5;
            if (r) fail(S, o, r);
        }
    } EL if (f & 2) {
        FR(k, t, c.N >> 8, p) {
            DU *b = d + L(k) * 276; I u = 0; K0 z = 0;
            LP(j, 256) { K0 e = 1; V v = evv(c, k * 256 + j, &e); if (!e) { z = 1; break; } I a = U(v) & A3; if (a > u) u = a; }
            if (z) { fail(S, o, 5); CN; }
            if (u > 0x5F800000u) { fail(S, o, 6); CN; }
            if (u < 0x17800000u) { LP(j, 276) b[j] = 0; CN; }
            V m = F(u), e = D(127.f, m); I w = U(D(m, 127.f)); st16(b, H(w)); st16(b + 2, H(w >> 16));
            LP(g, 8) {
                int s = 0;
                LP(j, 32) { K0 r = 1; int q = cl8(int(rne(evv(c, k * 256 + g * 32 + j, &r) * e))); b[20 + g * 32 + j] = B(q); s += q; }
                st16(b + 4 + g * 2, H(s));
            }
        }
    }
}

SI DC *bq(DC *q, DC *s, I y, I c, I n, I r, I b, TH V *d, TH I *F0, TH I *L0, TH I *C0) {
    I h = y ? (y + 1u) : 0u, f = 1u << h, g = r >> h, l = r & (f - 1u);
    *F0 = f; *L0 = l; *C0 = y == 2 ? 8u : c;
    DC *u = y ? (q + (L(g) * n + b) * f * c) : (q + (L(r) * n + b) * (c + 2) + 2);
    *d = y ? L1(s + ((L(g) * n + b) * f + l) * 2) : L1(u - 2);
    R u;
}

SI void kp(DC *q, DC *s, I d, I y, L o, DC *TH &h, DC *TH &b) {
    if (d == 12) { h = y == 3 ? (s + o * 16) : (q + o * 144); b = y == 3 ? (q + o * 128) : (h + 16); }
    EL { b = y == 3 ? (q + o * 192) : (q + o * 210); h = y == 3 ? (s + o * 18) : (b + 192); }
}

SI void dw8(DC *q, DC *s, I d, I y, I K, I r, I k, TH V *o) {
    if (d == 8 || d == 2) {
        K0 c = d == 2; I u = k & 31, h = u >> 4, a = c ? (u & 15) : u, f = 1, l = 0, w = 1; V v = 0;
        DC *b = bq(q, s, y, c ? 16 : 32, K >> 5, r, k >> 5, &v, &f, &l, &w), *e = b + ((a / w) * f + l) * w + (a % w);
        I m = (c && y) ? 0x88888888u : 0u;
        LP(i, 2) { I z = W4(e + i * 4) ^ m; LP(j, 4) { B g = B8(z, j); o[i * 4 + j] = v * V(c ? ((h ? int(g >> 4) : int(g & 15)) - 8) : s8(g)); } }
        R;
    }
    I e = k & 255; DC *h, *b; kp(q, s, d, y, L(r) * (K >> 8) + (k >> 8), h, b);
    if (d == 12) {
        I p = e >> 6, f = (e >> 5) & 1; int c = 0, m = 0; q4(h + 4, 2 * p + f, &c, &m);
        V x = L1(h) * V(c), z = L1(h + 2) * V(m); DC *u = b + p * 32 + (e & 31);
        LP(i, 2) { I w = W4(u + i * 4); LP(j, 4) { B g = B8(w, j); o[i * 4 + j] = x * V(f ? (g >> 4) : (g & 15)) - z; } }
        R;
    }
    I f = e >> 7, m = e & 127, c = m >> 5, g = m & 31;
    V x = L1(h + 16) * S8(h[f * 8 + (g >> 4) + c * 2]);
    DC *u = b + f * 64 + ((c & 1) ? 32 : 0) + g, *v = b + 128 + f * 32 + g;
    LP(i, 2) {
        I z = W4(u + i * 4), w = W4(v + i * 4);
        LP(j, 4) { B p = B8(z, j), a = B8(w, j); o[i * 4 + j] = x * V(int((c >= 2 ? (p >> 4) : (p & 15)) | (((a >> (c * 2)) & 3) << 4)) - 32); }
    }
}

SI V bd(DC *q, DC *s, TC I *v, V da, int sa, I d, I y, I nb, I r, I b) {
    K0 c = d == 2; I k = c ? 16 : 32, f = 1, l = 0, w = 1; V dw = 0;
    DC *u = bq(q, s, y, k, nb, r, b, &dw, &f, &l, &w) + l * w;
    I t = y == 2 ? 64u : 8u, m = (c && y) ? 0x88888888u : 0u; int n = 0;
    if (c) { LP(j, 2) { U2 z = W8(u + j * t); n += q4d(z.x ^ m, v[2 * j], v[4 + 2 * j]) + q4d(z.y ^ m, v[2 * j + 1], v[5 + 2 * j]); } n -= sa; }
    EL LP(j, 4) { U2 z = W8(u + j * t); n += d4(z.x, v[2 * j]) + d4(z.y, v[2 * j + 1]); }
    R V(n) * (dw * da);
}

/* ---- 12 Compute Kernels ---- */

KV ampk_k_embed(KA, G1) {
    AR;
    int k = int(W4(I0(g))); if (k < 0 || I(k) >= D1) { if (!t) FL(1); R; }
    I r = I(k), K = N0, dt = a.dt; DU *o = O0(g); DF *d = (DF *)o; DC *q = WQ, *s = W + WS;
    if (!dt) { DI *u = (DI *)o; CI *v = (CI *)q + L(r) * K; FR(j, t, K, p) u[j] = v[j]; }
    EL if (dt == 1) { FR(j, t, K, p) d[j] = L1(q + (L(r) * K + j) * 2); }
    EL { FR(j, t * 8, K, p * 8) { V v[8]; dw8(q, s, dt, LY, K, r, j, v); LP(i, 8) d[j + i] = v[i]; } }
}

KV ampk_k_norm(KA, G1) {
    TG V q[8], u[2]; AR;
    CF *x = (CF *)I0(g), *w = (CF *)WQ; K0 e = a.op == 3, f = e && (AF & 4); CF *b = f ? (CF *)AX : w;
    I n = N0; V z = D(1.f, V(n));
    if (e) { if (t < 8) { V s = 0; FR(j, t, n, 8) s = s + x[j]; q[t] = s; } TB; if (!t) u[0] = R8(q) * z; TB; }
    EL if (!t) u[0] = 0;
    TB; V m = u[0];
    if (t < 8) { V s = 0; FR(j, t, n, 8) { V d = e ? (x[j] - m) : x[j]; s = s + d * d; } q[t] = s; }
    TB; if (!t) { V v = R8(q) * z + a.f0; if (!fin(v)) { FL(5); ab[0] = 1; } EL u[1] = Q(v); }
    TB; if (ab[0]) R;
    V d = u[1]; DU *o = O0(g);
    if (AF & 3) { QC c = {x, w, b, m, d, 1, n, f}; qr(S, SO, AF, c, o, t, p); }
    EL { DF *y = (DF *)o; FR(j, t, n, p) { V v = D(x[j] - m, d) * w[j]; y[j] = f ? (v + b[j]) : v; } }
}

KV ampk_k_head_rmsnorm(KA, G1) {
    TG V q[8], u[1]; AB; I D0 = N0; if (g >= NR * D0) R;
    I r = g / D0, h = g % D0, d = D2, c = OS ? OS : IS;
    L o = OS ? a.out_off : a.in0_off;
    CF *x = (CF *)I0(r) + L(h) * d, *w = (CF *)WQ; DF *y = (DF *)(S + o + L(r) * c) + L(h) * d;
    if (t < 8) { V s = 0; FR(j, t, d, 8) s = s + x[j] * x[j]; q[t] = s; }
    TB; if (!t) { V v = R8(q) * D(1.f, V(d)) + a.f0; if (!fin(v)) { FL(5); ab[0] = 1; } EL u[0] = Q(v); }
    TB; if (ab[0]) R;
    V m = u[0]; FR(j, t, d, p) y[j] = D(x[j], m) * w[j];
}

KV ampk_k_quant_a8(KA, G1) {
    AR;
    CF *x = (CF *)I0(g); QC c = {x, x, x, 0, 1.f, 0, N0, 0};
    qr(S, SO, AF, c, O0(g), t, p);
}

SI void mst(DU *S, DC *X, constant ampk_mtl_op_args &a, I r, I c, V v) {
    if (AF & 4) v = v + L3(AX + L(c) * 4);
    if ((AF & 0x10000u) && !fin(v)) FL(5); EL ((DF *)O0(r))[c] = v;
}

KV ampk_k_matmul_decode(KA, G2, U2 p [[threads_per_threadgroup]]) {
    AB;
    I K = (g.x * (p.x >> 5) + s) * 4, y = g.y, N = D1, d = a.dt; K0 T = y < NR;
    V c[4] = {0}; DC *P = I0(T ? y : 0), *q = WQ, *Y = W + WS;
    if (T && K < N) {
        if (d == 8 || d == 2) {
            I n = N0 >> 5;
            FR(b, l, n, 32) {
                DC *u = P + L(b) * 36; V A = L1(u); I v[8]; int z = 0;
                LP(k, 4) { U2 w = W8(u + 4 + k * 8); v[2 * k] = w.x; v[2 * k + 1] = w.y; if (d == 2) z += s4(w.x) + s4(w.y); }
                LP(i, 4) if (K + i < N) c[i] = c[i] + bd(q, Y, v, A, z * 8, d, LY, n, K + i, b);
            }
        } EL {
            I n = N0 >> 8, r = l & 3, f = r >> 1, e = r & 1; K0 C = d == 12;
            FR(o, 0, n, 8) {
                I b = o + (l >> 2); K0 Z = b < n; DC *u = P + L(Z ? b : 0) * 276; V A = Z ? L3(u) : 0.f;
                I v[16]; int z[4] = {0};
                if (Z) {
                    if (C) {
                        z[0] = s16(W2(u + 4 + r * 4)); z[1] = s16(W2(u + 6 + r * 4));
                        LP(k, 16) v[k] = W4(u + 20 + r * 64 + k * 4);
                    } EL {
                        DC *h = u + 20 + f * 128 + e * 16;
                        LP(j, 4) { LP(k, 4) { I w = W4(h + j * 32 + k * 4); v[j * 4 + k] = w; z[j] += s4(w); } z[j] *= 32; }
                    }
                }
                LP(i, 4) {
                    int x = 0, m = 0; I w = K + i; DC *h = q, *J = q;
                    if (Z && w < N) {
                        kp(q, Y, d, LY, L(w) * n + b, h, J);
                        if (C) {
                            int s0 = 0, m0 = 0, s1 = 0, m1 = 0, i0 = 0, i1 = 0;
                            q4(h + 4, r * 2, &s0, &m0); q4(h + 4, r * 2 + 1, &s1, &m1);
                            DC *j = J + r * 32;
                            LP(k, 8) { I t0 = W4(j + k * 4); i0 += u4(t0 & MF, v[k]); i1 += u4((t0 >> 4) & MF, v[8 + k]); }
                            x = s0 * i0 + s1 * i1; m = m0 * z[0] + m1 * z[1];
                        } EL {
                            DC *a0 = J + f * 64 + e * 16, *a1 = a0 + 32, *ah = J + 128 + f * 32 + e * 16, *sc = h + f * 8 + e;
                            int g1[4]; LP(k, 4) g1[k] = -z[k];
                            LP(k, 4) {
                                I w0 = W4(a0 + k * 4), w1 = W4(a1 + k * 4), wh = W4(ah + k * 4);
                                g1[0] += u4(m6(w0, wh, 0), v[k]); g1[1] += u4(m6(w1, wh, 2), v[4 + k]);
                                g1[2] += u4(m6(w0 >> 4, wh, 4), v[8 + k]); g1[3] += u4(m6(w1 >> 4, wh, 6), v[12 + k]);
                            }
                            LP(k, 4) x += s8(sc[k * 2]) * g1[k];
                        }
                    }
                    Z4(x); if (C) Z4(m);
                    if (Z && !r && w < N) c[i] = c[i] + (C ? (V(x) * (L1(h) * A) - V(m) * (L1(h + 2) * A)) : (V(x) * (L1(h + 16) * A)));
                }
            }
        }
    }
    LP(i, 4) { V m = simd_sum(c[i]); I w = K + i; if (!l && T && w < N) mst(S, X, a, y, w, m); }
}

KV ampk_k_matmul_prefill(KA, G2) {
    TG V A[1152], T[1152], C[256]; AB;
    I m = g.y * 32, n = g.x * 32, M = NR, N = D1, K = N0, u = (s >> 1) * 16, v = (s & 1) * 16, r = t >> 2, c = (t & 3) << 3, rc = r * 36 + c;
    K0 ik = a.dt == 12 || a.dt == 14; DC *wq = WQ, *ws = W + WS;
    M8 z[2][2]; L2 z[i][j] = make_filled_simdgroup_matrix<V, 8, 8>(0);
    FR(o, 0, K, 32) {
        if (m + r < M && o + c < K) {
            I e = o + c; DC *q = I0(m + r) + L(e >> (ik ? 8 : 5)) * (ik ? 276 : 36);
            V d = ik ? L3(q) : L1(q); I f = (ik ? 20 : 4) + (e & (ik ? 255 : 31));
            LP(k, 2) { I w = W4(q + f + k * 4); LP(j, 4) A[rc + k * 4 + j] = d * S8(B8(w, j)); }
        } EL LP(j, 8) A[rc + j] = 0;
        if (n + r < N && o + c < K) { V q[8]; dw8(wq, ws, a.dt, LY, K, n + r, o + c, q); LP(j, 8) T[(c + j) * 36 + r] = q[j]; }
        EL LP(j, 8) T[(c + j) * 36 + r] = 0;
        TB;
        FR(k, 0, 32, 8) {
            M8 x[2], y[2];
            LP(i, 2) { simdgroup_load(x[i], A + (u + i * 8) * 36 + k, 36); simdgroup_load(y[i], T + k * 36 + v + i * 8, 36); }
            L2 simdgroup_multiply_accumulate(z[i][j], x[i], y[j], z[i][j]);
        }
        TB;
    }
    TGP V *q = C + s * 64;
    L2 {
        simdgroup_store(z[i][j], q, 8); SB;
        FR(e, l, 64, 32) { I x = m + u + i * 8 + (e >> 3), y = n + v + j * 8 + (e & 7); if (x < M && y < N) mst(S, X, a, x, y, q[e]); }
        SB;
    }
}

KV ampk_k_elem(KA, G1) {
    AR;
    CF *x = (CF *)I0(g); DU *o = O0(g); DF *y = (DF *)o; I N = N0, k = a.op;
    if (k == 7 || k == 8) { CF *b = (CF *)(S + a.in1_off + L(g) * a.in1_stride); FR(j, t, N, p) y[j] = k == 7 ? (x[j] + b[j]) : (x[j] * b[j]); }
    EL if (k == 17) { CF *e = (CF *)(WQ + L(a.pos + g) * L(N) * 4); FR(j, t, N, p) y[j] = x[j] + e[j]; }
    EL if (k == 9 || k == 11) {
        FR(j, t, N, p) {
            V v = x[j]; if (!fin(v)) { FL(5); CN; }
            if (k == 9) { y[j] = silf(v); CN; }
            I d = D1;
            V u = d == 1 ? (0.7978845608f * (v + 0.044715f * ((v * v) * v))) : (d == 2 ? (1.702f * v) : (v * F(0x3F3504F3u)));
            if (!fin(u)) FL(5);
            EL y[j] = d == 2 ? (v * sigf(u)) : (0.5f * v * (1.f + (d == 1 ? tnf(u) : erff(u))));
        }
    } EL if (k == 10) {
        if (AF & 3) { QC c = {x, x, x, 0, 1.f, 2, N, 0}; qr(S, SO, AF, c, o, t, p); }
        EL { FR(j, t, N, p) { if (!fin(x[j]) || !fin(x[N + j])) FL(5); EL y[j] = silf(x[j]) * x[N + j]; } }
    }
}

KV ampk_k_rope(KA, G1) {
    AR;
    I n = N0, h = D2, f = h >> 1, c = OS ? OS : IS; K0 y1 = LY == 1;
    L o = OS ? a.out_off : a.in0_off, z = L(a.pos + g) * L(f) * 4;
    CF *q = (CF *)I0(g), *C = (CF *)(WQ + z), *N = (CF *)(AX + z); DF *d = (DF *)(S + o + L(g) * c);
    FR(i, t, n * f, p) {
        I u = i / f, j = i % f, x = y1 ? (u * h + 2 * j) : (u * h + j), y = y1 ? (x + 1) : (x + f);
        V u0 = q[x], u1 = q[y], w = C[j], s = N[j]; d[x] = u0 * w - u1 * s; d[y] = u0 * s + u1 * w;
    }
}

KV ampk_k_kv_write(KA, G1) {
    TG I K[256]; AB; I m = D1; if (g >= NR * m) R;
    I r = g / m, h = g % m, d = D2, f = d >> 1, w = a.pos + r; L o = L(h) * L(d) * 4;
    DC *k0 = I0(r) + o, *v0 = S + a.in1_off + L(r) * a.in1_stride + o;
    CI *ki = (CI *)k0, *vi = (CI *)v0;
    if (AF & 8) {
        CF *q = (CF *)k0; L z = L(w) * L(f) * 4; CF *C = (CF *)(WQ + z), *N = (CF *)(AX + z); K0 n = LY == 1;
        FR(j, t, f, p) {
            I x = n ? (2 * j) : j, y = n ? (x + 1) : (x + f);
            V a0 = q[x], a1 = q[y], c = C[j], s = N[j]; K[x] = U(a0 * c - a1 * s); K[y] = U(a0 * s + a1 * c);
        }
    } EL FR(j, t, d, p) K[j] = ki[j];
    TB;
    DU *kd = S + a.kv_base_off + L(h) * a.kv_head_stride + L(w) * a.kv_row_bytes, *vd = kd + a.kv_side_stride;
    if (a.dt == 1) {
        FR(j, t, d, p) {
            I u = K[j], v = vi[j]; if ((u & E3) == E3 || (v & E3) == E3) { FL(5); CN; }
            H k = t16(u), e = t16(v);
            if ((k & H7) == H7 || (e & H7) == H7) FL(5); EL { st16(kd + 2 * j, k); st16(vd + 2 * j, e); }
        }
    } EL {
        FR(b, t, d >> 5, p) {
            V k[32], v[32]; LP(j, 32) { k[j] = F(K[b * 32 + j]); v[j] = F(vi[b * 32 + j]); }
            I x = q3(k, kd + L(b) * 34, 1), y = q3(v, vd + L(b) * 34, 1);
            if (x) FL(x); if (y) FL(y);
        }
    }
}

#define A2(f) { p0 = (p0 + f(h0) * Z[e]) + f(h1) * Z[e + 8]; p1 = (p1 + f(h2) * Z[e + 1]) + f(h3) * Z[e + 9]; }
#define P1(f) { LP(e, 16) u0 = u0 + E[j + e] * f(z[e]); }
#define P2(f) { LP(e, 16) u0 = u0 + E[j + e] * (f(z[e]) * S8(q0[e])); }
#define F6 for (; j + 15 < c; j += 16, y += 16 * b)
KV ampk_k_attn(KA, G1, GS) {
    TG V E[64], G[5], J[256], Z[256]; TG I M[64]; AE; I D0 = N0; if (ab[0] || g >= NR * D0) R;
    I r = g / D0, q = g % D0, h = D2, k = q / (D0 / D1), v = a.pos + r + 1, b = a.kv_row_bytes, n = p >> 2, u = (s << 3) | (l >> 2), w = l & 3, dt = a.dt;
    CF *P = (CF *)I0(r) + L(q) * h; DF *O = (DF *)O0(r) + L(q) * h;
    DC *K = S + a.kv_base_off + L(k) * a.kv_head_stride, *Y = K + a.kv_side_stride;
    if (dt == 8) {
        FR(i, t, h >> 5, p) {
            V m[32]; B o[36]; LP(j, 32) m[j] = P[i * 32 + j]; I c = q32(m, o, 0);
            if (c) { FL(c); AS(&er, 1u); }
            EL { Z[i] = f16(H(o[0]) | (H(o[1]) << 8)); LP(e, 8) { I z = 0; LP(j, 4) z |= I(o[4 + e * 4 + j]) << (j * 8); M[i * 8 + e] = z; } }
        }
        TB; I e = AL(&er); TB; if (e) R;
    } EL { FR(d, t, h, p) Z[d] = P[d]; TB; }
    FR(d, t, h, p) J[d] = 0;
    FR(o, 0, v, 64) {
        I c = v - o < 64 ? (v - o) : 64;
        FR(i, 0, c, n) {
            I j = i + u; K0 f = j < c; DC *z = K + L(o + (f ? j : 0)) * b; V x = 0;
            if (dt == 1) {
                if (f) {
                    /* requires h % 16 == 0 (enforced by ampk_metal_plan_eligible) */
                    V p0 = 0, p1 = 0;
                    FR(e, w * 2, h, 16) {
                        I w0 = W4(z + 2 * e), w1 = W4(z + 2 * e + 16);
                        H h0 = H(w0), h1 = H(w1), h2 = H(w0 >> 16), h3 = H(w1 >> 16);
                        if (fk(h0) && fk(h1) && fk(h2) && fk(h3)) A2(fn) EL A2(f16)
                    }
                    x = p0 + p1;
                }
                Z4(x);
            } EL {
                V a0 = 0, a1 = 0;
                LP(e, h >> 5) {
                    int d = 0; DC *y = z + e * 34;
                    if (f) { U2 kw = W8(y + 2 + w * 8); d = d4(kw.x, M[e * 8 + w * 2]) + d4(kw.y, M[e * 8 + w * 2 + 1]); }
                    Z4(d);
                    if (f && !w) { V m = V(d) * (L1(y) * Z[e]); if (e & 1) a1 = a1 + m; EL a0 = a0 + m; }
                }
                if (f && !w) x = a0 + a1;
            }
            if (f && !w) { V s = x * a.f0; if (!fin(s)) { FE; E[j] = 0; } EL E[j] = s; }
        }
        TB; if (AL(&er)) R;
        if (!s) {
            V m = l < c ? E[l] : E[0]; if (l + 32 < c) m = fmx(m, E[l + 32]);
            for (I e = 16; e; e >>= 1) m = fmx(m, SX(m, e));
            FR(j, l, c, 32) E[j] = exd(E[j], m);
            SB;
            V sm = 0; if (l < 8) FR(j, l, c, 8) sm = sm + E[j];
            Z4(sm); sm = sm + SX(sm, 4);
            if (!l) {
                if (!o) { G[3] = m; G[4] = sm; G[1] = 0; G[2] = 1.f; }
                EL { V x = fmx(G[3], m), e = exd(G[3], x), f = exd(m, x); G[1] = e; G[2] = f; G[3] = x; G[4] = G[4] * e + sm * f; }
            }
        }
        TB; V A0 = G[1], B0 = G[2];
        FR(d, t, h, p) {
            V u0 = 0; I j = 0, f = 2 + (d & 31); DC *y = Y + L(o) * b + (dt == 1 ? 2 * d : (d >> 5) * 34);
            if (dt == 1) {
                F6 { H z[16]; I ok = 1; LP(e, 16) { z[e] = W2(y + e * b); ok &= fk(z[e]); } if (ok) P1(fn) EL P1(f16) }
            } EL {
                F6 { H z[16]; B q0[16]; I ok = 1; LP(e, 16) { DC *g0 = y + e * b; z[e] = W2(g0); q0[e] = g0[f]; ok &= fk(z[e]); } if (ok) P2(fn) EL P2(f16) }
            }
            for (; j < c; j++, y += b) u0 = u0 + E[j] * (dt == 1 ? L1(y) : L1(y) * S8(y[f]));
            J[d] = o ? (J[d] * A0 + u0 * B0) : u0;
        }
        TB;
    }
    V z = G[4]; FR(d, t, h, p) O[d] = D(J[d], z);
}

KV ampk_k_argmax(KA, G1) {
    TG I sv[256], si[256]; AE; if (ab[0] || g) R;
    if (p > 256) { if (!t) FL(1); R; }
    CI *x = (CI *)(S + a.in0_off); I b = ~0u, v = 0u; int o = 0; K0 e = 0;
    FR(i, t, N0, p) {
        I u = x[i]; if ((u & E3) == E3) { e = 1; CN; }
        int c = od(u); if (gt(b, o, i, c)) { v = u; o = c; b = i; }
    }
    if (e) { FE; }
    sv[t] = v; si[t] = b;
    TB; if (AL(&er)) R;
    if (!t) {
        I f = ~0u, w = 0u; int c = 0;
        LP(k, p) { I i = si[k]; if (i == ~0u) CN; I u = sv[k]; int d = od(u); if (gt(f, c, i, d)) { w = u; c = d; f = i; } }
        DI *y = (DI *)(S + SO); y[1] = f; y[2] = w;
    }
}

KV ampk_k_probe_math(DU *S [[buffer(0)]], CI *iu [[buffer(1)]], DI *ou [[buffer(2)]],
                     constant ampk_mtl_probe_args &q [[buffer(3)]], G1) {
    TG I b[1]; TG V f[32]; I i = g * p + t, m = q.mode, c = q.count;
    if (m == 5) {
        if (!t) b[0] = AL((AU *)S); TB; if (b[0]) R;
        I e = q.fault_lane, ft = q.fault_tg, fc = q.fault_code;
        K0 x = ft == ~0u || g == ft, y = e == ~0u || (e == 0xFFFFFFFEu && ((t & 31) == 3 || (t & 31) == 19)) || t == e;
        K0 z = fc && x && y; if (z) fail(S, 0, fc);
        V v = simd_sum(z ? 0.f : 1.f); TB; if (!z && i < c) ou[i] = U(v); R;
    }
    if (m == 7) {
        CF *x = (CF *)iu; DF *y = (DF *)ou; I n = c < 32 ? c : 32;
        if (!g && t < 32) f[t] = t < n ? x[t] : 0.f;
        TB;
        if (!g && t < 32) { V v = SX(f[t ^ 1], 1); if (t < n) y[t] = v; }
        R;
    }
    if (!m && !i) ou[0] = U(((c >= 2 ? FI(0) : F(0x3F800400u)) * (c >= 2 ? FI(1) : F(0x3F7FF800u))) - (c >= 3 ? FI(2) : 1.f));
    EL if (m == 1 && i < c) ou[i] = U(D(FI(2 * i), FI(2 * i + 1)));
    EL if (m == 2 && i < c) ou[i] = U(Q(FI(i)));
    EL if (m == 3 && i < c) ou[i] = U(Q(F(q.base + i)));
    EL if (m == 4 && !i) {
        I d[8] = {1u << 29, 63u << 23, 1, 2, B2 + 1, B2, 1, 0x3F2AAAABu};
        if (c >= 8) LP(k, 8) d[k] = iu[k];
        ou[0] = U(F(d[0]) * F(d[1])); ou[1] = U(F(d[2]) + F(d[3])); ou[2] = U(F(d[4]) - F(d[5])); ou[3] = U(D(F(d[6]), F(d[7])));
    } EL if (m == 6 && !i && c >= 24) LP(k, 12) {
        V x = FI(2 * k), y = FI(2 * k + 1);
        ou[k] = k > 9 ? (x < y ? 1u : 0u) : U(((0x302u >> k) & 1) ? (x + y) : (((20u >> k) & 1) ? (x - y) : (x * y)));
    } EL if (m == 8 && !i) {
        DC *p0 = (DC *)iu; U2 z = W8(p0 + 34);
        ou[0] = I(W2(p0 + 34)) | (I(W2(p0 + 18)) << 16); ou[1] = W4(p0 + 34); ou[2] = z.x; ou[3] = z.y;
        I o0[2] = {34, 210}, o1[2] = {18, 214};
        LP(k, 2) { I x = W4(p0 + o0[k]), y = W4(p0 + o1[k]); ou[4 + k * 3] = I(d4(x, y)); ou[5 + k * 3] = I(u4(x, y)); ou[6 + k * 3] = I(s4(x)); }
    }
}
