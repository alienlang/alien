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
typedef simdgroup_float8x8 M8;
#define SI static inline
#define KV kernel void
#define R return
#define DU device B
#define DC device const B
#define DF device V
#define CF device const V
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
#define MR memory_order_relaxed
#define AL(x) atomic_load_explicit((x), MR)
#define AS(x, v) atomic_store_explicit((x), (v), MR)
#define TB threadgroup_barrier(mem_flags::mem_threadgroup)
#define SB simdgroup_barrier(mem_flags::mem_threadgroup)
#define LP(i, n) for (I i = 0; i < I(n); i++)
#define FR(i, s, n, d) for (I i = (s); i < I(n); i += I(d))
#define I0(r) (S + a.in0_off + L(r) * a.in0_stride)
#define O0(r) (S + a.out_off + L(r) * a.out_stride)
#define L1(p) f16(ld16(p))
#define L3(p) F(ld32(p))
#define R8(p) (((p[0] + p[1]) + (p[2] + p[3])) + ((p[4] + p[5]) + (p[6] + p[7])))
#define FL(c) fail(S, a.status_off, c)
#define KA DU *S [[buffer(0)]], DC *W [[buffer(1)]], DC *X [[buffer(2)]], constant ampk_mtl_op_args &a [[buffer(3)]]
#define G1 I g [[threadgroup_position_in_grid]], I t [[thread_index_in_threadgroup]], I p [[threads_per_threadgroup]]
#define G2 uint2 g [[threadgroup_position_in_grid]], I t [[thread_index_in_threadgroup]], I s [[simdgroup_index_in_threadgroup]], I l [[thread_index_in_simdgroup]]
#define AB TG I ab; if (!t) ab = AL((device atomic_uint *)(S + a.status_off)); TB; if (ab) R
#define AE TG I ab; TG atomic_uint er; if (!t) { ab = AL((device atomic_uint *)(S + a.status_off)); AS(&er, 0u); } TB

/* ---- Low-level loads/stores, finiteness, and atomic status publication ---- */

SI int s8(B b) { R int(int8_t(b)); }
SI int s16(H v) { R int(int16_t(v)); }
SI H ld16(DC *p) { R H(p[0]) | (H(p[1]) << 8); }
SI I ld32(DC *p) { R I(ld16(p)) | (I(ld16(p + 2)) << 16); }
SI void st16(DU *p, H v) { p[0] = B(v); p[1] = B(v >> 8); }
SI void st32(DU *p, I v) { st16(p, H(v)); st16(p + 2, H(v >> 16)); }
SI bool fin(V f) { R (U(f) & E3) != E3; }
SI int ord32(I u) { R !(u & A3) ? 0 : ((u & SN) ? -int(u & A3) : int(u)); }
SI int cl8(int q) { R q > 127 ? 127 : (q < -127 ? -127 : q); }

SI void fail(DU *S, L o, I c) {
    device atomic_uint *st = (device atomic_uint *)(S + o);
    I e = 0;
    while (!atomic_compare_exchange_weak_explicit(st, &e, c, MR, MR) && !e) {}
}

SI V nrm(I a, thread int *e) {
    int x = int(a >> 23) - 127; I s = a & M2;
    if (x == -127) { x = -126; while (!(s & (1u << 23))) { s <<= 1; x -= 1; } s &= M2; }
    *e = x; R F(O3 | s);
}

/* ---- Correctly rounded binary32 div and sqrt using ONLY +, -, *, fma (Section 8.4) ---- */

SI V ampk_f32_div(V a, V b) {
    I ua = U(a), ub = U(b), sg = (ua ^ ub) & SN, aa = ua & A3, ab = ub & A3;
    if (aa > E3 || ab > E3 || (!aa && !ab) || (aa == E3 && ab == E3)) R F(QN);
    if (aa == E3 || !ab) R F(sg | E3);
    if (!aa || ab == E3) R F(sg);
    int ea = 0, eb = 0; V ma = nrm(aa, &ea), mb = nrm(ab, &eb); int eq = ea - eb;
    if (ma < mb) { ma = ma * 2.f; eq -= 1; }
    V y = F(0x7EF127EAu - U(mb));
    LP(i, 3) y = fma(fma(-mb, y, 1.f), y, y);
    V q = ma * y; q = fma(fma(-q, mb, ma), y, q);
    I uq = U(q); uq = uq < O3 ? O3 : (uq > T3 ? T3 : uq);
    q = F(uq); V r = fma(-q, mb, ma);
    while (r < 0.f) { uq -= 1; q = F(uq); r = fma(-q, mb, ma); }
    while (uq < T3) { V qn = F(uq + 1), rn = fma(-qn, mb, ma); if (rn >= 0.f) { uq += 1; q = qn; r = rn; } else break; }
    I m = (1u << 23) | (uq & M2);
    if (eq > 127) R F(sg | E3);
    if (eq >= -126) {
        V hr = mb * F(0x33800000u);
        if (r > hr || (r == hr && (m & 1))) { m += 1; if (m == (1u << 24)) { m = 1u << 23; eq += 1; } }
        R eq > 127 ? F(sg | E3) : F(sg | (I(eq + 127) << 23) | (m & M2));
    }
    I sh = I(-126 - eq);
    if (sh > 24) R F(sg);
    if (sh == 24) R F(sg | (((m & M2) || r != 0.f) ? 1u : 0u));
    I sq = m >> sh, hm = 1u << (sh - 1);
    if ((m & hm) && ((m & (hm - 1)) || r != 0.f || (sq & 1))) sq += 1;
    R F(sg | sq);
}

