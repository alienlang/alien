/* bench/audio_rt/cpp_matched.cc -- matched-algorithm C++ scalar & SIMD128/SSE4.2 comparators for
 * W1 (biquad8), W2 (svf16), W3 (synth64), and W6 (comp_lim) (docs/ALIEN-AUDIO-DSP-DESIGN.md section 10.2).
 * Freestanding zero-libc C++17: compiles natively (`clang++ -O3`) and directly to relocatable wasm32
 * (`clang++ --target=wasm32 -msimd128 -O3 -nostdlib -c`) with zero external symbols or relocations. */
#include <stdint.h>

#if defined(__wasm_simd128__)
#include <wasm_simd128.h>
#elif defined(__ARM_NEON) && defined(__aarch64__)
#include <arm_neon.h>
#elif defined(__SSE2__)
#include <immintrin.h>
#endif

#ifndef ADSP_FUSED
#define ADSP_FUSED 0
#endif

#if !defined(__FAST_MATH__)
#pragma STDC FP_CONTRACT OFF
#endif

#define ADSP_EXP __attribute__((visibility("default")))
#ifdef ADSP_FM_BUILD
#define cpp_w1_biquad8_scalar fm_w1_biquad8_scalar
#define cpp_w2_svf16_scalar   fm_w2_svf16_scalar
#define cpp_w2_svf16_simd     fm_w2_svf16_simd
#define cpp_w3_synth64_scalar fm_w3_synth64_scalar
#define cpp_w3_synth64_simd   fm_w3_synth64_simd
#define cpp_w6_comp_lim_scalar fm_w6_comp_lim_scalar
#endif

static inline uint32_t f32_u(float x) { uint32_t u = 0; __builtin_memcpy(&u, &x, 4u); return u; }
static inline float u_f32(uint32_t u) { float f = 0.0f; __builtin_memcpy(&f, &u, 4u); return f; }
static inline float fabs32(float x) { return u_f32(f32_u(x) & 0x7FFFFFFFu); }
static inline float pmin32(float a, float b) { return (b < a) ? b : a; }
static inline float pmax32(float a, float b) { return (a < b) ? b : a; }
static inline float canon32(float x) { return (x == x) ? x : u_f32(0x7FC00000u); }
static inline float flush32(float x) { return (fabs32(x) < u_f32(0x0D800000u)) ? 0.0f : x; }
static inline float guard32(float x, float r) { return ((f32_u(x) & 0x7F800000u) == 0x7F800000u) ? r : x; }
static inline float safe32(float x) {
  uint32_t u = f32_u(x) & 0x7FFFFFFFu;
  return ((u - 0x0D800000u) < 0x72000000u) ? x : 0.0f;
}
static inline float denan32(float x, float fb) { return (x == x) ? x : fb; }
static inline float clamp32(float x, float lo, float hi, float fb) { return pmin32(pmax32(denan32(x, fb), lo), hi); }

static inline int32_t cvt_fi32(float x) {
  if (!(x == x)) return 0;
  if (x >= 2147483648.0f) return 2147483647;
  if (x <= -2147483648.0f) return (-2147483647 - 1);
  return (int32_t)x;
}

static inline float mac32(float a, float b, float c) {
#if ADSP_FUSED && (defined(__FMA__) || defined(__ARM_FEATURE_FMA))
  return __builtin_fmaf(a, b, c);
#elif ADSP_FUSED
  /* Boldo-Melquiond exact round-to-odd binary32 FMA matching audio_rt.emit_c11_rt (section 7.1). */
  double p = (double)a * (double)b;
  double dc = (double)c;
  double s = p + dc;
  double as = s < 0.0 ? -s : s;
  if (!(as <= 1.7976931348623157e+308)) return (float)s;
  double v = s - p;
  double e = (p - (s - v)) + (dc - v);
  uint64_t sb = 0;
  __builtin_memcpy(&sb, &s, 8u);
  if (e != 0.0 && (sb & 1ull) == 0ull) {
    int same = (e > 0.0) == (s >= 0.0);
    sb = same ? (sb + 1ull) : (sb - 1ull);
    __builtin_memcpy(&s, &sb, 8u);
  }
  return (float)s;
#else
  return (a * b) + c;
#endif
}

/* =========================== W1: Stereo 8-section TDF-II Biquad Cascade =========================== */
extern "C" ADSP_EXP void cpp_w1_biquad8_scalar(
    float *__restrict__ st, const float *__restrict__ bk,
    const float *__restrict__ in0, const float *__restrict__ in1,
    float *__restrict__ out0, float *__restrict__ out1, uint32_t frames) {
  for (uint32_t f = 0; f < frames; f++) {
    float x0 = in0[f];
    for (uint32_t s = 0; s < 8u; s++) {
      uint32_t co = s * 5u, zo = s * 2u;
      float b0 = bk[co], b1 = bk[co + 1u], b2 = bk[co + 2u], a1 = bk[co + 3u], a2 = bk[co + 4u];
      float z1 = st[zo], z2 = st[zo + 1u];
      float y = mac32(b0, x0, z1);
      float nz1 = safe32(mac32(b1, x0, z2) - (a1 * y));
      float nz2 = safe32((b2 * x0) - (a2 * y));
      st[zo] = nz1; st[zo + 1u] = nz2; x0 = y;
    }
    out0[f] = canon32(x0);
    float x1 = in1[f];
    for (uint32_t s = 0; s < 8u; s++) {
      uint32_t co = s * 5u, zo = 16u + s * 2u;
      float b0 = bk[co], b1 = bk[co + 1u], b2 = bk[co + 2u], a1 = bk[co + 3u], a2 = bk[co + 4u];
      float z1 = st[zo], z2 = st[zo + 1u];
      float y = mac32(b0, x1, z1);
      float nz1 = safe32(mac32(b1, x1, z2) - (a1 * y));
      float nz2 = safe32((b2 * x1) - (a2 * y));
      st[zo] = nz1; st[zo + 1u] = nz2; x1 = y;
    }
    out1[f] = canon32(x1);
  }
}

