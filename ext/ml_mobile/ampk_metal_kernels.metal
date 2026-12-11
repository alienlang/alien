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
#define H16(h) float(as_type<half>(h))
#else
#if defined(__clang__)
#pragma STDC FP_CONTRACT OFF
#pragma clang fp contract(off)
#endif
#define TG static
#define TGP
#define H16(h) f16(h)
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
typedef uint2 U2;
typedef simdgroup_float8x8 M8;
#define SI static inline
#define KV kernel void
#define R return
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
#define B2 (1u << 23)
#define MR memory_order_relaxed
#define AL(x) atomic_load_explicit((x), MR)
#define AS(x, v) atomic_store_explicit((x), (v), MR)
#define TB threadgroup_barrier(mem_flags::mem_threadgroup)
#define SB simdgroup_barrier(mem_flags::mem_threadgroup)
#define SX(x, k) simd_shuffle_xor(x, k)
#define Z4(x) (x) = (x) + SX(x, 1); (x) = (x) + SX(x, 2)
#define LP(i, n) for (I i = 0; i < I(n); i++)
#define L2 LP(i, 2) LP(j, 2)
#define FR(i, s, n, d) for (I i = (s); i < I(n); i += I(d))
#define I0(r) (S + a.in0_off + L(r) * a.in0_stride)
#define O0(r) (S + a.out_off + L(r) * a.out_stride)
#define WQ (W + a.wq_off)
#define AX (X + a.aux_off)
#define L1(p) f16(ld16(p))
#define H1(p) H16(ld16(p))
#define L3(p) F(ld32(p))
#define B8(w, j) B((w) >> ((j) * 8))
#define R8(p) (((p[0] + p[1]) + (p[2] + p[3])) + ((p[4] + p[5]) + (p[6] + p[7])))
#define FL(c) fail(S, a.status_off, c)
#define FE FL(5); AS(&er, 1u)
#define FI(k) F(iu[k])
#define NN(x) if ((U(x) & A3) > E3) R F(QN)
#define KA DU *S [[buffer(0)]], DC *W [[buffer(1)]], DC *X [[buffer(2)]], constant ampk_mtl_op_args &a [[buffer(3)]]
#define G1 I g [[threadgroup_position_in_grid]], I t [[thread_index_in_threadgroup]], I p [[threads_per_threadgroup]]
#define G2 U2 g [[threadgroup_position_in_grid]], I t [[thread_index_in_threadgroup]], I s [[simdgroup_index_in_threadgroup]], I l [[thread_index_in_simdgroup]]
#define AB TG I ab; if (!t) ab = AL((AU *)(S + a.status_off)); TB; if (ab) R
#define AR AB; if (g >= a.n_rows) R
#define AE TG I ab; TG atomic_uint er; if (!t) { ab = AL((AU *)(S + a.status_off)); AS(&er, 0u); } TB

/* ---- Low-level loads/stores, finiteness, and atomic status publication ---- */

SI int s8(B b) { R int(int8_t(b)); }
SI int s16(H v) { R int(int16_t(v)); }
#if defined(__METAL_VERSION__)
SI H ld16(DC *p) { R *(DV H *)p; }
SI I ld32(DC *p) { R as_type<I>(*(DV packed_ushort2 *)p); }
SI U2 ld64(DC *p) { R as_type<U2>(*(DV packed_ushort4 *)p); }
#define C4(x) int4(as_type<char4>(x))
SI int p4(int4 x, int4 y) { R x.x * y.x + x.y * y.y + x.z * y.z + x.w * y.w; }
SI int d4(I w, I a) { R p4(C4(w), C4(a)); }
SI int u4(I w, I a) { R p4(int4(as_type<uchar4>(w)), C4(a)); }
SI int s4(I a) { R p4(C4(a), 1); }
#else
SI H ld16(DC *p) { R H(p[0]) | (H(p[1]) << 8); }
SI I ld32(DC *p) { R I(ld16(p)) | (I(ld16(p + 2)) << 16); }
SI U2 ld64(DC *p) { R U2{ld32(p), ld32(p + 4)}; }
SI int p4(I w, I a, bool u) { int r = 0; LP(k, 4) r += (u ? int(B8(w, k)) : s8(B8(w, k))) * s8(B8(a, k)); R r; }
SI int d4(I w, I a) { R p4(w, a, false); }
SI int u4(I w, I a) { R p4(w, a, true); }
SI int s4(I a) { R p4(0x01010101u, a, true); }
#endif
SI int q4d(I z, I a, I b) { R u4(z & MF, a) + u4((z >> 4) & MF, b); }
SI I m6(I w, I h, I s) { R (w & MF) | (((h >> s) & 0x03030303u) << 4); }
SI void st16(DU *p, H v) { p[0] = B(v); p[1] = B(v >> 8); }
SI bool fin(V f) { R (U(f) & E3) != E3; }
SI int ord32(I u) { R !(u & A3) ? 0 : ((u & SN) ? -int(u & A3) : int(u)); }
SI bool gt(I bi, int bo, I i, int o) { R bi == ~0u || o > bo || (o == bo && i < bi); }
SI int cl8(int q) { R q > 127 ? 127 : (q < -127 ? -127 : q); }
SI I clm(I k) { R k < O3 ? O3 : (k > T3 ? T3 : k); }

