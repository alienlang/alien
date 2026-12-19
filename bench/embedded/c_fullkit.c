/* Matched 1:1 full-kit C baseline for all four examples/wasm_embedded modules.
 * Exports the exact same kit functions per module (dsp_signal: 3, interlock_fsm: 4,
 * crc8_frame: 4, power_budget: 3) for honest apples-to-apples Wasm32 1-page MCU
 * footprint comparison alongside benchmark-only per-kernel builds.
 *
 * Shared input domain vs Alien's 61-bit signed fixnums ([-2^60, 2^60 - 1]):
 * - c_dsp_ema_step: |prev|, |cur| < 2^56 so 7*prev + cur never overflows 61-bit fixnums.
 * - All other 13 functions match bit-for-bit across Alien's full 61-bit fixnum range
 *   with zero signed-overflow UB (wrapping intermediates use uint64_t).
 */
#include <stdint.h>

/* ---- dsp_signal kit (3 exports) ---- */
int64_t c_dsp_ema_step(int64_t prev, int64_t cur) {
  return (int64_t)((uint64_t)prev * 7ULL + (uint64_t)cur) >> 3;
}

int64_t c_dsp_ring_fold(int64_t seed, int64_t count) {
  uint64_t acc = (uint64_t)seed;
  for (int64_t i = 0; i < count; ++i) {
    uint64_t v = ((uint64_t)i * 37ULL + 13ULL) & 1023ULL;
    acc = (acc * 31ULL + v) & 1073741823ULL;
  }
  return (int64_t)acc;
}

int64_t c_dsp_clamp(int64_t v, int64_t lo, int64_t hi) {
  if (v < lo) return lo;
  if (v > hi) return hi;
  return v;
}

/* ---- interlock_fsm kit (4 exports) ---- */
int64_t c_interlock_pack(int64_t ind, int64_t sens, int64_t therm, int64_t flt, int64_t tok) {
  return (ind & 1) | ((sens & 1) << 1) | ((therm & 1) << 2) | ((flt & 1) << 3) | ((tok & 1) << 4);
}

int64_t c_interlock_step(int64_t st, int64_t act) {
  int64_t ind = st & 1;
  int64_t sens = (st >> 1) & 1;
  int64_t therm = (st >> 2) & 1;
  int64_t flt = (st >> 3) & 1;
  int64_t tok = (st >> 4) & 1;
  if (act == 0) return flt ? c_interlock_pack(ind, sens, therm, flt, tok) : c_interlock_pack(1, sens, therm, flt, tok);
  if (act == 1) return c_interlock_pack(0, 0, therm, flt, tok);
  if (act == 2) {
    if (flt || therm || !ind) return c_interlock_pack(ind, 0, therm, flt, tok);
    if (tok) return c_interlock_pack(ind, 1, therm, flt, 0);
    return c_interlock_pack(ind, 0, therm, flt, tok);
  }
  if (act == 3) return (flt || therm || !ind) ? c_interlock_pack(ind, 0, therm, flt, tok) : c_interlock_pack(ind, 1, therm, flt, tok);
  if (act == 4) return c_interlock_pack(ind, 0, therm, flt, tok);
  if (act == 5) return (flt || therm) ? c_interlock_pack(ind, sens, therm, flt, 0) : c_interlock_pack(ind, sens, therm, flt, 1);
  if (act == 6) return c_interlock_pack(ind, 0, 1, flt, 0);
  if (act == 7) return c_interlock_pack(0, 0, therm, 1, 0);
  if (act == 8) return c_interlock_pack(ind, 0, 0, 0, 0);
  return c_interlock_pack(ind, 0, therm, flt, 0);
}

int64_t c_interlock_is_safe(int64_t st) {
  int64_t ind = st & 1;
  int64_t sens = (st >> 1) & 1;
  int64_t therm = (st >> 2) & 1;
  int64_t flt = (st >> 3) & 1;
  return (sens == 0 || (ind == 1 && therm == 0 && flt == 0)) ? 1 : 0;
}

int64_t c_interlock_sweep_two(void) {
  int64_t bad = 0;
  for (int64_t st = 0; st < 32; ++st) {
    if (!c_interlock_is_safe(st)) continue;
    for (int64_t a1 = 0; a1 < 9; ++a1) {
      for (int64_t a2 = 0; a2 < 9; ++a2) {
        int64_t s1 = c_interlock_step(st, a1);
        int64_t s2 = c_interlock_step(s1, a2);
        if (!c_interlock_is_safe(s1) || !c_interlock_is_safe(s2)) ++bad;
      }
    }
  }
  return bad;
}

/* ---- crc8_frame kit (4 exports) ---- */
int64_t c_crc8_byte(int64_t crc, int64_t byte_val) {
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
  int64_t crc = c_crc8_byte(c_crc8_byte(c_crc8_byte(0, b0), b1), b2);
  return b0 | (b1 << 8) | (b2 << 16) | (crc << 24);
}

int64_t c_frame_verify_hdr(int64_t hdr) {
  int64_t b0 = hdr & 255;
  int64_t b1 = (hdr >> 8) & 255;
  int64_t b2 = (hdr >> 16) & 255;
  int64_t got = (hdr >> 24) & 255;
  int64_t want = c_crc8_byte(c_crc8_byte(c_crc8_byte(0, b0), b1), b2);
  return (got == want) ? 1 : 0;
}

int64_t c_replay_window_accept(int64_t high_water, int64_t seen_mask, int64_t seq) {
  if (high_water < 0 || seq < 0) return 0;
  if (seq > high_water) return 1;
  int64_t off = high_water - seq;
  if (off > 31) return 0;
  return (((seen_mask >> off) & 1) == 0) ? 1 : 0;
}

/* ---- power_budget kit (3 exports) ---- */
static inline int64_t c_power_clamp(int64_t v, int64_t lo, int64_t hi) {
  if (v < lo) return lo;
  if (v > hi) return hi;
  return v;
}

int64_t c_power_ewma_step(int64_t prev_mw, int64_t cur_mw) {
  int64_t p = c_power_clamp(prev_mw, 0, 10000);
  int64_t c = c_power_clamp(cur_mw, 0, 10000);
  return (p * 7 + c) >> 3;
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