/* =========================== W2: Bank of 16 Parallel TPT SVFs (Scalar) =========================== */
extern "C" ADSP_EXP void cpp_w2_svf16_scalar(
    float *__restrict__ st, const float *__restrict__ sc,
    const float *__restrict__ in0, float *__restrict__ out0,
    float gp_in, float kp_in, uint32_t frames) {
  for (uint32_t f = 0; f < frames; f++) {
    float v0 = in0[f];
    float gp = denan32(gp_in, 0.1f);
    float kv = pmin32(pmax32(denan32(kp_in, 1.0f), 0.05f), 4.0f);
    float sum0 = 0.0f, sum1 = 0.0f, sum2 = 0.0f, sum3 = 0.0f;
    for (uint32_t q = 0; q < 4u; q++) {
      uint32_t b = q * 4u;
      float lane_out[4];
      for (uint32_t l = 0; l < 4u; l++) {
        uint32_t i = b + l;
        float gv = pmin32(pmax32(denan32(gp * sc[i], 0.1f), 0.0001f), 4.0f);
        float ic1 = st[i], ic2 = st[16u + i];
        float den = mac32(gv, gv + kv, 1.0f);
        float a1 = 1.0f / den, a2 = gv * a1, a3 = gv * a2;
        float v3 = v0 - ic2;
        float v1 = mac32(a1, ic1, a2 * v3);
        float v2 = ic2 + mac32(a2, ic1, a3 * v3);
        st[i] = safe32((2.0f * v1) - ic1);
        st[16u + i] = safe32((2.0f * v2) - ic2);
        lane_out[l] = v2;
      }
      sum0 += lane_out[0]; sum1 += lane_out[1]; sum2 += lane_out[2]; sum3 += lane_out[3];
    }
    out0[f] = canon32((sum0 + sum1) + (sum2 + sum3));
  }
}

/* =========================== W3: 64-Voice Polyphonic Synth (Scalar) =========================== */
static inline float polyblep_s(float t, float dt) {
  float u1 = t / dt;
  float b1 = ((2.0f * u1) - (u1 * u1)) - 1.0f;
  float u2 = (t - 1.0f) / dt;
  float b2 = mac32(u2, u2, mac32(2.0f, u2, 1.0f));
  return (t < dt) ? b1 : (((1.0f - dt) < t) ? b2 : 0.0f);
}

extern "C" ADSP_EXP void cpp_w3_synth64_scalar(
    float *__restrict__ st, const float *__restrict__ params,
    float *__restrict__ out0, float *__restrict__ out1, uint32_t frames) {
  const float norm = 2.0f / 64.0f;
  for (uint32_t f = 0; f < frames; f++) {
    float gv = clamp32(params[128], 0.0001f, 4.0f, 0.25f);
    float kv = clamp32(params[129], 0.01f, 4.0f, 0.7f);
    float a1 = 1.0f / mac32(gv, gv + kv, 1.0f);
    float a2 = gv * a1, a3 = gv * a2;
    float akv = clamp32(params[130], 0.00001f, 1.0f, 0.01f);
    float dcv = clamp32(params[131], 0.00001f, 1.0f, 0.002f);
    float suv = clamp32(params[132], 0.0f, 1.0f, 0.7f);
    float rlv = clamp32(params[133], 0.00001f, 1.0f, 0.002f);
    float accL = 0.0f, accR = 0.0f;
    for (uint32_t vg = 0; vg < 16u; vg++) {
      float vo[4];
      for (uint32_t l = 0; l < 4u; l++) {
        uint32_t v = vg * 4u + l;
        float ph = clamp32(st[v], 0.0f, 0.99999994f, 0.0f);
        float dtv = clamp32(params[v], 0.000001f, 0.45f, 0.005f);
        float gtv = clamp32(params[64u + v], 0.0f, 1.0f, 0.0f);
        float saw = mac32(2.0f, ph, -1.0f) - polyblep_s(ph, dtv);
        float phn0 = ph + dtv;
        st[v] = safe32((phn0 < 1.0f) ? phn0 : (phn0 - 1.0f));
        float i1 = st[64u + v], i2 = st[128u + v];
        float v3 = saw - i2;
        float v1 = mac32(a1, i1, a2 * v3);
        float v2 = mac32(a2, i1, mac32(a3, v3, i2));
        st[64u + v] = safe32((2.0f * v1) - i1);
        st[128u + v] = safe32((2.0f * v2) - i2);
        float ev = clamp32(st[192u + v], 0.0f, 1.0f, 0.0f);
        float sv = clamp32(st[256u + v], 0.0f, 4.0f, 0.0f);
        int go = (0.5f < gtv);
        float s0 = go ? ((sv == 0.0f) ? 1.0f : ((sv == 4.0f) ? 1.0f : sv)) : ((sv == 0.0f) ? 0.0f : 4.0f);
        float e1 = ev + akv, e2 = ev - dcv, e4 = ev - rlv;
        float en = safe32((s0 == 1.0f) ? pmin32(e1, 1.0f)
                        : ((s0 == 2.0f) ? pmax32(e2, suv)
                        : ((s0 == 3.0f) ? suv
                        : ((s0 == 4.0f) ? pmax32(e4, 0.0f) : 0.0f))));
        float sn = safe32((s0 == 1.0f) ? ((1.0f <= e1) ? 2.0f : 1.0f)
                        : ((s0 == 2.0f) ? ((e2 <= suv) ? 3.0f : 2.0f)
                        : ((s0 == 4.0f) ? ((e4 <= 0.0f) ? 0.0f : 4.0f) : s0)));
        st[192u + v] = en; st[256u + v] = sn;
        vo[l] = v2 * en;
      }
      accL = accL + (vo[0] + vo[2]);
      accR = accR + (vo[1] + vo[3]);
    }
    out0[f] = canon32(accL * norm);
    out1[f] = canon32(accR * norm);
  }
}