SI void fail(DU *S, L o, I c) {
    AU *st = (AU *)(S + o); I e = 0;
    while (!atomic_compare_exchange_weak_explicit(st, &e, c, MR, MR) && !e) {}
}

SI V nrm(I a, TI *e) {
    int x = int(a >> 23) - 127; I s = a & M2;
    if (x == -127) { x = -126; while (!(s & B2)) { s <<= 1; x -= 1; } s &= M2; }
    *e = x; R F(O3 | s);
}

/* ---- Correctly rounded binary32 div and sqrt using ONLY +, -, *, fma (Section 8.4) ---- */

SI V ampk_f32_div(V a, V b) {
    I x = U(a), y = U(b), g = (x ^ y) & SN, u = x & A3, v = y & A3;
    if (u > E3 || v > E3 || (!u && !v) || (u == E3 && v == E3)) R F(QN);
    if (u == E3 || !v) R F(g | E3);
    if (!u || v == E3) R F(g);
    int c = 0, d = 0; V f = nrm(u, &c), h = nrm(v, &d); int e = c - d;
    if (f < h) { f = f * 2.f; e -= 1; }
    V z = F(0x7EF127EAu - U(h));
    LP(i, 3) z = fma(fma(-h, z, 1.f), z, z);
    V q = f * z; q = fma(fma(-q, h, f), z, q);
    I k = clm(U(q));
    q = F(k); V r = fma(-q, h, f);
    while (r < 0.f) { k -= 1; q = F(k); r = fma(-q, h, f); }
    while (k < T3) { V n = F(k + 1), w = fma(-n, h, f); if (w >= 0.f) { k += 1; q = n; r = w; } else break; }
    I m = B2 | (k & M2);
    if (e > 127) R F(g | E3);
    if (e >= -126) {
        V o = h * F(0x33800000u);
        if (r > o || (r == o && (m & 1))) { m += 1; if (m == (1u << 24)) { m = B2; e += 1; } }
        R e > 127 ? F(g | E3) : F(g | (I(e + 127) << 23) | (m & M2));
    }
    I j = I(-126 - e);
    if (j > 24) R F(g);
    if (j == 24) R F(g | (((m & M2) || r != 0.f) ? 1u : 0u));
    I t = m >> j, w = 1u << (j - 1);
    if ((m & w) && ((m & (w - 1)) || r != 0.f || (t & 1))) t += 1;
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
    while (k < T3 && fma(-s, F(k + 1), m) > 0.f) { k += 1; s = F(k); }
    while (k > O3 && fma(-s, F(k - 1), m) <= 0.f) { k -= 1; s = F(k); }
    R F((((b >> 1) + 52) << 23) | (k & M2));
}

/* ---- Exact CPU numerics & elementary polynomials (no fma, no MSL / or sqrt) ---- */

SI V f16(H h) {
#if defined(__METAL_VERSION__)
    R (h & 0x7FFFu) > H7 ? F((I(h & 0x8000u) << 16) | E3 | ((I(h) & 1023) << 13)) : H16(h);
#else
    I s = I(h & 0x8000u) << 16, e = I(h >> 10) & 31, m = I(h) & 1023;
    if (!e) { if (!m) R F(s); I k = 0; while (!(m & 1024)) { m <<= 1; k += 1; } R F(s | ((113 - k) << 23) | ((m & 1023) << 13)); }
    R F(s | (e == 31 ? E3 : ((e + 112) << 23)) | (m << 13));
#endif
}