SI V ampk_f32_sqrt(V x) {
    I ux = U(x);
    if (!(ux & A3)) R x;
    if ((ux & A3) > E3 || (ux & SN)) R F(QN);
    if (ux == E3) R x;
    int e = 0; I sm = U(nrm(ux, &e)) & M2, eb = I(e + 150), um = ((127 + (eb & 1)) << 23) | sm;
    V m = F(um), y = F(0x5F375A86u - (um >> 1)), mh = 0.5f * m;
    LP(i, 2) y = y * fma(-mh, y * y, 1.5f);
    V s = m * y; s = fma(fma(-s, s, m), 0.5f * y, s);
    I us = U(s); us = us < O3 ? O3 : (us > T3 ? T3 : us);
    s = F(us);
    while (us < T3 && fma(-s, F(us + 1), m) > 0.f) { us += 1; s = F(us); }
    while (us > O3 && fma(-s, F(us - 1), m) <= 0.f) { us -= 1; s = F(us); }
    R F((((eb >> 1) + 52) << 23) | (us & M2));
}

/* ---- Exact CPU numerics & elementary polynomials (no fma, no MSL / or sqrt) ---- */

SI V f16(H h) {
    I sg = I(h & 0x8000u) << 16, e = I(h >> 10) & 31, m = I(h) & 1023;
    if (!e) { if (!m) R F(sg); I s = 0; while (!(m & 1024)) { m <<= 1; s += 1; } R F(sg | ((113 - s) << 23) | ((m & 1023) << 13)); }
    R F(sg | (e == 31 ? E3 : ((e + 112) << 23)) | (m << 13));
}

SI H t16_u32(I x) {
    I ax = x & A3; H sg = H((x >> 16) & 0x8000u);
    if (ax > E3) R 0x7E00u;
    if (ax >= 0x477FF000u) R H(sg | 0x7C00u);
    if (ax >= 0x38800000u) {
        I m = ax & M2, h = (((ax >> 23) - 112) << 10) | (m >> 13), r = m & 0x1FFFu;
        if (r > 0x1000u || (r == 0x1000u && (h & 1))) h += 1;
        R H(sg | h);
    }
    if (ax < 0x33000000u) R sg;
    I m = (ax & M2) | (1u << 23), sh = 126 - (ax >> 23), h = m >> sh, r = m & ((1u << sh) - 1), hf = 1u << (sh - 1);
    if (r > hf || (r == hf && (h & 1))) h += 1;
    R H(sg | h);
}

SI H t16(V f) { R t16_u32(U(f)); }

SI V rne(V v) { V t = v + 12582912.f; R t - 12582912.f; }
SI V fmx(V a, V b) { R a > b ? a : (b > a ? b : (a == 0.f ? 0.f : a)); }

SI V sp2(V p, int k) {
    if (k > 127) R (p * F(191u << 23)) * F(I(63 + k) << 23);
    if (k < -126) { V s = F(63u << 23); int r = k + 64; R r < -126 ? ((p * s) * s) * F(I(191 + r) << 23) : (p * s) * F(I(127 + r) << 23); }
    R p * F(I(127 + k) << 23);
}

SI V exf(V x) {
    if ((U(x) & A3) > E3) R F(QN);
    if (x == 0.f) R 1.f;
    if (x <= -103.972076f) R 0.f;
    if (x >= 88.722839f) R F(E3);
    V kf = rne(x * F(0x3FB8AA3Bu)), r = (x - kf * F(0x3F317200u)) - kf * F(0x35BFBE8Eu), p = F(0x3AB60B61u);
    p = p * r + F(0x3C088889u); p = p * r + F(0x3D2AAAABu); p = p * r + F(0x3E2AAAABu);
    p = p * r + 0.5f; p = p * r + 1.f; p = p * r + 1.f;
    R sp2(p, int(kf));
}

SI V exd(V a, V b) { if (a == b) R 1.f; V d = a - b; R (!fin(d) || d <= -103.972076f) ? 0.f : exf(d); }
SI V sigf(V x) { if ((U(x) & A3) > E3) R F(QN); if (x >= 0.f) { V e = exf(-x); R D(1.f, 1.f + e); } V e = exf(x); R D(e, 1.f + e); }
SI V silf(V x) { R x * sigf(x); }

SI V tnf(V x) {
    I u = U(x); if ((u & A3) > E3) R F(QN);
    V a = F(u & A3); if (a >= 9.0109138f) R (u & SN) ? -1.f : 1.f;
    if (a == 0.f) R x;
    V e = exf(-2.f * a), r = D(1.f - e, 1.f + e); R (u & SN) ? -r : r;
}