/* =========================== W6: Lookahead dB Comp + Lookahead Limiter =========================== */
static inline float pow_u_e_s(float u, float e) {
  float pu = clamp32(u, 1.0e-30f, 1.0f, 1.0f);
  int32_t ub = (int32_t)f32_u(canon32(pu));
  float uex = (float)((int32_t)(((uint32_t)ub >> 23) - 127u));
  int32_t mb = (ub & 8388607) | 1065353216;
  float um = guard32(u_f32((uint32_t)mb), 1.0f);
  float lf = (um - 1.0f) / (um + 1.0f);
  float lf2 = lf * lf;
  float lp = mac32(lf2, mac32(lf2, mac32(lf2, 0.14285714285714285f, 0.2f), 0.3333333333333333f), 1.0f);
  float l2u = mac32(2.8853900817779268f * lf, lp, uex);
  float lg = clamp32(e * l2u, -40.0f, 0.0f, 0.0f);
  int32_t kt = cvt_fi32(lg);
  int32_t kf = (lg < (float)kt) ? (kt - 1) : kt;
  float rf = lg - (float)kf;
  float e1 = mac32(rf, 1.3333558146428443e-3f, 9.618129107628477e-3f);
  float e2 = mac32(rf, e1, 5.550410866482158e-2f);
  float e3 = mac32(rf, e2, 2.402265069591007e-1f);
  float e4 = mac32(rf, e3, 6.931471805599453e-1f);
  float e5 = mac32(rf, e4, 1.0f);
  uint32_t scb = (uint32_t)(kf + 127) << 23;
  float sc = guard32(u_f32(scb), 1.0f);
  return clamp32(sc * e5, 0.0f, 1.0f, 1.0f);
}

extern "C" ADSP_EXP void cpp_w6_comp_lim_scalar(
    float *__restrict__ cst, float *__restrict__ cdl0, float *__restrict__ cdl1,
    float *__restrict__ lst, float *__restrict__ ldl0, float *__restrict__ ldl1,
    uint32_t *__restrict__ dcur, const float *__restrict__ params,
    const float *__restrict__ in0, const float *__restrict__ in1,
    float *__restrict__ out0, float *__restrict__ out1, uint32_t frames) {
  uint32_t c0 = dcur[0] & 31u, c1 = dcur[1] & 31u, c2 = dcur[2] & 31u, c3 = dcur[3] & 31u;
  for (uint32_t f = 0; f < frames; f++) {
    /* Compressor (la=16, cap=32) */
    float x0 = in0[f], x1 = in1[f];
    float d0 = cdl0[(c0 - 16u) & 31u], d1 = cdl1[(c1 - 16u) & 31u];
    cdl0[c0] = safe32(x0); cdl1[c1] = safe32(x1);
    float pk = pmax32(pmax32(fabs32(guard32(x0, 0.0f)), fabs32(guard32(d0, 0.0f))),
                      pmax32(fabs32(guard32(x1, 0.0f)), fabs32(guard32(d1, 0.0f))));
    float thr = clamp32(params[0], 0.001f, 1.0f, 0.5f);
    float rat = clamp32(params[1], 1.0f, 100.0f, 4.0f);
    float atk = clamp32(params[2], 0.0f, 0.9999f, 0.9f);
    float rel = clamp32(params[3], 0.0f, 0.9999f, 0.995f);
    float mk = clamp32(params[4], 0.1f, 16.0f, 1.0f);
    float ep = pmax32(guard32(cst[0], 0.0f), 0.0f);
    float hc = clamp32(cst[1], 0.0f, 16.0f, 0.0f);
    int is_atk = (ep < pk), is_hld = (0.5f < hc);
    float env_a = mac32(atk, ep, (1.0f - atk) * pk);
    float env_r = mac32(rel, ep, (1.0f - rel) * pk);
    float env = safe32(is_atk ? env_a : (is_hld ? ep : env_r));
    float hcn = safe32(is_atk ? 16.0f : pmax32(hc - 1.0f, 0.0f));
    cst[0] = env; cst[1] = hcn;
    float u = thr / pmax32(thr, env);
    float exp_r = 1.0f - (1.0f / rat);
    float gr_pow = pow_u_e_s(u, exp_r);
    float gr = (env <= thr) ? 1.0f : ((rat <= 1.0f) ? 1.0f : gr_pow);
    float g = gr * mk;
    float y0 = safe32(d0 * g), y1 = safe32(d1 * g);

    /* Limiter (la=16, cap=32) */
    float ld0 = ldl0[(c2 - 16u) & 31u], ld1 = ldl1[(c3 - 16u) & 31u];
    ldl0[c2] = safe32(y0); ldl1[c3] = safe32(y1);
    float lpk = pmax32(pmax32(fabs32(guard32(y0, 0.0f)), fabs32(guard32(ld0, 0.0f))),
                       pmax32(fabs32(guard32(y1, 0.0f)), fabs32(guard32(ld1, 0.0f))));
    float ce = clamp32(params[5], 0.01f, 1.0f, 0.95f);
    float lrel = clamp32(params[6], 0.0f, 0.9999f, 0.995f);
    float lep = pmax32(guard32(lst[0], 0.0f), 0.0f);
    float lhc = clamp32(lst[1], 0.0f, 16.0f, 0.0f);
    int rise = (lep <= lpk), lhld = (0.5f < lhc);
    float lenv = safe32(rise ? lpk : (lhld ? lep : pmax32(lpk, lrel * lep)));
    float lhcn = safe32(rise ? 16.0f : pmax32(lhc - 1.0f, 0.0f));
    lst[0] = lenv; lst[1] = lhcn;
    float lg = (ce < lenv) ? (ce / lenv) : 1.0f;
    float o0 = flush32(pmin32(pmax32(guard32(ld0 * lg, 0.0f), -ce), ce));
    float o1 = flush32(pmin32(pmax32(guard32(ld1 * lg, 0.0f), -ce), ce));
    out0[f] = canon32(o0); out1[f] = canon32(o1);
    c0 = (c0 + 1u) & 31u; c1 = (c1 + 1u) & 31u; c2 = (c2 + 1u) & 31u; c3 = (c3 + 1u) & 31u;
  }
  dcur[0] = c0; dcur[1] = c1; dcur[2] = c2; dcur[3] = c3;
}

/* =========================== Hand-Vectorized SIMD Intrinsics Arms =========================== */
#if defined(__wasm_simd128__)

