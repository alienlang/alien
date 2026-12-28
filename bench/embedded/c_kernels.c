/* Matched C baseline for examples/wasm_embedded/{dsp_signal,interlock_fsm,crc8_frame,power_budget}.aln.
 * Compiled natively with clang -O3 -fno-lto and to Wasm32 with clang --target=wasm32-unknown-unknown -O3/-Oz -nostdlib.
 * Algorithmically 100% identical to the Alien reference modules (verified bit-for-bit by harness.aln and bench_wasm.mjs).
 */
#include <stdint.h>

static inline int64_t pack5(int64_t ind, int64_t sens, int64_t therm, int64_t flt, int64_t tok) {
  return (ind & 1) | ((sens & 1) << 1) | ((therm & 1) << 2) | ((flt & 1) << 3) | ((tok & 1) << 4);
}

int64_t c_dsp_ring_fold(int64_t seed, int64_t count) {
  int64_t acc = seed;
  for (int64_t i = 0; i < count; ++i) {
    int64_t v = (i * 37 + 13) & 1023;
    acc = (acc * 31 + v) & 1073741823;
  }
  return acc;
}

int64_t c_interlock_step(int64_t st, int64_t act) {
  int64_t ind = st & 1;
  int64_t sens = (st >> 1) & 1;
  int64_t therm = (st >> 2) & 1;
  int64_t flt = (st >> 3) & 1;
  int64_t tok = (st >> 4) & 1;
  if (act == 0) return flt ? pack5(ind, sens, therm, flt, tok) : pack5(1, sens, therm, flt, tok);
  if (act == 1) return pack5(0, 0, therm, flt, tok);
  if (act == 2) {
    if (flt || therm || !ind) return pack5(ind, 0, therm, flt, tok);
    if (tok) return pack5(ind, 1, therm, flt, 0);
    return pack5(ind, 0, therm, flt, tok);
  }
  if (act == 3) return (flt || therm || !ind) ? pack5(ind, 0, therm, flt, tok) : pack5(ind, 1, therm, flt, tok);
  if (act == 4) return pack5(ind, 0, therm, flt, tok);
  if (act == 5) return (flt || therm) ? pack5(ind, sens, therm, flt, 0) : pack5(ind, sens, therm, flt, 1);
  if (act == 6) return pack5(ind, 0, 1, flt, 0);
  if (act == 7) return pack5(0, 0, therm, 1, 0);
  if (act == 8) return pack5(ind, 0, 0, 0, 0);
  return pack5(ind, 0, therm, flt, 0);
}

static inline int64_t c_crc8_step(int64_t crc, int64_t byte_val) {
  int64_t c = (crc ^ (byte_val & 255)) & 255;
  for (int i = 0; i < 8; ++i) {
    int64_t sh = (c << 1) & 255;
    c = (c & 128) ? (sh ^ 7) : sh;
  }
  return c;
}

int64_t c_frame_pack_hdr(int64_t msg_type, int64_t seq, int64_t plen) {
  int64_t b0 = msg_type & 255;
  int64_t b1 = seq & 255;
  int64_t b2 = plen & 255;
  int64_t crc = c_crc8_step(c_crc8_step(c_crc8_step(0, b0), b1), b2);
  return b0 | (b1 << 8) | (b2 << 16) | (crc << 24);
}

int64_t c_frame_verify_hdr(int64_t hdr) {
  int64_t b0 = hdr & 255;
  int64_t b1 = (hdr >> 8) & 255;
  int64_t b2 = (hdr >> 16) & 255;
  int64_t got = (hdr >> 24) & 255;
  int64_t want = c_crc8_step(c_crc8_step(c_crc8_step(0, b0), b1), b2);
  return (got == want) ? 1 : 0;
}

int64_t c_power_duty_limit(int64_t temp_c, int64_t peak_mw) {
  int64_t td = (temp_c >= 85) ? 0 : (temp_c <= 55 ? 1000 : (85 - temp_c) * 33);
  int64_t pd = (peak_mw >= 3000) ? 0 : (peak_mw <= 1000 ? 1000 : (3000 - peak_mw) >> 1);
  return (td < pd) ? td : pd;
}

int64_t c_power_budget_admit(int64_t used_mw, int64_t req_mw, int64_t cap_mw) {
  if (used_mw < 0 || req_mw < 0 || cap_mw < 0) return 0;
  if (used_mw > cap_mw) return 0;
  return (req_mw <= (cap_mw - used_mw)) ? 1 : 0;
}