SI V erff(V x) {
    I u = U(x); if ((u & A3) > E3) R F(QN);
    V a = F(u & A3); if (a >= 4.f) R (u & SN) ? -1.f : 1.f;
    V t = D(1.f, 1.f + 0.3275911f * a), p = 1.061405429f;
    p = p * t - 1.453152027f; p = p * t + 1.421413741f; p = p * t - 0.284496736f; p = p * t + 0.254829592f;
    V y = 1.f - (p * t) * exf(-(a * a)); R (u & SN) ? -y : y;
}

/* ---- Shared quantizers, Q4_K header decode, and unified weight decoders ---- */

SI void q4ks(DC *s, I i, thread int *o, thread int *m) {
    if (i < 4) { *o = int(s[i] & 63); *m = int(s[i + 4] & 63); }
    else { *o = int((s[i + 4] & 15) | ((s[i - 4] >> 6) << 4)); *m = int((s[i + 4] >> 4) | ((s[i] >> 6) << 4)); }
}

SI I q32(thread const V *x, thread B *o, bool kv) {
    I um = 0; LP(j, 32) { I au = U(x[j]) & A3; if ((au & E3) == E3) R 5; if (au > um) um = au; }
    V am = F(um); H h = t16(D(am, 127.f)); if (h == 0x7C00u) R 6;
    I nb = kv ? 34 : 36; if (!h) { LP(j, nb) o[j] = 0; R 0; }
    V id = D(127.f, am); int s = 0; I qo = kv ? 2 : 4;
    LP(j, 32) { int q = cl8(int(rne(x[j] * id))); o[qo + j] = B(q); s += q; }
    o[0] = B(h); o[1] = B(h >> 8);
    if (!kv) { H us = H(s); o[2] = B(us); o[3] = B(us >> 8); }
    R 0;
}

SI I q32d(thread const V *tm, DU *dst, bool kv) { B bo[36]; I rc = q32(tm, bo, kv); if (!rc) LP(j, kv ? 34 : 36) dst[j] = bo[j]; R rc; }

struct QC { CF *x, *w, *b; V mn, dn; I m, N; bool hb; };

SI V evv(thread const QC &c, I i, thread bool *ok) {
    if (!c.m) { V v = c.x[i]; if (!fin(v)) *ok = false; R v; }
    if (c.m == 1) { V v = D(c.x[i] - c.mn, c.dn) * c.w[i]; v = c.hb ? (v + c.b[i]) : v; if (!fin(v)) *ok = false; R v; }
    V gv = c.x[i], uv = c.x[c.N + i]; if (!fin(gv) || !fin(uv)) { *ok = false; R 0.f; }
    V v = silf(gv) * uv; if (!fin(v)) *ok = false; R v;
}

SI void qrow(DU *S, L so, I fl, thread const QC &c, DU *dst, I t, I p) {
    if (fl & 1) {
        FR(k, t, c.N >> 5, p) {
            V tm[32]; bool ok = true; LP(j, 32) { tm[j] = evv(c, k * 32 + j, &ok); if (!ok) break; }
            I rc = ok ? q32d(tm, dst + L(k) * 36, false) : 5;
            if (rc) fail(S, so, rc);
        }
    } else if (fl & 2) {
        FR(k, t, c.N >> 8, p) {
            DU *bk = dst + L(k) * 276; I ab = 0; bool bad = false;
            LP(j, 256) { bool ok = true; V v = evv(c, k * 256 + j, &ok); if (!ok) { bad = true; break; } I au = U(v) & A3; if (au > ab) ab = au; }
            if (bad) { fail(S, so, 5); continue; }
            if (ab > 0x5F800000u) { fail(S, so, 6); continue; }
            if (ab < 0x17800000u) { LP(j, 276) bk[j] = 0; continue; }
            V am = F(ab), id = D(127.f, am); st32(bk, U(D(am, 127.f)));
            LP(gr, 8) {
                int s = 0;
                LP(j, 32) { bool ok = true; int q = cl8(int(rne(evv(c, k * 256 + gr * 32 + j, &ok) * id))); bk[20 + gr * 32 + j] = B(q); s += q; }
                st16(bk + 4 + gr * 2, H(s));
            }
        }
    }
}

SI DC *blkq(DC *wq, DC *ws, I ly, I bq, I nb, I r, I b, thread V *d, thread I *rf, thread I *rl, thread I *cw) {
    I f = ly ? (ly == 1 ? 4u : 8u) : 1u, rg = r / f, l = r % f;
    *rf = f; *rl = l; *cw = ly == 2 ? 8u : bq;
    DC *qb = ly ? (wq + (L(rg) * nb + b) * f * bq) : (wq + (L(r) * nb + b) * (bq + 2) + 2);
    *d = ly ? L1(ws + ((L(rg) * nb + b) * f + l) * 2) : L1(qb - 2);
    R qb;
}

SI void kptr(DC *wq, DC *ws, I dt, I ly, L sb, DC *thread &hb, DC *thread &qb) {
    if (dt == 12) { hb = ly == 3 ? (ws + sb * 16) : (wq + sb * 144); qb = ly == 3 ? (wq + sb * 128) : (hb + 16); }
    else { qb = ly == 3 ? (wq + sb * 192) : (wq + sb * 210); hb = ly == 3 ? (ws + sb * 18) : (qb + 192); }
}