static inline v128_t v_pmin(v128_t a, v128_t b) { return wasm_f32x4_pmin(a, b); }
static inline v128_t v_pmax(v128_t a, v128_t b) { return wasm_f32x4_pmax(a, b); }
static inline v128_t v_mac(v128_t a, v128_t b, v128_t c) { return wasm_f32x4_add(wasm_f32x4_mul(a, b), c); }
static inline v128_t v_denan(v128_t x, v128_t fb) { return wasm_v128_bitselect(x, fb, wasm_f32x4_eq(x, x)); }
static inline v128_t v_clamp(v128_t x, v128_t lo, v128_t hi, v128_t fb) { return v_pmin(v_pmax(v_denan(x, fb), lo), hi); }
static inline v128_t v_safe(v128_t x) {
  v128_t mag = wasm_f32x4_abs(x);
  v128_t sub = wasm_i32x4_sub(mag, wasm_i32x4_splat(0x0D800000));
  v128_t keep = wasm_u32x4_lt(sub, wasm_i32x4_splat(0x72000000));
  return wasm_v128_and(x, keep);
}

extern "C" ADSP_EXP void cpp_w2_svf16_simd(
    float *__restrict__ st, const float *__restrict__ sc,
    const float *__restrict__ in0, float *__restrict__ out0,
    float gp_in, float kp_in, uint32_t frames) {
  v128_t one = wasm_f32x4_splat(1.0f), two = wasm_f32x4_splat(2.0f);
  v128_t vlo = wasm_f32x4_splat(0.0001f), vhi = wasm_f32x4_splat(4.0f), vfb = wasm_f32x4_splat(0.1f);
  for (uint32_t f = 0; f < frames; f++) {
    v128_t v0 = wasm_f32x4_splat(in0[f]);
    v128_t gpv = wasm_f32x4_splat(denan32(gp_in, 0.1f));
    v128_t kv = wasm_f32x4_splat(pmin32(pmax32(denan32(kp_in, 1.0f), 0.05f), 4.0f));
    v128_t sum = wasm_f32x4_splat(0.0f);
    for (uint32_t q = 0; q < 4u; q++) {
      uint32_t i = q * 4u;
      v128_t gv = v_clamp(wasm_f32x4_mul(gpv, wasm_v128_load(sc + i)), vlo, vhi, vfb);
      v128_t ic1 = wasm_v128_load(st + i);
      v128_t ic2 = wasm_v128_load(st + 16u + i);
      v128_t den = v_mac(gv, wasm_f32x4_add(gv, kv), one);
      v128_t a1 = wasm_f32x4_div(one, den);
      v128_t a2 = wasm_f32x4_mul(gv, a1);
      v128_t a3 = wasm_f32x4_mul(gv, a2);
      v128_t v3 = wasm_f32x4_sub(v0, ic2);
      v128_t v1 = v_mac(a1, ic1, wasm_f32x4_mul(a2, v3));
      v128_t v2 = wasm_f32x4_add(ic2, v_mac(a2, ic1, wasm_f32x4_mul(a3, v3)));
      wasm_v128_store(st + i, v_safe(wasm_f32x4_sub(wasm_f32x4_mul(two, v1), ic1)));
      wasm_v128_store(st + 16u + i, v_safe(wasm_f32x4_sub(wasm_f32x4_mul(two, v2), ic2)));
      sum = wasm_f32x4_add(sum, v2);
    }
    float s = (wasm_f32x4_extract_lane(sum, 0) + wasm_f32x4_extract_lane(sum, 1)) +
              (wasm_f32x4_extract_lane(sum, 2) + wasm_f32x4_extract_lane(sum, 3));
    out0[f] = canon32(s);
  }
}