SI H t16_u32(I x) {
    I a = x & A3; H s = H((x >> 16) & 0x8000u);
    if (a > E3) R 0x7E00u;
    if (a >= 0x477FF000u) R H(s | H7);
    if (a >= 0x38800000u) {
        I m = a & M2, h = (((a >> 23) - 112) << 10) | (m >> 13), r = m & 0x1FFFu;
        if (r > 0x1000u || (r == 0x1000u && (h & 1))) h += 1;
        R H(s | h);
    }
    if (a < 0x33000000u) R s;
    I m = (a & M2) | B2, c = 126 - (a >> 23), h = m >> c, r = m & ((1u << c) - 1), f = 1u << (c - 1);
    if (r > f || (r == f && (h & 1))) h += 1;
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

SI void q4ks(DC *s, I i, TI *o, TI *m) {
    if (i < 4) { *o = int(s[i] & 63); *m = int(s[i + 4] & 63); }
    else { *o = int((s[i + 4] & 15) | ((s[i - 4] >> 6) << 4)); *m = int((s[i + 4] >> 4) | ((s[i] >> 6) << 4)); }
}

SI I q32(TC V *x, TH B *o, bool v) {
    I u = 0; LP(j, 32) { I a = U(x[j]) & A3; if ((a & E3) == E3) R 5; if (a > u) u = a; }
    V m = F(u); H h = t16_u32(U(D(m, 127.f))); if (h == H7) R 6;
    I n = v ? 34 : 36; if (!h) { LP(j, n) o[j] = 0; R 0; }
    V d = D(127.f, m); int s = 0; I q = v ? 2 : 4;
    LP(j, 32) { int e = cl8(int(rne(x[j] * d))); o[q + j] = B(e); s += e; }
    o[0] = B(h); o[1] = B(h >> 8);
    if (!v) { H z = H(s); o[2] = B(z); o[3] = B(z >> 8); }
    R 0;
}

SI I q32d(TC V *m, DU *d, bool v) { B o[36]; I r = q32(m, o, v); if (!r) LP(j, v ? 34 : 36) d[j] = o[j]; R r; }

struct QC { CF *x, *w, *b; V m, d; I k, N; bool h; };

SI V evv(TC QC &c, I i, TH bool *o) {
    if (!c.k) { V v = c.x[i]; if (!fin(v)) *o = false; R v; }
    if (c.k == 1) { V v = D(c.x[i] - c.m, c.d) * c.w[i]; v = c.h ? (v + c.b[i]) : v; if (!fin(v)) *o = false; R v; }
    V g = c.x[i], u = c.x[c.N + i]; if (!fin(g) || !fin(u)) { *o = false; R 0.f; }
    V v = silf(g) * u; if (!fin(v)) *o = false; R v;
}

SI void qrow(DU *S, L o, I f, TC QC &c, DU *d, I t, I p) {
    if (f & 1) {
        FR(k, t, c.N >> 5, p) {
            V m[32]; bool z = true; LP(j, 32) { m[j] = evv(c, k * 32 + j, &z); if (!z) break; }
            I r = z ? q32d(m, d + L(k) * 36, false) : 5;
            if (r) fail(S, o, r);
        }
    } else if (f & 2) {
        FR(k, t, c.N >> 8, p) {
            DU *b = d + L(k) * 276; I u = 0; bool z = false;
            LP(j, 256) { bool e = true; V v = evv(c, k * 256 + j, &e); if (!e) { z = true; break; } I a = U(v) & A3; if (a > u) u = a; }
            if (z) { fail(S, o, 5); continue; }
            if (u > 0x5F800000u) { fail(S, o, 6); continue; }
            if (u < 0x17800000u) { LP(j, 276) b[j] = 0; continue; }
            V m = F(u), e = D(127.f, m); I w = U(D(m, 127.f)); st16(b, H(w)); st16(b + 2, H(w >> 16));
            LP(g, 8) {
                int s = 0;
                LP(j, 32) { bool r = true; int q = cl8(int(rne(evv(c, k * 256 + g * 32 + j, &r) * e))); b[20 + g * 32 + j] = B(q); s += q; }
                st16(b + 4 + g * 2, H(s));
            }
        }
    }
}

SI DC *blkq(DC *q, DC *s, I y, I c, I n, I r, I b, TH V *d, TH I *F0, TH I *L0, TH I *C0) {
    I h = y ? (y + 1u) : 0u, f = 1u << h, g = r >> h, l = r & (f - 1u);
    *F0 = f; *L0 = l; *C0 = y == 2 ? 8u : c;
    DC *u = y ? (q + (L(g) * n + b) * f * c) : (q + (L(r) * n + b) * (c + 2) + 2);
    *d = y ? L1(s + ((L(g) * n + b) * f + l) * 2) : L1(u - 2);
    R u;
}

SI void kptr(DC *q, DC *s, I d, I y, L o, DC *TH &h, DC *TH &b) {
    if (d == 12) { h = y == 3 ? (s + o * 16) : (q + o * 144); b = y == 3 ? (q + o * 128) : (h + 16); }
    else { b = y == 3 ? (q + o * 192) : (q + o * 210); h = y == 3 ? (s + o * 18) : (b + 192); }
}

SI void dw8(DC *q, DC *s, I d, I y, I K, I r, I k, TH V *o) {
    if (d == 8 || d == 2) {
        bool c = d == 2; I u = k & 31, h = u >> 4, a = c ? (u & 15) : u, f = 1, l = 0, w = 1; V v = 0;
        DC *b = blkq(q, s, y, c ? 16 : 32, K >> 5, r, k >> 5, &v, &f, &l, &w), *e = b + ((a / w) * f + l) * w + (a % w);
        I m = (c && y) ? 0x88888888u : 0u;
        LP(i, 2) { I z = ld32(e + i * 4) ^ m; LP(j, 4) { B g = B8(z, j); o[i * 4 + j] = v * V(c ? ((h ? int(g >> 4) : int(g & 15)) - 8) : s8(g)); } }
        R;
    }
    I e = k & 255; DC *h, *b; kptr(q, s, d, y, L(r) * (K >> 8) + (k >> 8), h, b);
    if (d == 12) {
        I p = e >> 6, f = (e >> 5) & 1; int c = 0, m = 0; q4ks(h + 4, 2 * p + f, &c, &m);
        V x = L1(h) * V(c), z = L1(h + 2) * V(m); DC *u = b + p * 32 + (e & 31);
        LP(i, 2) { I w = ld32(u + i * 4); LP(j, 4) { B g = B8(w, j); o[i * 4 + j] = x * V(f ? (g >> 4) : (g & 15)) - z; } }
        R;
    }
    I f = e >> 7, m = e & 127, c = m >> 5, g = m & 31;
    V x = L1(h + 16) * V(s8(h[f * 8 + (g >> 4) + c * 2]));
    DC *u = b + f * 64 + ((c & 1) ? 32 : 0) + g, *v = b + 128 + f * 32 + g;
    LP(i, 2) {
        I z = ld32(u + i * 4), w = ld32(v + i * 4);
        LP(j, 4) { B p = B8(z, j), a = B8(w, j); o[i * 4 + j] = x * V(int((c >= 2 ? (p >> 4) : (p & 15)) | (((a >> (c * 2)) & 3) << 4)) - 32); }
    }
}

SI V bd(DC *q, DC *s, TC I *v, V da, int sa, I d, I y, I nb, I r, I b) {
    bool c = d == 2; I k = c ? 16 : 32, f = 1, l = 0, w = 1; V dw = 0;
    DC *u = blkq(q, s, y, k, nb, r, b, &dw, &f, &l, &w) + l * w;
    I t = y == 2 ? 64u : 8u, m = (c && y) ? 0x88888888u : 0u; int n = 0;
    if (c) { LP(j, 2) { U2 z = ld64(u + j * t); n += q4d(z.x ^ m, v[2 * j], v[4 + 2 * j]) + q4d(z.y ^ m, v[2 * j + 1], v[5 + 2 * j]); } n -= sa; }
    else LP(j, 4) { U2 z = ld64(u + j * t); n += d4(z.x, v[2 * j]) + d4(z.y, v[2 * j + 1]); }
    R V(n) * (dw * da);
}

/* ---- 12 Compute Kernels ---- */

KV ampk_k_embed(KA, G1) {
    AR;
    int k = int(ld32(I0(g))); if (k < 0 || I(k) >= a.dim1) { if (!t) FL(1); R; }
    I r = I(k), K = a.dim0, dt = a.dt; DU *o = O0(g); DF *d = (DF *)o; DC *q = WQ, *s = W + a.ws_off;
    if (!dt) { DI *u = (DI *)o; CI *v = (CI *)q + L(r) * K; FR(j, t, K, p) u[j] = v[j]; }
    else if (dt == 1) { FR(j, t, K, p) d[j] = L1(q + (L(r) * K + j) * 2); }
    else { FR(j, t * 8, K, p * 8) { V v[8]; dw8(q, s, dt, a.layout, K, r, j, v); LP(i, 8) d[j + i] = v[i]; } }
}

KV ampk_k_norm(KA, G1) {
    TG V q[8], u[2]; AR;
    CF *x = (CF *)I0(g), *w = (CF *)WQ; bool e = a.op == 3, f = e && (a.flags & 4); CF *b = f ? (CF *)AX : w;
    I n = a.dim0; V z = D(1.f, V(n));
    if (e) { if (t < 8) { V s = 0; FR(j, t, n, 8) s = s + x[j]; q[t] = s; } TB; if (!t) u[0] = R8(q) * z; TB; }
    else if (!t) u[0] = 0;
    TB; V m = u[0];
    if (t < 8) { V s = 0; FR(j, t, n, 8) { V d = e ? (x[j] - m) : x[j]; s = s + d * d; } q[t] = s; }
    TB; if (!t) { V v = R8(q) * z + a.f0; if (!fin(v)) { FL(5); ab = 1; } else u[1] = Q(v); }
    TB; if (ab) R;
    V d = u[1]; DU *o = O0(g);
    if (a.flags & 3) { QC c = {x, w, b, m, d, 1, n, f}; qrow(S, a.status_off, a.flags, c, o, t, p); }
    else { DF *y = (DF *)o; FR(j, t, n, p) { V v = D(x[j] - m, d) * w[j]; y[j] = f ? (v + b[j]) : v; } }
}

KV ampk_k_head_rmsnorm(KA, G1) {
    TG V q[8], u; AB; I D0 = a.dim0; if (g >= a.n_rows * D0) R;
    I r = g / D0, h = g % D0, d = a.dim2, c = a.out_stride ? a.out_stride : a.in0_stride;
    L o = a.out_stride ? a.out_off : a.in0_off;
    CF *x = (CF *)I0(r) + L(h) * d, *w = (CF *)WQ; DF *y = (DF *)(S + o + L(r) * c) + L(h) * d;
    if (t < 8) { V s = 0; FR(j, t, d, 8) s = s + x[j] * x[j]; q[t] = s; }
    TB; if (!t) { V v = R8(q) * D(1.f, V(d)) + a.f0; if (!fin(v)) { FL(5); ab = 1; } else u = Q(v); }
    TB; if (ab) R;
    V m = u; FR(j, t, d, p) y[j] = D(x[j], m) * w[j];
}

KV ampk_k_quant_a8(KA, G1) {
    AR;
    CF *x = (CF *)I0(g); QC c = {x, x, x, 0, 1.f, 0, a.dim0, false};
    qrow(S, a.status_off, a.flags, c, O0(g), t, p);
}

SI void mst(DU *S, DC *X, constant ampk_mtl_op_args &a, I r, I c, V v) {
    if (a.flags & 4) v = v + L3(AX + L(c) * 4);
    if ((a.flags & 0x10000u) && !fin(v)) FL(5); else ((DF *)O0(r))[c] = v;
}

KV ampk_k_matmul_decode(KA, G2, U2 p [[threads_per_threadgroup]]) {
    AB;
    I K = (g.x * (p.x >> 5) + s) * 4, y = g.y, N = a.dim1, d = a.dt; bool T = y < a.n_rows;
    V c[4] = {0, 0, 0, 0}; DC *P = I0(T ? y : 0), *q = WQ, *Y = W + a.ws_off;
    if (T && K < N) {
        if (d == 8 || d == 2) {
            I n = a.dim0 >> 5;
            FR(b, l, n, 32) {
                DC *u = P + L(b) * 36; V A = L1(u); I v[8]; int z = 0;
                LP(k, 4) { U2 w = ld64(u + 4 + k * 8); v[2 * k] = w.x; v[2 * k + 1] = w.y; if (d == 2) z += s4(w.x) + s4(w.y); }
                LP(i, 4) if (K + i < N) c[i] = c[i] + bd(q, Y, v, A, z * 8, d, a.layout, n, K + i, b);
            }
        } else {
            I n = a.dim0 >> 8, r = l & 3, f = r >> 1, e = r & 1; bool C = d == 12;
            FR(o, 0, n, 8) {
                I b = o + (l >> 2); bool Z = b < n; DC *u = P + L(Z ? b : 0) * 276; V A = Z ? L3(u) : 0.f;
                I v[16]; int z[4] = {0, 0, 0, 0};
                if (Z) {
                    if (C) {
                        z[0] = s16(ld16(u + 4 + r * 4)); z[1] = s16(ld16(u + 6 + r * 4));
                        LP(k, 16) v[k] = ld32(u + 20 + r * 64 + k * 4);
                    } else {
                        DC *h = u + 20 + f * 128 + e * 16;
                        LP(j, 4) { LP(k, 4) { I w = ld32(h + j * 32 + k * 4); v[j * 4 + k] = w; z[j] += s4(w); } z[j] *= 32; }
                    }
                }
                LP(i, 4) {
                    int x = 0, m = 0; I w = K + i; DC *h = q, *J = q;
                    if (Z && w < N) {
                        kptr(q, Y, d, a.layout, L(w) * n + b, h, J);
                        if (C) {
                            int s0 = 0, m0 = 0, s1 = 0, m1 = 0, i0 = 0, i1 = 0;
                            q4ks(h + 4, r * 2, &s0, &m0); q4ks(h + 4, r * 2 + 1, &s1, &m1);
                            DC *j = J + r * 32;
                            LP(k, 8) { I t0 = ld32(j + k * 4); i0 += u4(t0 & MF, v[k]); i1 += u4((t0 >> 4) & MF, v[8 + k]); }
                            x = s0 * i0 + s1 * i1; m = m0 * z[0] + m1 * z[1];
                        } else {
                            DC *a0 = J + f * 64 + e * 16, *a1 = a0 + 32, *ah = J + 128 + f * 32 + e * 16, *sc = h + f * 8 + e;
                            int g1[4]; LP(k, 4) g1[k] = -z[k];
                            LP(k, 4) {
                                I w0 = ld32(a0 + k * 4), w1 = ld32(a1 + k * 4), wh = ld32(ah + k * 4);
                                g1[0] += u4(m6(w0, wh, 0), v[k]); g1[1] += u4(m6(w1, wh, 2), v[4 + k]);
                                g1[2] += u4(m6(w0 >> 4, wh, 4), v[8 + k]); g1[3] += u4(m6(w1 >> 4, wh, 6), v[12 + k]);
                            }
                            LP(k, 4) x += s8(sc[k * 2]) * g1[k];
                        }
                    }
                    Z4(x); if (C) { Z4(m); }
                    if (Z && !r && w < N) c[i] = c[i] + (C ? (V(x) * (L1(h) * A) - V(m) * (L1(h + 2) * A)) : (V(x) * (L1(h + 16) * A)));
                }
            }
        }
    }
    LP(i, 4) { V m = simd_sum(c[i]); I w = K + i; if (!l && T && w < N) mst(S, X, a, y, w, m); }
}

KV ampk_k_matmul_prefill(KA, G2) {
    TG V A[1152], T[1152], C[256]; AB;
    I m = g.y * 32, n = g.x * 32, M = a.n_rows, N = a.dim1, K = a.dim0, u = (s >> 1) * 16, v = (s & 1) * 16, r = t >> 2, c = (t & 3) << 3, rc = r * 36 + c;
    bool ik = a.dt == 12 || a.dt == 14; DC *wq = WQ, *ws = W + a.ws_off;
    M8 z[2][2]; L2 z[i][j] = make_filled_simdgroup_matrix<V, 8, 8>(0);
    FR(o, 0, K, 32) {
        if (m + r < M && o + c < K) {
            I e = o + c; DC *q = I0(m + r) + L(e >> (ik ? 8 : 5)) * (ik ? 276 : 36);
            V d = ik ? L3(q) : L1(q); I f = (ik ? 20 : 4) + (e & (ik ? 255 : 31));
            LP(k, 2) { I w = ld32(q + f + k * 4); LP(j, 4) A[rc + k * 4 + j] = d * V(s8(B8(w, j))); }
        } else LP(j, 8) A[rc + j] = 0;
        if (n + r < N && o + c < K) { V q[8]; dw8(wq, ws, a.dt, a.layout, K, n + r, o + c, q); LP(j, 8) T[(c + j) * 36 + r] = q[j]; }
        else LP(j, 8) T[(c + j) * 36 + r] = 0;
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
    CF *x = (CF *)I0(g); DU *o = O0(g); DF *y = (DF *)o; I N = a.dim0, k = a.op;
    if (k == 7 || k == 8) { CF *b = (CF *)(S + a.in1_off + L(g) * a.in1_stride); FR(j, t, N, p) y[j] = k == 7 ? (x[j] + b[j]) : (x[j] * b[j]); }
    else if (k == 17) { CF *e = (CF *)(WQ + L(a.pos + g) * L(N) * 4); FR(j, t, N, p) y[j] = x[j] + e[j]; }
    else if (k == 9 || k == 11) {
        FR(j, t, N, p) {
            V v = x[j]; if (!fin(v)) { FL(5); continue; }
            if (k == 9) { y[j] = silf(v); continue; }
            I d = a.dim1;
            V u = d == 1 ? (0.7978845608f * (v + 0.044715f * ((v * v) * v))) : (d == 2 ? (1.702f * v) : (v * F(0x3F3504F3u)));
            if (!fin(u)) FL(5);
            else y[j] = d == 2 ? (v * sigf(u)) : (0.5f * v * (1.f + (d == 1 ? tnf(u) : erff(u))));
        }
    } else if (k == 10) {
        if (a.flags & 3) { QC c = {x, x, x, 0, 1.f, 2, N, false}; qrow(S, a.status_off, a.flags, c, o, t, p); }
        else { FR(j, t, N, p) { if (!fin(x[j]) || !fin(x[N + j])) FL(5); else y[j] = silf(x[j]) * x[N + j]; } }
    }
}

KV ampk_k_rope(KA, G1) {
    AR;
    I n = a.dim0, h = a.dim2, f = h >> 1, c = a.out_stride ? a.out_stride : a.in0_stride; bool y1 = a.layout == 1;
    L o = a.out_stride ? a.out_off : a.in0_off, z = L(a.pos + g) * L(f) * 4;
    CF *q = (CF *)I0(g), *C = (CF *)(WQ + z), *N = (CF *)(AX + z); DF *d = (DF *)(S + o + L(g) * c);
    FR(i, t, n * f, p) {
        I u = i / f, j = i % f, x = y1 ? (u * h + 2 * j) : (u * h + j), y = y1 ? (x + 1) : (x + f);
        V u0 = q[x], u1 = q[y], w = C[j], s = N[j]; d[x] = u0 * w - u1 * s; d[y] = u0 * s + u1 * w;
    }
}

KV ampk_k_kv_write(KA, G1) {
    TG I K[256]; AB; I m = a.dim1; if (g >= a.n_rows * m) R;
    I r = g / m, h = g % m, d = a.dim2, f = d >> 1, w = a.pos + r; L o = L(h) * L(d) * 4;
    DC *k0 = I0(r) + o, *v0 = S + a.in1_off + L(r) * a.in1_stride + o;
    CI *ki = (CI *)k0, *vi = (CI *)v0;
    if (a.flags & 8) {
        CF *q = (CF *)k0; L z = L(w) * L(f) * 4; CF *C = (CF *)(WQ + z), *N = (CF *)(AX + z); bool n = a.layout == 1;
        FR(j, t, f, p) {
            I x = n ? (2 * j) : j, y = n ? (x + 1) : (x + f);
            V a0 = q[x], a1 = q[y], c = C[j], s = N[j]; K[x] = U(a0 * c - a1 * s); K[y] = U(a0 * s + a1 * c);
        }
    } else FR(j, t, d, p) K[j] = ki[j];
    TB;
    DU *kd = S + a.kv_base_off + L(h) * a.kv_head_stride + L(w) * a.kv_row_bytes, *vd = kd + a.kv_side_stride;
    if (a.dt == 1) {
        FR(j, t, d, p) {
            I u = K[j], v = vi[j]; if ((u & E3) == E3 || (v & E3) == E3) { FL(5); continue; }
            H k = t16_u32(u), e = t16_u32(v);
            if ((k & H7) == H7 || (e & H7) == H7) FL(5); else { st16(kd + 2 * j, k); st16(vd + 2 * j, e); }
        }
    } else {
        FR(b, t, d >> 5, p) {
            V k[32], v[32]; LP(j, 32) { k[j] = F(K[b * 32 + j]); v[j] = F(vi[b * 32 + j]); }
            I x = q32d(k, kd + L(b) * 34, true), y = q32d(v, vd + L(b) * 34, true);
            if (x) FL(x); if (y) FL(y);
        }
    }
}

KV ampk_k_attn(KA, G1) {
    TG V E[64], G[5], J[256], Z[256]; TG I M[64]; AE; I D0 = a.dim0; if (ab || g >= a.n_rows * D0) R;
    I r = g / D0, q = g % D0, h = a.dim2, k = q / (D0 / a.dim1), v = a.pos + r + 1, b = a.kv_row_bytes, n = p >> 2, u = t >> 2, w = t & 3, dt = a.dt;
    CF *P = (CF *)I0(r) + L(q) * h; DF *O = (DF *)O0(r) + L(q) * h;
    DC *K = S + a.kv_base_off + L(k) * a.kv_head_stride, *Y = K + a.kv_side_stride;
    if (dt == 8) {
        FR(i, t, h >> 5, p) {
            V m[32]; B o[36]; LP(j, 32) m[j] = P[i * 32 + j]; I c = q32(m, o, false);
            if (c) { FL(c); AS(&er, 1u); }
            else { Z[i] = f16(H(o[0]) | (H(o[1]) << 8)); LP(e, 8) { I z = 0; LP(j, 4) z |= I(o[4 + e * 4 + j]) << (j * 8); M[i * 8 + e] = z; } }
        }
        TB; I e = AL(&er); TB; if (e) R;
    } else { FR(d, t, h, p) Z[d] = P[d]; TB; }
    FR(d, t, h, p) J[d] = 0;
    FR(o, 0, v, 64) {
        I c = v - o < 64 ? (v - o) : 64;
        FR(i, 0, c, n) {
            I j = i + u; bool f = j < c; DC *z = K + L(o + (f ? j : 0)) * b; V x = 0;
            if (dt == 1) {
                if (f) {
                    V p0 = 0, p1 = 0;
                    FR(e, w * 2, h, 16) {
                        I w0 = ld32(z + 2 * e), w1 = ld32(z + 2 * e + 16);
                        p0 = (p0 + H16(H(w0)) * Z[e]) + H16(H(w1)) * Z[e + 8];
                        p1 = (p1 + H16(H(w0 >> 16)) * Z[e + 1]) + H16(H(w1 >> 16)) * Z[e + 9];
                    }
                    x = p0 + p1;
                }
                Z4(x);
            } else {
                V a0 = 0, a1 = 0;
                LP(e, h >> 5) {
                    int d = 0; DC *y = z + e * 34;
                    if (f) { U2 kw = ld64(y + 2 + w * 8); d = d4(kw.x, M[e * 8 + w * 2]) + d4(kw.y, M[e * 8 + w * 2 + 1]); }
                    Z4(d);
                    if (f && !w) { V m = V(d) * (H1(y) * Z[e]); if (e & 1) a1 = a1 + m; else a0 = a0 + m; }
                }
                if (f && !w) x = a0 + a1;
            }
            if (f && !w) { V s = x * a.f0; if (!fin(s)) { FE; E[j] = 0; } else E[j] = s; }
        }
        TB; if (AL(&er)) R;
        if (t < 32) {
            V m = t < c ? E[t] : E[0]; if (t + 32 < c) m = fmx(m, E[t + 32]);
            for (I e = 16; e; e >>= 1) m = fmx(m, SX(m, e));
            FR(j, t, c, 32) E[j] = exd(E[j], m);
            SB;
            V s = 0; if (t < 8) FR(j, t, c, 8) s = s + E[j];
            Z4(s); s = s + SX(s, 4);
            if (!t) {
                if (!o) { G[3] = m; G[4] = s; G[1] = 0; G[2] = 1.f; }
                else { V x = fmx(G[3], m), e = exd(G[3], x), f = exd(m, x); G[1] = e; G[2] = f; G[3] = x; G[4] = G[4] * e + s * f; }
            }
        }
        TB; V A0 = G[1], B0 = G[2];
        FR(d, t, h, p) {
            V u = 0; I j = 0, f = 2 + (d & 31); DC *y = Y + L(o) * b + (dt == 1 ? 2 * d : (d >> 5) * 34);
            if (dt == 1) { for (; j + 31 < c; j += 32, y += 32 * b) { H z[32]; LP(e, 32) z[e] = ld16(y + e * b); LP(e, 32) u = u + E[j + e] * H16(z[e]); } }
            else { for (; j + 31 < c; j += 32, y += 32 * b) { H z[32]; B q[32]; LP(e, 32) { DC *g0 = y + e * b; z[e] = ld16(g0); q[e] = g0[f]; } LP(e, 32) u = u + E[j + e] * (H16(z[e]) * V(s8(q[e]))); } }
            for (; j < c; j++, y += b) u = u + E[j] * (dt == 1 ? H1(y) : H1(y) * V(s8(y[f])));
            J[d] = o ? (J[d] * A0 + u * B0) : u;
        }
        TB;
    }
    V z = G[4]; FR(d, t, h, p) O[d] = D(J[d], z);
}

KV ampk_k_argmax(KA, G1) {
    TG I sv[256], si[256]; AE; if (ab || g) R;
    if (p > 256) { if (!t) FL(1); R; }
    CI *x = (CI *)(S + a.in0_off); I b = ~0u, v = 0u; int o = 0; bool e = false;
    FR(i, t, a.dim0, p) {
        I u = x[i]; if ((u & E3) == E3) { e = true; continue; }
        int c = ord32(u); if (gt(b, o, i, c)) { v = u; o = c; b = i; }
    }
    if (e) { FE; }
    sv[t] = v; si[t] = b;
    TB; if (AL(&er)) R;
    if (!t) {
        I f = ~0u, w = 0u; int c = 0;
        LP(k, p) { I i = si[k]; if (i == ~0u) continue; I u = sv[k]; int d = ord32(u); if (gt(f, c, i, d)) { w = u; c = d; f = i; } }
        DI *y = (DI *)(S + a.status_off); y[1] = f; y[2] = w;
    }
}

KV ampk_k_probe_math(DU *S [[buffer(0)]], CI *iu [[buffer(1)]], DI *ou [[buffer(2)]],
                     constant ampk_mtl_probe_args &q [[buffer(3)]], G1) {
    TG I b; TG V f[32]; I i = g * p + t, m = q.mode, c = q.count;
    if (m == 5) {
        if (!t) b = AL((AU *)S); TB; if (b) R;
        I e = q.fault_lane, ft = q.fault_tg, fc = q.fault_code;
        bool x = ft == ~0u || g == ft, y = e == ~0u || (e == 0xFFFFFFFEu && ((t & 31) == 3 || (t & 31) == 19)) || t == e;
        bool z = fc && x && y; if (z) fail(S, 0, fc);
        V v = simd_sum(z ? 0.f : 1.f); TB; if (!z && i < c) ou[i] = U(v); R;
    }
    if (m == 7) {
        CF *x = (CF *)iu; DF *y = (DF *)ou; I n = c < 32 ? c : 32;
        if (!g && t < n) f[t] = x[t];
        TB;
        if (!g && t < n) { I r = t + 1 < n ? t + 1 : 0; y[r] = f[r]; }
        R;
    }
    if (!m && !i) ou[0] = U((F(c >= 2 ? iu[0] : 0x3F800400u) * F(c >= 2 ? iu[1] : 0x3F7FF800u)) - (c >= 3 ? FI(2) : 1.f));
    else if (m == 1 && i < c) ou[i] = U(D(FI(2 * i), FI(2 * i + 1)));
    else if (m == 2 && i < c) ou[i] = U(Q(FI(i)));
    else if (m == 3 && i < c) ou[i] = U(Q(F(q.base + i)));
    else if (m == 4 && !i) {
        I d[8] = {1u << 29, 63u << 23, 1, 2, B2 + 1, B2, 1, 0x3F2AAAABu};
        if (c >= 8) LP(k, 8) d[k] = iu[k];
        ou[0] = U(F(d[0]) * F(d[1])); ou[1] = U(F(d[2]) + F(d[3])); ou[2] = U(F(d[4]) - F(d[5])); ou[3] = U(D(F(d[6]), F(d[7])));
    } else if (m == 6 && !i && c >= 24) LP(k, 12) {
        V x = FI(2 * k), y = FI(2 * k + 1);
        ou[k] = k > 9 ? (x < y ? 1u : 0u) : U(((0x302u >> k) & 1) ? (x + y) : (((20u >> k) & 1) ? (x - y) : (x * y)));
    }
}