SI void dw8(DC *wq, DC *ws, I dt, I ly, I K, I r, I k0, thread V *o) {
    if (dt == 8 || dt == 2) {
        bool q4 = dt == 2; I j0 = k0 & 31, hi = j0 >> 4, lo = q4 ? (j0 & 15) : j0, rf = 1, rl = 0, cw = 1; V d = 0.f;
        DC *qb = blkq(wq, ws, ly, q4 ? 16 : 32, K >> 5, r, k0 >> 5, &d, &rf, &rl, &cw);
        DC *ql = qb + ((lo / cw) * rf + rl) * cw + (lo % cw); B xm = (q4 && ly) ? 0x88u : 0u;
        LP(j, 8) { B by = ql[j] ^ xm; o[j] = d * V(q4 ? ((hi ? int(by >> 4) : int(by & 15)) - 8) : s8(by)); }
        R;
    }
    I ib = k0 & 255; DC *hb, *qb; kptr(wq, ws, dt, ly, L(r) * (K >> 8) + (k0 >> 8), hb, qb);
    if (dt == 12) {
        I p = ib >> 6, hi = (ib >> 5) & 1; int sc = 0, mn = 0; q4ks(hb + 4, 2 * p + hi, &sc, &mn);
        V ds = L1(hb) * V(sc), dm = L1(hb + 2) * V(mn); DC *qp = qb + p * 32 + (ib & 31);
        LP(j, 8) o[j] = ds * V(hi ? (qp[j] >> 4) : (qp[j] & 15)) - dm;
        R;
    }
    I hf = ib >> 7, rm = ib & 127, qd = rm >> 5, l0 = rm & 31;
    V dsc = L1(hb + 16) * V(s8(hb[hf * 8 + (l0 >> 4) + qd * 2]));
    DC *ql = qb + hf * 64 + ((qd & 1) ? 32 : 0), *qh = qb + 128 + hf * 32;
    LP(j, 8) { I l = l0 + j, lo = qd >= 2 ? (ql[l] >> 4) : (ql[l] & 15); o[j] = dsc * V(int(lo | (((qh[l] >> (qd * 2)) & 3) << 4)) - 32); }
}

SI V bdot(DC *wq, DC *ws, DC *ab, I dt, I ly, I nb, I row, I b) {
    if (dt == 8 || dt == 2) {
        bool q4 = dt == 2; I bq = q4 ? 16 : 32, rf = 1, rl = 0, cw = 1; V dw = 0.f;
        DC *qb = blkq(wq, ws, ly, bq, nb, row, b, &dw, &rf, &rl, &cw);
        B xm = (q4 && ly) ? 0x88u : 0u; int is = 0;
        LP(c, bq / cw) {
            DC *qc = qb + (c * rf + rl) * cw;
            LP(j, cw) {
                B by = qc[j] ^ xm;
                if (q4) is += (int(by & 15) - 8) * s8(ab[4 + c * cw + j]) + (int(by >> 4) - 8) * s8(ab[20 + c * cw + j]);
                else is += s8(by) * s8(ab[4 + c * cw + j]);
            }
        }
        R V(is) * (dw * L1(ab));
    }
    DC *hb, *qb; kptr(wq, ws, dt, ly, L(row) * nb + b, hb, qb); V da = L3(ab);
    if (dt == 12) {
        int ss = 0, sm = 0;
        LP(k, 8) {
            int sc = 0, mn = 0, is = 0; q4ks(hb + 4, k, &sc, &mn);
            DC *qp = qb + (k >> 1) * 32, *ap = ab + 20 + k * 32;
            LP(j, 32) is += int((k & 1) ? (qp[j] >> 4) : (qp[j] & 15)) * s8(ap[j]);
            ss += sc * is; sm += mn * s16(ld16(ab + 4 + k * 2));
        }
        R V(ss) * (L1(hb) * da) - V(sm) * (L1(hb + 2) * da);
    }
    int ss = 0;
    LP(hf, 2) {
        DC *ql = qb + hf * 64, *qh = qb + 128 + hf * 32, *sc = hb + hf * 8, *aq = ab + 20 + hf * 128;
        LP(is, 2) LP(qd, 4) {
            int d = 0; DC *qll = ql + ((qd & 1) ? 32 : 0);
            LP(j, 16) { I l = is * 16 + j, lo = qd >= 2 ? (qll[l] >> 4) : (qll[l] & 15); d += (int(lo | (((qh[l] >> (qd * 2)) & 3) << 4)) - 32) * s8(aq[l + qd * 32]); }
            ss += s8(sc[is + qd * 2]) * d;
        }
    }
    R V(ss) * (L1(hb + 16) * da);
}

/* ---- 12 Compute Kernels ---- */