extern "C" ADSP_EXP void cpp_w3_synth64_simd(
    float *__restrict__ st, const float *__restrict__ params,
    float *__restrict__ out0, float *__restrict__ out1, uint32_t frames) {
  v128_t zero = wasm_f32x4_splat(0.0f), half = wasm_f32x4_splat(0.5f), one = wasm_f32x4_splat(1.0f);
  v128_t two = wasm_f32x4_splat(2.0f), three = wasm_f32x4_splat(3.0f), four = wasm_f32x4_splat(4.0f);
  v128_t neg1 = wasm_f32x4_splat(-1.0f), ph_hi = wasm_f32x4_splat(0.99999994f);
  v128_t dt_lo = wasm_f32x4_splat(0.000001f), dt_hi = wasm_f32x4_splat(0.45f), dt_fb = wasm_f32x4_splat(0.005f);
  const float norm = 2.0f / 64.0f;
  for (uint32_t f = 0; f < frames; f++) {
    v128_t gv = wasm_f32x4_splat(clamp32(params[128], 0.0001f, 4.0f, 0.25f));
    v128_t kv = wasm_f32x4_splat(clamp32(params[129], 0.01f, 4.0f, 0.7f));
    v128_t a1 = wasm_f32x4_div(one, v_mac(gv, wasm_f32x4_add(gv, kv), one));
    v128_t a2 = wasm_f32x4_mul(gv, a1), a3 = wasm_f32x4_mul(gv, a2);
    v128_t akv = wasm_f32x4_splat(clamp32(params[130], 0.00001f, 1.0f, 0.01f));
    v128_t dcv = wasm_f32x4_splat(clamp32(params[131], 0.00001f, 1.0f, 0.002f));
    v128_t suv = wasm_f32x4_splat(clamp32(params[132], 0.0f, 1.0f, 0.7f));
    v128_t rlv = wasm_f32x4_splat(clamp32(params[133], 0.00001f, 1.0f, 0.002f));
    float accL = 0.0f, accR = 0.0f;
    for (uint32_t vg = 0; vg < 16u; vg++) {
      uint32_t idx = vg * 4u;
      v128_t ph = v_clamp(wasm_v128_load(st + idx), zero, ph_hi, zero);
      v128_t dtv = v_clamp(wasm_v128_load(params + idx), dt_lo, dt_hi, dt_fb);
      v128_t gtv = v_clamp(wasm_v128_load(params + 64u + idx), zero, one, zero);
      v128_t u1 = wasm_f32x4_div(ph, dtv);
      v128_t b1 = wasm_f32x4_sub(wasm_f32x4_sub(wasm_f32x4_mul(two, u1), wasm_f32x4_mul(u1, u1)), one);
      v128_t u2 = wasm_f32x4_div(wasm_f32x4_sub(ph, one), dtv);
      v128_t b2 = v_mac(u2, u2, v_mac(two, u2, one));
      v128_t pb = wasm_v128_bitselect(b1, wasm_v128_bitselect(b2, zero, wasm_f32x4_lt(wasm_f32x4_sub(one, dtv), ph)),
                                      wasm_f32x4_lt(ph, dtv));
      v128_t saw = wasm_f32x4_sub(v_mac(two, ph, neg1), pb);
      v128_t phn0 = wasm_f32x4_add(ph, dtv);
      wasm_v128_store(st + idx, v_safe(wasm_v128_bitselect(phn0, wasm_f32x4_sub(phn0, one), wasm_f32x4_lt(phn0, one))));
      v128_t i1 = wasm_v128_load(st + 64u + idx), i2 = wasm_v128_load(st + 128u + idx);
      v128_t v3 = wasm_f32x4_sub(saw, i2);
      v128_t v1 = v_mac(a1, i1, wasm_f32x4_mul(a2, v3));
      v128_t v2 = v_mac(a2, i1, v_mac(a3, v3, i2));
      wasm_v128_store(st + 64u + idx, v_safe(wasm_f32x4_sub(wasm_f32x4_mul(two, v1), i1)));
      wasm_v128_store(st + 128u + idx, v_safe(wasm_f32x4_sub(wasm_f32x4_mul(two, v2), i2)));
      v128_t ev = v_clamp(wasm_v128_load(st + 192u + idx), zero, one, zero);
      v128_t sv = v_clamp(wasm_v128_load(st + 256u + idx), zero, four, zero);
      v128_t go = wasm_f32x4_lt(half, gtv);
      v128_t s_on = wasm_v128_bitselect(one, wasm_v128_bitselect(one, sv, wasm_f32x4_eq(sv, four)), wasm_f32x4_eq(sv, zero));
      v128_t s_off = wasm_v128_bitselect(zero, four, wasm_f32x4_eq(sv, zero));
      v128_t s0 = wasm_v128_bitselect(s_on, s_off, go);
      v128_t e1 = wasm_f32x4_add(ev, akv), e2 = wasm_f32x4_sub(ev, dcv), e4 = wasm_f32x4_sub(ev, rlv);
      v128_t en = v_safe(wasm_v128_bitselect(v_pmin(e1, one),
                    wasm_v128_bitselect(v_pmax(e2, suv),
                      wasm_v128_bitselect(suv,
                        wasm_v128_bitselect(v_pmax(e4, zero), zero, wasm_f32x4_eq(s0, four)),
                        wasm_f32x4_eq(s0, three)),
                      wasm_f32x4_eq(s0, two)),
                    wasm_f32x4_eq(s0, one)));
      v128_t sn = v_safe(wasm_v128_bitselect(wasm_v128_bitselect(two, one, wasm_f32x4_le(one, e1)),
                    wasm_v128_bitselect(wasm_v128_bitselect(three, two, wasm_f32x4_le(e2, suv)),
                      wasm_v128_bitselect(wasm_v128_bitselect(zero, four, wasm_f32x4_le(e4, zero)), s0, wasm_f32x4_eq(s0, four)),
                      wasm_f32x4_eq(s0, two)),
                    wasm_f32x4_eq(s0, one)));
      wasm_v128_store(st + 192u + idx, en);
      wasm_v128_store(st + 256u + idx, sn);
      v128_t vo = wasm_f32x4_mul(v2, en);
      accL += wasm_f32x4_extract_lane(vo, 0) + wasm_f32x4_extract_lane(vo, 2);
      accR += wasm_f32x4_extract_lane(vo, 1) + wasm_f32x4_extract_lane(vo, 3);
    }
    out0[f] = canon32(accL * norm);
    out1[f] = canon32(accR * norm);
  }
}

#elif defined(__ARM_NEON) && defined(__aarch64__)

static inline float32x4_t n_sel(float32x4_t a, float32x4_t b, uint32x4_t m) { return vbslq_f32(m, a, b); }
static inline float32x4_t n_pmin(float32x4_t a, float32x4_t b) { return vbslq_f32(vcltq_f32(b, a), b, a); }
static inline float32x4_t n_pmax(float32x4_t a, float32x4_t b) { return vbslq_f32(vcltq_f32(a, b), b, a); }
static inline float32x4_t n_mac(float32x4_t a, float32x4_t b, float32x4_t c) {
#if ADSP_FUSED && defined(__ARM_FEATURE_FMA)
  return vfmaq_f32(c, a, b);
#elif ADSP_FUSED
  float fa[4], fb[4], fc[4], fr[4];
  vst1q_f32(fa, a); vst1q_f32(fb, b); vst1q_f32(fc, c);
  for (int i = 0; i < 4; i++) fr[i] = mac32(fa[i], fb[i], fc[i]);
  return vld1q_f32(fr);
#else
  return vaddq_f32(vmulq_f32(a, b), c);
#endif
}
static inline float32x4_t n_denan(float32x4_t x, float32x4_t fb) { return vbslq_f32(vceqq_f32(x, x), x, fb); }
static inline float32x4_t n_clamp(float32x4_t x, float32x4_t lo, float32x4_t hi, float32x4_t fb) {
  return n_pmin(n_pmax(n_denan(x, fb), lo), hi);
}
static inline float32x4_t n_safe(float32x4_t x) {
  uint32x4_t ux = vreinterpretq_u32_f32(x);
  uint32x4_t mag = vandq_u32(ux, vdupq_n_u32(0x7FFFFFFFu));
  uint32x4_t keep = vcltq_u32(vsubq_u32(mag, vdupq_n_u32(0x0D800000u)), vdupq_n_u32(0x72000000u));
  return vreinterpretq_f32_u32(vandq_u32(ux, keep));
}

extern "C" ADSP_EXP void cpp_w2_svf16_simd(
    float *__restrict__ st, const float *__restrict__ sc,
    const float *__restrict__ in0, float *__restrict__ out0,
    float gp_in, float kp_in, uint32_t frames) {
  float32x4_t one = vdupq_n_f32(1.0f), two = vdupq_n_f32(2.0f);
  float32x4_t vlo = vdupq_n_f32(0.0001f), vhi = vdupq_n_f32(4.0f), vfb = vdupq_n_f32(0.1f);
  for (uint32_t f = 0; f < frames; f++) {
    float32x4_t v0 = vdupq_n_f32(in0[f]);
    float32x4_t gpv = vdupq_n_f32(denan32(gp_in, 0.1f));
    float32x4_t kv = vdupq_n_f32(pmin32(pmax32(denan32(kp_in, 1.0f), 0.05f), 4.0f));
    float32x4_t sum = vdupq_n_f32(0.0f);
    for (uint32_t q = 0; q < 4u; q++) {
      uint32_t i = q * 4u;
      float32x4_t gv = n_clamp(vmulq_f32(gpv, vld1q_f32(sc + i)), vlo, vhi, vfb);
      float32x4_t ic1 = vld1q_f32(st + i), ic2 = vld1q_f32(st + 16u + i);
      float32x4_t den = n_mac(gv, vaddq_f32(gv, kv), one);
      float32x4_t a1 = vdivq_f32(one, den), a2 = vmulq_f32(gv, a1), a3 = vmulq_f32(gv, a2);
      float32x4_t v3 = vsubq_f32(v0, ic2);
      float32x4_t v1 = n_mac(a1, ic1, vmulq_f32(a2, v3));
      float32x4_t v2 = vaddq_f32(ic2, n_mac(a2, ic1, vmulq_f32(a3, v3)));
      vst1q_f32(st + i, n_safe(vsubq_f32(vmulq_f32(two, v1), ic1)));
      vst1q_f32(st + 16u + i, n_safe(vsubq_f32(vmulq_f32(two, v2), ic2)));
      sum = vaddq_f32(sum, v2);
    }
    float sv[4]; vst1q_f32(sv, sum);
    out0[f] = canon32((sv[0] + sv[1]) + (sv[2] + sv[3]));
  }
}

extern "C" ADSP_EXP void cpp_w3_synth64_simd(
    float *__restrict__ st, const float *__restrict__ params,
    float *__restrict__ out0, float *__restrict__ out1, uint32_t frames) {
  float32x4_t zero = vdupq_n_f32(0.0f), half = vdupq_n_f32(0.5f), one = vdupq_n_f32(1.0f);
  float32x4_t two = vdupq_n_f32(2.0f), three = vdupq_n_f32(3.0f), four = vdupq_n_f32(4.0f);
  float32x4_t neg1 = vdupq_n_f32(-1.0f), ph_hi = vdupq_n_f32(0.99999994f);
  float32x4_t dt_lo = vdupq_n_f32(0.000001f), dt_hi = vdupq_n_f32(0.45f), dt_fb = vdupq_n_f32(0.005f);
  const float norm = 2.0f / 64.0f;
  for (uint32_t f = 0; f < frames; f++) {
    float32x4_t gv = vdupq_n_f32(clamp32(params[128], 0.0001f, 4.0f, 0.25f));
    float32x4_t kv = vdupq_n_f32(clamp32(params[129], 0.01f, 4.0f, 0.7f));
    float32x4_t a1 = vdivq_f32(one, n_mac(gv, vaddq_f32(gv, kv), one));
    float32x4_t a2 = vmulq_f32(gv, a1), a3 = vmulq_f32(gv, a2);
    float32x4_t akv = vdupq_n_f32(clamp32(params[130], 0.00001f, 1.0f, 0.01f));
    float32x4_t dcv = vdupq_n_f32(clamp32(params[131], 0.00001f, 1.0f, 0.002f));
    float32x4_t suv = vdupq_n_f32(clamp32(params[132], 0.0f, 1.0f, 0.7f));
    float32x4_t rlv = vdupq_n_f32(clamp32(params[133], 0.00001f, 1.0f, 0.002f));
    float accL = 0.0f, accR = 0.0f;
    for (uint32_t vg = 0; vg < 16u; vg++) {
      uint32_t idx = vg * 4u;
      float32x4_t ph = n_clamp(vld1q_f32(st + idx), zero, ph_hi, zero);
      float32x4_t dtv = n_clamp(vld1q_f32(params + idx), dt_lo, dt_hi, dt_fb);
      float32x4_t gtv = n_clamp(vld1q_f32(params + 64u + idx), zero, one, zero);
      float32x4_t u1 = vdivq_f32(ph, dtv);
      float32x4_t b1 = vsubq_f32(vsubq_f32(vmulq_f32(two, u1), vmulq_f32(u1, u1)), one);
      float32x4_t u2 = vdivq_f32(vsubq_f32(ph, one), dtv);
      float32x4_t b2 = n_mac(u2, u2, n_mac(two, u2, one));
      float32x4_t pb = n_sel(b1, n_sel(b2, zero, vcltq_f32(vsubq_f32(one, dtv), ph)), vcltq_f32(ph, dtv));
      float32x4_t saw = vsubq_f32(n_mac(two, ph, neg1), pb);
      float32x4_t phn0 = vaddq_f32(ph, dtv);
      vst1q_f32(st + idx, n_safe(n_sel(phn0, vsubq_f32(phn0, one), vcltq_f32(phn0, one))));
      float32x4_t i1 = vld1q_f32(st + 64u + idx), i2 = vld1q_f32(st + 128u + idx);
      float32x4_t v3 = vsubq_f32(saw, i2);
      float32x4_t v1 = n_mac(a1, i1, vmulq_f32(a2, v3));
      float32x4_t v2 = n_mac(a2, i1, n_mac(a3, v3, i2));
      vst1q_f32(st + 64u + idx, n_safe(vsubq_f32(vmulq_f32(two, v1), i1)));
      vst1q_f32(st + 128u + idx, n_safe(vsubq_f32(vmulq_f32(two, v2), i2)));
      float32x4_t ev = n_clamp(vld1q_f32(st + 192u + idx), zero, one, zero);
      float32x4_t sv = n_clamp(vld1q_f32(st + 256u + idx), zero, four, zero);
      uint32x4_t go = vcltq_f32(half, gtv);
      float32x4_t s_on = n_sel(one, n_sel(one, sv, vceqq_f32(sv, four)), vceqq_f32(sv, zero));
      float32x4_t s_off = n_sel(zero, four, vceqq_f32(sv, zero));
      float32x4_t s0 = n_sel(s_on, s_off, go);
      float32x4_t e1 = vaddq_f32(ev, akv), e2 = vsubq_f32(ev, dcv), e4 = vsubq_f32(ev, rlv);
      float32x4_t en = n_safe(n_sel(n_pmin(e1, one),
                    n_sel(n_pmax(e2, suv),
                      n_sel(suv, n_sel(n_pmax(e4, zero), zero, vceqq_f32(s0, four)), vceqq_f32(s0, three)),
                      vceqq_f32(s0, two)),
                    vceqq_f32(s0, one)));
      float32x4_t sn = n_safe(n_sel(n_sel(two, one, vcleq_f32(one, e1)),
                    n_sel(n_sel(three, two, vcleq_f32(e2, suv)),
                      n_sel(n_sel(zero, four, vcleq_f32(e4, zero)), s0, vceqq_f32(s0, four)),
                      vceqq_f32(s0, two)),
                    vceqq_f32(s0, one)));
      vst1q_f32(st + 192u + idx, en);
      vst1q_f32(st + 256u + idx, sn);
      float vo[4]; vst1q_f32(vo, vmulq_f32(v2, en));
      accL += vo[0] + vo[2];
      accR += vo[1] + vo[3];
    }
    out0[f] = canon32(accL * norm);
    out1[f] = canon32(accR * norm);
  }
}