KV ampk_k_embed(KA, G1) {
    AB; if (g >= a.n_rows) R;
    int tk = int(ld32(I0(g))); if (tk < 0 || I(tk) >= a.dim1) { if (!t) FL(1); R; }
    I r = I(tk), K = a.dim0; DU *ob = O0(g); DF *d = (DF *)ob; DC *wq = W + a.wq_off, *ws = W + a.ws_off;
    if (!a.dt) { device I *du = (device I *)ob; device const I *wu = (device const I *)wq + L(r) * K; FR(j, t, K, p) du[j] = wu[j]; }
    else if (a.dt == 1) { FR(j, t, K, p) d[j] = L1(wq + (L(r) * K + j) * 2); }
    else { FR(k, t * 8, K, p * 8) { V v[8]; dw8(wq, ws, a.dt, a.layout, K, r, k, v); LP(j, 8) d[k + j] = v[j]; } }
}

KV ampk_k_norm(KA, G1) {
    TG V p8[8], sc[2]; AB; if (g >= a.n_rows) R;
    CF *x = (CF *)I0(g), *w = (CF *)(W + a.wq_off); bool ln = a.op == 3, hb = ln && (a.flags & 4); CF *b = hb ? (CF *)(X + a.aux_off) : w;
    I Dm = a.dim0; V id = D(1.f, V(Dm));
    if (ln) { if (t < 8) { V s = 0; FR(j, t, Dm, 8) s = s + x[j]; p8[t] = s; } TB; if (!t) sc[0] = R8(p8) * id; TB; }
    else if (!t) sc[0] = 0;
    TB; V mn = sc[0];
    if (t < 8) { V s = 0; FR(j, t, Dm, 8) { V d = ln ? (x[j] - mn) : x[j]; s = s + d * d; } p8[t] = s; }
    TB; if (!t) { V ve = R8(p8) * id + a.f0; if (!fin(ve)) { FL(5); ab = 1; } else sc[1] = Q(ve); }
    TB; if (ab) R;
    V dn = sc[1]; DU *o = O0(g);
    if (a.flags & 3) { QC c = {x, w, b, mn, dn, 1, Dm, hb}; qrow(S, a.status_off, a.flags, c, o, t, p); }
    else { DF *y = (DF *)o; FR(j, t, Dm, p) { V v = D(x[j] - mn, dn) * w[j]; y[j] = hb ? (v + b[j]) : v; } }
}

KV ampk_k_head_rmsnorm(KA, G1) {
    TG V p8[8], rs; AB; if (g >= a.n_rows * a.dim0) R;
    I r = g / a.dim0, h = g % a.dim0, hd = a.dim2;
    L oo = a.out_stride ? a.out_off : a.in0_off; I os = a.out_stride ? a.out_stride : a.in0_stride;
    CF *x = (CF *)I0(r) + L(h) * hd, *w = (CF *)(W + a.wq_off); DF *y = (DF *)(S + oo + L(r) * os) + L(h) * hd;
    if (t < 8) { V s = 0.f; FR(j, t, hd, 8) s = s + x[j] * x[j]; p8[t] = s; }
    TB; if (!t) { V ve = R8(p8) * D(1.f, V(hd)) + a.f0; if (!fin(ve)) { FL(5); ab = 1; } else rs = Q(ve); }
    TB; if (ab) R;
    V rm = rs; FR(j, t, hd, p) y[j] = D(x[j], rm) * w[j];
}

KV ampk_k_quant_a8(KA, G1) {
    AB; if (g >= a.n_rows) R;
    CF *x = (CF *)I0(g); QC c = {x, x, x, 0.f, 1.f, 0, a.dim0, false};
    qrow(S, a.status_off, a.flags, c, O0(g), t, p);
}

KV ampk_k_matmul_decode(KA, G2, uint2 p [[threads_per_threadgroup]]) {
    AB;
    I row = g.x * (p.x >> 5) + s, tr = g.y; bool ok = row < a.dim1 && tr < a.n_rows; V ac = 0.f;
    if (ok) {
        bool ik = a.dt == 12 || a.dt == 14; I nb = ik ? (a.dim0 >> 8) : (a.dim0 >> 5), az = ik ? 276 : 36;
        DC *ip = I0(tr), *wq = W + a.wq_off, *ws = W + a.ws_off;
        FR(b, l, nb, 32) ac = ac + bdot(wq, ws, ip + L(b) * az, a.dt, a.layout, nb, row, b);
    }
    V sm = simd_sum(ac);
    if (!l && ok) {
        if (a.flags & 4) sm = sm + L3(X + a.aux_off + L(row) * 4);
        if ((a.flags & 0x10000u) && !fin(sm)) FL(5); else ((DF *)O0(tr))[row] = sm;
    }
}