#elif defined(__SSE2__)

static inline __m128 s_sel(__m128 a, __m128 b, __m128 m) {
  return _mm_or_ps(_mm_and_ps(m, a), _mm_andnot_ps(m, b));
}
static inline __m128 s_pmin(__m128 a, __m128 b) { return s_sel(b, a, _mm_cmplt_ps(b, a)); }
static inline __m128 s_pmax(__m128 a, __m128 b) { return s_sel(b, a, _mm_cmplt_ps(a, b)); }
static inline __m128 s_mac(__m128 a, __m128 b, __m128 c) {
#if ADSP_FUSED && defined(__FMA__)
  return _mm_fmadd_ps(a, b, c);
#elif ADSP_FUSED
  alignas(16) float fa[4], fb[4], fc[4], fr[4];
  _mm_store_ps(fa, a); _mm_store_ps(fb, b); _mm_store_ps(fc, c);
  for (int i = 0; i < 4; i++) fr[i] = mac32(fa[i], fb[i], fc[i]);
  return _mm_load_ps(fr);
#else
  return _mm_add_ps(_mm_mul_ps(a, b), c);
#endif
}
static inline __m128 s_denan(__m128 x, __m128 fb) { return s_sel(x, fb, _mm_cmpeq_ps(x, x)); }
static inline __m128 s_clamp(__m128 x, __m128 lo, __m128 hi, __m128 fb) { return s_pmin(s_pmax(s_denan(x, fb), lo), hi); }
static inline __m128 s_safe(__m128 x) {
  __m128i ux = _mm_castps_si128(x);
  __m128i mag = _mm_and_si128(ux, _mm_set1_epi32(0x7FFFFFFF));
  __m128i sub = _mm_sub_epi32(mag, _mm_set1_epi32(0x0D800000));
  __m128i ge0 = _mm_cmpgt_epi32(sub, _mm_set1_epi32(-1));
  __m128i ltsp = _mm_cmplt_epi32(sub, _mm_set1_epi32(0x72000000));
  return _mm_castsi128_ps(_mm_and_si128(ux, _mm_and_si128(ge0, ltsp)));
}

extern "C" ADSP_EXP void cpp_w2_svf16_simd(
    float *__restrict__ st, const float *__restrict__ sc,
    const float *__restrict__ in0, float *__restrict__ out0,
    float gp_in, float kp_in, uint32_t frames) {
  __m128 one = _mm_set1_ps(1.0f), two = _mm_set1_ps(2.0f);
  __m128 vlo = _mm_set1_ps(0.0001f), vhi = _mm_set1_ps(4.0f), vfb = _mm_set1_ps(0.1f);
  for (uint32_t f = 0; f < frames; f++) {
    __m128 v0 = _mm_set1_ps(in0[f]);
    __m128 gpv = _mm_set1_ps(denan32(gp_in, 0.1f));
    __m128 kv = _mm_set1_ps(pmin32(pmax32(denan32(kp_in, 1.0f), 0.05f), 4.0f));
    __m128 sum = _mm_setzero_ps();
    for (uint32_t q = 0; q < 4u; q++) {
      uint32_t i = q * 4u;
      __m128 gv = s_clamp(_mm_mul_ps(gpv, _mm_loadu_ps(sc + i)), vlo, vhi, vfb);
      __m128 ic1 = _mm_loadu_ps(st + i), ic2 = _mm_loadu_ps(st + 16u + i);
      __m128 den = s_mac(gv, _mm_add_ps(gv, kv), one);
      __m128 a1 = _mm_div_ps(one, den), a2 = _mm_mul_ps(gv, a1), a3 = _mm_mul_ps(gv, a2);
      __m128 v3 = _mm_sub_ps(v0, ic2);
      __m128 v1 = s_mac(a1, ic1, _mm_mul_ps(a2, v3));
      __m128 v2 = _mm_add_ps(ic2, s_mac(a2, ic1, _mm_mul_ps(a3, v3)));
      _mm_storeu_ps(st + i, s_safe(_mm_sub_ps(_mm_mul_ps(two, v1), ic1)));
      _mm_storeu_ps(st + 16u + i, s_safe(_mm_sub_ps(_mm_mul_ps(two, v2), ic2)));
      sum = _mm_add_ps(sum, v2);
    }
    alignas(16) float sv[4];
    _mm_store_ps(sv, sum);
    out0[f] = canon32((sv[0] + sv[1]) + (sv[2] + sv[3]));
  }
}