KV ampk_k_matmul_prefill(KA, G2) {
    TG V As[1152], Ws[1152], Cs[256]; AB;
    I m0 = g.y * 32, n0 = g.x * 32, M = a.n_rows, N = a.dim1, K = a.dim0;
    I sr = (s >> 1) * 16, sc = (s & 1) * 16, r = t >> 2, c0 = (t & 3) << 3;
    bool ik = a.dt == 12 || a.dt == 14; DC *wq = W + a.wq_off, *ws = W + a.ws_off;
    M8 ac[2][2]; LP(i, 2) LP(j, 2) ac[i][j] = make_filled_simdgroup_matrix<V, 8, 8>(0.f);
    FR(k0, 0, K, 32) {
        if (m0 + r < M && k0 + c0 < K) {
            I gk = k0 + c0; DC *ap = I0(m0 + r) + L(ik ? (gk >> 8) : (gk >> 5)) * (ik ? 276 : 36);
            V da = ik ? L3(ap) : L1(ap); I of = (ik ? 20 : 4) + (ik ? (gk & 255) : (gk & 31));
            LP(j, 8) As[r * 36 + c0 + j] = da * V(s8(ap[of + j]));
        } else LP(j, 8) As[r * 36 + c0 + j] = 0.f;
        if (n0 + r < N && k0 + c0 < K) { V tm[8]; dw8(wq, ws, a.dt, a.layout, K, n0 + r, k0 + c0, tm); LP(j, 8) Ws[(c0 + j) * 36 + r] = tm[j]; }
        else LP(j, 8) Ws[(c0 + j) * 36 + r] = 0.f;
        TB;
        FR(kk, 0, 32, 8) {
            M8 ma[2], mb[2];
            LP(i, 2) { simdgroup_load(ma[i], As + (sr + i * 8) * 36 + kk, 36); simdgroup_load(mb[i], Ws + kk * 36 + sc + i * 8, 36); }
            LP(i, 2) LP(j, 2) simdgroup_multiply_accumulate(ac[i][j], ma[i], mb[j], ac[i][j]);
        }
        TB;
    }
    TGP V *sq = Cs + s * 64;
    LP(i, 2) LP(j, 2) {
        simdgroup_store(ac[i][j], sq, 8); SB;
        FR(e, l, 64, 32) {
            I rr = m0 + sr + i * 8 + (e >> 3), cc = n0 + sc + j * 8 + (e & 7);
            if (rr < M && cc < N) {
                V v = sq[e]; if (a.flags & 4) v = v + L3(X + a.aux_off + L(cc) * 4);
                if ((a.flags & 0x10000u) && !fin(v)) FL(5); else ((DF *)O0(rr))[cc] = v;
            }
        }
        SB;
    }
}

KV ampk_k_elem(KA, G1) {
    AB; if (g >= a.n_rows) R;
    CF *x = (CF *)I0(g); DU *o = O0(g); DF *y = (DF *)o; I N = a.dim0;
    if (a.op == 7 || a.op == 8) { CF *b = (CF *)(S + a.in1_off + L(g) * a.in1_stride); FR(j, t, N, p) y[j] = a.op == 7 ? (x[j] + b[j]) : (x[j] * b[j]); }
    else if (a.op == 17) { CF *pe = (CF *)(W + a.wq_off + L(a.pos + g) * L(N) * 4); FR(j, t, N, p) y[j] = x[j] + pe[j]; }
    else if (a.op == 9 || a.op == 11) {
        FR(j, t, N, p) {
            V v = x[j]; if (!fin(v)) { FL(5); continue; }
            if (a.op == 9) { y[j] = silf(v); continue; }
            V iv = a.dim1 == 1 ? (0.7978845608f * (v + 0.044715f * ((v * v) * v))) : (a.dim1 == 2 ? (1.702f * v) : (v * F(0x3F3504F3u)));
            if (!fin(iv)) FL(5);
            else y[j] = a.dim1 == 2 ? (v * sigf(iv)) : (0.5f * v * (1.f + (a.dim1 == 1 ? tnf(iv) : erff(iv))));
        }
    } else if (a.op == 10) {
        if (a.flags & 3) { QC c = {x, x, x, 0.f, 1.f, 2, N, false}; qrow(S, a.status_off, a.flags, c, o, t, p); }
        else { FR(j, t, N, p) { if (!fin(x[j]) || !fin(x[N + j])) FL(5); else y[j] = silf(x[j]) * x[N + j]; } }
    }
}

KV ampk_k_rope(KA, G1) {
    AB; if (g >= a.n_rows) R;
    I nh = a.dim0, hd = a.dim2, hf = hd >> 1;
    L oo = a.out_stride ? a.out_off : a.in0_off; I os = a.out_stride ? a.out_stride : a.in0_stride;
    CF *sr = (CF *)I0(g); DF *ds = (DF *)(S + oo + L(g) * os);
    L to = L(a.pos + g) * L(hf) * 4; CF *cr = (CF *)(W + a.wq_off + to), *sn = (CF *)(X + a.aux_off + to);
    FR(i, t, nh * hf, p) {
        I h = i / hf, j = i % hf, p0 = a.layout == 1 ? (h * hd + 2 * j) : (h * hd + j), p1 = a.layout == 1 ? (p0 + 1) : (p0 + hf);
        V x0 = sr[p0], x1 = sr[p1], c = cr[j], s = sn[j]; ds[p0] = x0 * c - x1 * s; ds[p1] = x0 * s + x1 * c;
    }
}

KV ampk_k_kv_write(KA, G1) {
    TG I ku[256]; AB; if (g >= a.n_rows * a.dim1) R;
    I r = g / a.dim1, h = g % a.dim1, hd = a.dim2, hf = hd >> 1;
    DC *kb = I0(r) + L(h) * L(hd) * 4, *vb = S + a.in1_off + L(r) * a.in1_stride + L(h) * L(hd) * 4;
    device const I *ki = (device const I *)kb, *vi = (device const I *)vb;
    if (a.flags & 8) {
        CF *kp = (CF *)kb; L to = L(a.pos + r) * L(hf) * 4;
        CF *cr = (CF *)(W + a.wq_off + to), *sn = (CF *)(X + a.aux_off + to);
        FR(j, t, hf, p) {
            I p0 = a.layout == 1 ? (2 * j) : j, p1 = a.layout == 1 ? (p0 + 1) : (p0 + hf);
            V x0 = kp[p0], x1 = kp[p1], c = cr[j], s = sn[j];
            ku[p0] = U(x0 * c - x1 * s); ku[p1] = U(x0 * s + x1 * c);
        }
    } else FR(j, t, hd, p) ku[j] = ki[j];
    TB;
    DU *kd = S + a.kv_base_off + L(h) * a.kv_head_stride + L(a.pos + r) * a.kv_row_bytes, *vd = kd + a.kv_side_stride;
    if (a.dt == 1) {
        FR(j, t, hd, p) {
            I uk = ku[j], uv = vi[j];
            if ((uk & E3) == E3 || (uv & E3) == E3) { FL(5); continue; }
            H hk = t16_u32(uk), hv = t16_u32(uv);
            if ((hk & 0x7C00u) == 0x7C00u || (hv & 0x7C00u) == 0x7C00u) FL(5); else { st16(kd + 2 * j, hk); st16(vd + 2 * j, hv); }
        }
    } else {
        FR(b, t, hd >> 5, p) {
            V tk[32], tv[32]; LP(j, 32) { tk[j] = F(ku[b * 32 + j]); tv[j] = F(vi[b * 32 + j]); }
            I rk = q32d(tk, kd + L(b) * 34, true), rv = q32d(tv, vd + L(b) * 34, true);
            if (rk) FL(rk); if (rv) FL(rv);
        }
    }
}

SI V adot(DC *kp, CF *qp, TGP const B *qa, I dt, I hd) {
    if (dt == 1) { V p[8] = {0, 0, 0, 0, 0, 0, 0, 0}; LP(e, hd) p[e & 7] = p[e & 7] + L1(kp + 2 * e) * qp[e]; R R8(p); }
    V a0 = 0.f, a1 = 0.f;
    LP(b, hd >> 5) {
        DC *kb = kp + L(b) * 34; TGP const B *qb = qa + b * 36; int is = 0; LP(j, 32) is += s8(kb[2 + j]) * s8(qb[4 + j]);
        V tm = V(is) * (L1(kb) * f16(H(qb[0]) | (H(qb[1]) << 8)));
        if (b & 1) a1 = a1 + tm; else a0 = a0 + tm;
    }
    R a0 + a1;
}

KV ampk_k_attn(KA, G1) {
    TG V sc[64], ep[8], sh[5], Os[256]; TG B qa[288]; AE; if (ab || g >= a.n_rows * a.dim0) R;
    I r = g / a.dim0, qh = g % a.dim0, hd = a.dim2, kh = qh / (a.dim0 / a.dim1), vs = a.pos + r + 1, kb = a.kv_row_bytes;
    CF *qp = (CF *)I0(r) + L(qh) * hd; DF *ds = (DF *)O0(r) + L(qh) * hd;
    DC *khp = S + a.kv_base_off + L(kh) * a.kv_head_stride, *vhp = khp + a.kv_side_stride;
    if (a.dt == 8) {
        FR(b, t, hd >> 5, p) { V tm[32]; B bo[36]; LP(j, 32) tm[j] = qp[b * 32 + j]; I rc = q32(tm, bo, false); if (rc) { FL(rc); AS(&er, 1u); } else LP(j, 36) qa[b * 36 + j] = bo[j]; }
        TB; I e0 = AL(&er); TB; if (e0) R;
    }
    FR(d, t, hd, p) Os[d] = 0.f;
    FR(t0, 0, vs, 64) {
        I tl = vs - t0 < 64 ? (vs - t0) : 64;
        FR(j, t, tl, p) { V sj = adot(khp + L(t0 + j) * kb, qp, qa, a.dt, hd) * a.f0; if (!fin(sj)) { FL(5); AS(&er, 1u); sc[j] = 0.f; } else sc[j] = sj; }
        TB; if (AL(&er)) R;
        if (!t) { V mt = sc[0]; FR(j, 1, tl, 1) mt = fmx(mt, sc[j]); sh[0] = mt; }
        TB; V mt = sh[0]; FR(j, t, tl, p) sc[j] = exd(sc[j], mt);
        TB; if (t < 8) { V s = 0.f; FR(j, t, tl, 8) s = s + sc[j]; ep[t] = s; }
        TB; if (!t) {
            V lt = R8(ep);
            if (!t0) { sh[3] = mt; sh[4] = lt; sh[1] = 0.f; sh[2] = 1.f; }
            else { V mn = fmx(sh[3], mt), af = exd(sh[3], mn), bf = exd(mt, mn); sh[1] = af; sh[2] = bf; sh[3] = mn; sh[4] = sh[4] * af + lt * bf; }
        }
        TB; V af = sh[1], bf = sh[2];
        FR(d, t, hd, p) {
            V ot = 0; L bo = L(d >> 5) * 34;
            LP(j, tl) { DC *vp = vhp + L(t0 + j) * kb; V vd = a.dt == 1 ? L1(vp + 2 * d) : (L1(vp + bo) * V(s8(vp[bo + 2 + (d & 31)]))); ot = ot + sc[j] * vd; }
            Os[d] = t0 ? (Os[d] * af + ot * bf) : ot;
        }
        TB;
    }
    V Lv = sh[4]; FR(d, t, hd, p) ds[d] = D(Os[d], Lv);
}