extern "C" ADSP_EXP void cpp_w3_synth64_simd(
    float *__restrict__ st, const float *__restrict__ params,
    float *__restrict__ out0, float *__restrict__ out1, uint32_t frames) {
  __m128 zero = _mm_setzero_ps(), half = _mm_set1_ps(0.5f), one = _mm_set1_ps(1.0f);
  __m128 two = _mm_set1_ps(2.0f), three = _mm_set1_ps(3.0f), four = _mm_set1_ps(4.0f);
  __m128 neg1 = _mm_set1_ps(-1.0f), ph_hi = _mm_set1_ps(0.99999994f);
  __m128 dt_lo = _mm_set1_ps(0.000001f), dt_hi = _mm_set1_ps(0.45f), dt_fb = _mm_set1_ps(0.005f);
  const float norm = 2.0f / 64.0f;
  for (uint32_t f = 0; f < frames; f++) {
    __m128 gv = _mm_set1_ps(clamp32(params[128], 0.0001f, 4.0f, 0.25f));
    __m128 kv = _mm_set1_ps(clamp32(params[129], 0.01f, 4.0f, 0.7f));
    __m128 a1 = _mm_div_ps(one, s_mac(gv, _mm_add_ps(gv, kv), one));
    __m128 a2 = _mm_mul_ps(gv, a1), a3 = _mm_mul_ps(gv, a2);
    __m128 akv = _mm_set1_ps(clamp32(params[130], 0.00001f, 1.0f, 0.01f));
    __m128 dcv = _mm_set1_ps(clamp32(params[131], 0.00001f, 1.0f, 0.002f));
    __m128 suv = _mm_set1_ps(clamp32(params[132], 0.0f, 1.0f, 0.7f));
    __m128 rlv = _mm_set1_ps(clamp32(params[133], 0.00001f, 1.0f, 0.002f));
    float accL = 0.0f, accR = 0.0f;
    for (uint32_t vg = 0; vg < 16u; vg++) {
      uint32_t idx = vg * 4u;
      __m128 ph = s_clamp(_mm_loadu_ps(st + idx), zero, ph_hi, zero);
      __m128 dtv = s_clamp(_mm_loadu_ps(params + idx), dt_lo, dt_hi, dt_fb);
      __m128 gtv = s_clamp(_mm_loadu_ps(params + 64u + idx), zero, one, zero);
      __m128 u1 = _mm_div_ps(ph, dtv);
      __m128 b1 = _mm_sub_ps(_mm_sub_ps(_mm_mul_ps(two, u1), _mm_mul_ps(u1, u1)), one);
      __m128 u2 = _mm_div_ps(_mm_sub_ps(ph, one), dtv);
      __m128 b2 = s_mac(u2, u2, s_mac(two, u2, one));
      __m128 pb = s_sel(b1, s_sel(b2, zero, _mm_cmplt_ps(_mm_sub_ps(one, dtv), ph)), _mm_cmplt_ps(ph, dtv));
      __m128 saw = _mm_sub_ps(s_mac(two, ph, neg1), pb);
      __m128 phn0 = _mm_add_ps(ph, dtv);
      _mm_storeu_ps(st + idx, s_safe(s_sel(phn0, _mm_sub_ps(phn0, one), _mm_cmplt_ps(phn0, one))));
      __m128 i1 = _mm_loadu_ps(st + 64u + idx), i2 = _mm_loadu_ps(st + 128u + idx);
      __m128 v3 = _mm_sub_ps(saw, i2);
      __m128 v1 = s_mac(a1, i1, _mm_mul_ps(a2, v3));
      __m128 v2 = s_mac(a2, i1, s_mac(a3, v3, i2));
      _mm_storeu_ps(st + 64u + idx, s_safe(_mm_sub_ps(_mm_mul_ps(two, v1), i1)));
      _mm_storeu_ps(st + 128u + idx, s_safe(_mm_sub_ps(_mm_mul_ps(two, v2), i2)));
      __m128 ev = s_clamp(_mm_loadu_ps(st + 192u + idx), zero, one, zero);
      __m128 sv = s_clamp(_mm_loadu_ps(st + 256u + idx), zero, four, zero);
      __m128 go = _mm_cmplt_ps(half, gtv);
      __m128 s_on = s_sel(one, s_sel(one, sv, _mm_cmpeq_ps(sv, four)), _mm_cmpeq_ps(sv, zero));
      __m128 s_off = s_sel(zero, four, _mm_cmpeq_ps(sv, zero));
      __m128 s0 = s_sel(s_on, s_off, go);
      __m128 e1 = _mm_add_ps(ev, akv), e2 = _mm_sub_ps(ev, dcv), e4 = _mm_sub_ps(ev, rlv);
      __m128 en = s_safe(s_sel(s_pmin(e1, one),
                    s_sel(s_pmax(e2, suv),
                      s_sel(suv, s_sel(s_pmax(e4, zero), zero, _mm_cmpeq_ps(s0, four)), _mm_cmpeq_ps(s0, three)),
                      _mm_cmpeq_ps(s0, two)),
                    _mm_cmpeq_ps(s0, one)));
      __m128 sn = s_safe(s_sel(s_sel(two, one, _mm_cmple_ps(one, e1)),
                    s_sel(s_sel(three, two, _mm_cmple_ps(e2, suv)),
                      s_sel(s_sel(zero, four, _mm_cmple_ps(e4, zero)), s0, _mm_cmpeq_ps(s0, four)),
                      _mm_cmpeq_ps(s0, two)),
                    _mm_cmpeq_ps(s0, one)));
      _mm_storeu_ps(st + 192u + idx, en);
      _mm_storeu_ps(st + 256u + idx, sn);
      alignas(16) float vo[4];
      _mm_store_ps(vo, _mm_mul_ps(v2, en));
      accL += vo[0] + vo[2];
      accR += vo[1] + vo[3];
    }
    out0[f] = canon32(accL * norm);
    out1[f] = canon32(accR * norm);
  }
}

#else

extern "C" ADSP_EXP void cpp_w2_svf16_simd(
    float *__restrict__ st, const float *__restrict__ sc,
    const float *__restrict__ in0, float *__restrict__ out0,
    float gp_in, float kp_in, uint32_t frames) {
  cpp_w2_svf16_scalar(st, sc, in0, out0, gp_in, kp_in, frames);
}

extern "C" ADSP_EXP void cpp_w3_synth64_simd(
    float *__restrict__ st, const float *__restrict__ params,
    float *__restrict__ out0, float *__restrict__ out1, uint32_t frames) {
  cpp_w3_synth64_scalar(st, params, out0, out1, frames);
}

#endif