KV ampk_k_argmax(KA, G1) {
    TG I sv[256], si[256]; AE; if (ab || g) R;
    if (p > 256) { if (!t) FL(1); R; }
    device const I *lg = (device const I *)(S + a.in0_off); I bi = ~0u, bu = 0u; int bo = 0; bool bad = false;
    FR(i, t, a.dim0, p) {
        I u = lg[i];
        if ((u & E3) == E3) { bad = true; continue; }
        int o = ord32(u);
        if (bi == ~0u || o > bo || (o == bo && i < bi)) { bu = u; bo = o; bi = i; }
    }
    if (bad) { FL(5); AS(&er, 1u); }
    sv[t] = bu; si[t] = bi;
    TB; if (AL(&er)) R;
    if (!t) {
        I fi = ~0u, fu = 0u; int fo = 0;
        LP(k, p) {
            I ci = si[k]; if (ci == ~0u) continue;
            I cu = sv[k]; int co = ord32(cu);
            if (fi == ~0u || co > fo || (co == fo && ci < fi)) { fu = cu; fo = co; fi = ci; }
        }
        device I *so = (device I *)(S + a.status_off); so[1] = fi; so[2] = fu;
    }
}

KV ampk_k_probe_math(DU *S [[buffer(0)]], device const I *iu [[buffer(1)]], device I *ou [[buffer(2)]],
                     constant ampk_mtl_probe_args &q [[buffer(3)]], G1) {
    TG I ab; TG V tf[32]; I id = g * p + t;
    if (q.mode == 5) {
        if (!t) ab = AL((device atomic_uint *)S); TB; if (ab) R;
        bool mg = q.fault_tg == ~0u || g == q.fault_tg, ml = q.fault_lane == ~0u || (q.fault_lane == 0xFFFFFFFEu && ((t & 31) == 3 || (t & 31) == 19)) || t == q.fault_lane;
        bool inj = q.fault_code && mg && ml; if (inj) fail(S, 0, q.fault_code);
        V sm = simd_sum(inj ? 0.f : 1.f); TB; if (!inj && id < q.count) ou[id] = U(sm); R;
    }
    if (q.mode == 7) {
        CF *fi = (CF *)iu; DF *fo = (DF *)ou; I n = q.count < 32 ? q.count : 32;
        if (!g && t < n) tf[t] = fi[t];
        TB;
        if (!g && t < n) { I r = t + 1 < n ? t + 1 : 0; fo[r] = tf[r]; }
        R;
    }
    if (!q.mode && !id) ou[0] = U((F(q.count >= 2 ? iu[0] : 0x3F800400u) * F(q.count >= 2 ? iu[1] : 0x3F7FF800u)) - (q.count >= 3 ? F(iu[2]) : 1.f));
    else if (q.mode == 1 && id < q.count) ou[id] = U(D(F(iu[2 * id]), F(iu[2 * id + 1])));
    else if (q.mode == 2 && id < q.count) ou[id] = U(Q(F(iu[id])));
    else if (q.mode == 3 && id < q.count) ou[id] = U(Q(F(q.base + id)));
    else if (q.mode == 4 && !id) {
        I d[8] = {1u << 29, 63u << 23, 1, 2, (1u << 23) + 1, 1u << 23, 1, 0x3F2AAAABu};
        if (q.count >= 8) LP(k, 8) d[k] = iu[k];
        ou[0] = U(F(d[0]) * F(d[1])); ou[1] = U(F(d[2]) + F(d[3])); ou[2] = U(F(d[4]) - F(d[5])); ou[3] = U(D(F(d[6]), F(d[7])));
    } else if (q.mode == 6 && !id && q.count >= 24) {
        ou[0] = U(F(iu[0]) * F(iu[1])); ou[1] = U(F(iu[2]) + F(iu[3])); ou[2] = U(F(iu[4]) - F(iu[5]));
        ou[3] = U(F(iu[6]) * F(iu[7])); ou[4] = U(F(iu[8]) - F(iu[9]));
        ou[5] = U(F(iu[10]) * F(iu[11])); ou[6] = U(F(iu[12]) * F(iu[13]));
        ou[7] = U(F(iu[14]) * F(iu[15])); ou[8] = U(F(iu[16]) + F(iu[17]));
        ou[9] = U(F(iu[18]) + F(iu[19]));
        ou[10] = (F(iu[20]) < F(iu[21])) ? 1u : 0u;
        ou[11] = (F(iu[22]) < F(iu[23])) ? 1u : 0u;
    }
}
