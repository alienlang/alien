/* bench/alien_os/alienfs_c_ref.c -- C11 -O3 identical-validation baselines for the five AlienFS
 * Typed Alien-S S2 data-plane leaves in bench/alien_os/alienfs_s2_leaves.aln:
 *   1. os_acc_fs_allowed  (scalar os-acc-fs-allowed-core over 43 packed u64 fields)
 *   2. aoslog_frame_verify (AOSLOG1 header + Castagnoli CRC-32C slicing-by-8 + payload bounds)
 *   3. hot_log_append      (128 B u32-le framed append into a bounded ring with quota check)
 *   4. hot_log_read_4k     (4,096 B contiguous range read with bounds + FNV-1a-64 digest)
 *   5. cow_snapshot_pin    (O(1) root-handle pin into a bounded slot table, generation/quota check)
 *
 * Compile: cc -O3 -std=c11 -fno-ipa-cp -fno-ipa-sra -Wall -Wextra -Werror \
 *            bench/alien_os/alienfs_c_ref.c -o /tmp/alienfs_c_ref
 * Usage:
 *   alienfs_c_ref --fixture <8192-byte file> --parity          (probe JSON, exit 4 on self-check failure)
 *   alienfs_c_ref --fixture <8192-byte file> [--only LEAF] [--samples N] [--raw]
 */
#define _POSIX_C_SOURCE 200809L
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#define MAX_ID 4503599627370495LL
#define FIX_LEN 8192
#define WK_LEN 16384
#define OUT_LEN 8192
#define N_ACC 20000
#define N_FRAME 20000
#define N_APPEND 20000
#define N_READ 2000
#define N_SNAP 20000

#if defined(__GNUC__) && !defined(__clang__)
#define NOIPA __attribute__((noinline, noipa))
#else
#define NOIPA __attribute__((noinline))
#endif

static volatile uint64_t g_sink = 0;

static inline int64_t keep_i64(int64_t v) {
  __asm__ volatile("" : "+r"(v) : : "memory");
  return v;
}

static uint64_t now_ns(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (uint64_t)ts.tv_sec * 1000000000ULL + (uint64_t)ts.tv_nsec;
}

static int cmp_f64(const void *a, const void *b) {
  double x = *(const double *)a, y = *(const double *)b;
  return (x > y) - (x < y);
}

static inline int64_t ld64(const uint8_t *p) {
  uint64_t v;
  memcpy(&v, p, 8);
  return (int64_t)v;
}

static inline int64_t ld32(const uint8_t *p) {
  uint32_t v;
  memcpy(&v, p, 4);
  return (int64_t)v;
}

static inline int64_t ld16(const uint8_t *p) {
  uint16_t v;
  memcpy(&v, p, 2);
  return (int64_t)v;
}

static inline void st64(uint8_t *p, int64_t v) {
  uint64_t u = (uint64_t)v;
  memcpy(p, &u, 8);
}

static inline void st32(uint8_t *p, int64_t v) {
  uint32_t u = (uint32_t)v;
  memcpy(p, &u, 4);
}

/* -------------------------------------------------------------------------
 * 1. Scalar Proven Access check (exact mirror of os-acc-fs-allowed-core)
 * ------------------------------------------------------------------------- */

static inline int idp(int64_t x) { return x >= 1 && x <= MAX_ID; }
static inline int natp(int64_t x) { return x >= 0 && x <= MAX_ID; }
static inline int inr(int64_t x, int64_t lo, int64_t hi) { return x >= lo && x <= hi; }

NOIPA
static int64_t os_acc_fs_allowed_c(const uint8_t *f, int64_t flen) {
  if (flen < 344) return -1;
  int64_t caller = ld64(f + 48);
  /* Root 8 lifecycle */
  if (ld64(f + 0) != 1 || ld64(f + 8) != 0 || ld64(f + 16) != 1) return 0;
  if (!idp(ld64(f + 24)) || ld64(f + 24) != ld64(f + 32)) return 0;
  if (!idp(ld64(f + 40)) || ld64(f + 40) != caller) return 0;
  if (!idp(ld64(f + 56)) || ld64(f + 56) != ld64(f + 64)) return 0;
  if (!idp(ld64(f + 72)) || ld64(f + 72) != ld64(f + 80)) return 0;
  if (!idp(ld64(f + 88)) || ld64(f + 88) != ld64(f + 96)) return 0;
  /* Root 6 lease */
  int64_t now_ms = ld64(f + 328), lease = ld64(f + 336);
  if (!natp(now_ms) || !natp(lease)) return 0;
  if (lease != 0 && (now_ms < 1 || now_ms > lease)) return 0;
  /* Shared object checks */
  int64_t cap_space = ld64(f + 104), target_space = ld64(f + 112);
  int64_t cap_obj_id = ld64(f + 120), target_obj_id = ld64(f + 128);
  int64_t grantor = ld64(f + 136), cap_pol = ld64(f + 144), obj_pol = ld64(f + 152);
  int64_t cap_ops = ld64(f + 160), cap_types = ld64(f + 168), cap_sinks = ld64(f + 176);
  int64_t cap_flags = ld64(f + 184), cap_max_cls = ld64(f + 192), conf = ld64(f + 200);
  int64_t sealed = ld64(f + 208), owner = ld64(f + 296), scope_ok = ld64(f + 312);
  int64_t scoped = cap_flags & 2;
  if (!idp(cap_space) || cap_space != target_space) return 0;
  if (!idp(grantor) || !idp(cap_pol) || !idp(obj_pol) || !idp(owner)) return 0;
  if (!inr(cap_types, 1, 4095) || !inr(cap_flags, 0, 7) || !inr(cap_max_cls, 0, 3) ||
      !inr(conf, 0, 3) || conf > cap_max_cls || !inr(sealed, 0, 1) || scope_ok != 1)
    return 0;
  if (scoped == 2 && (cap_obj_id != target_obj_id || cap_pol != obj_pol)) return 0;
  if (scoped != 2 && cap_obj_id != 0) return 0;
  if (conf == 3 && caller != owner) return 0;
  if (conf == 2 && caller != owner && (scoped != 2 || grantor != owner || cap_pol != obj_pol))
    return 0;
  /* Storage target */
  int64_t obj_type = ld64(f + 304), req = ld64(f + 320);
  int space_ok = target_obj_id == 0 && cap_flags == 0 && obj_type == 0 &&
                 (req == 2 || req == 8 || req == 16);
  if (!space_ok &&
      (req == 16 || !idp(target_obj_id) || !inr(obj_type, 1, 2048) ||
       (obj_type & (obj_type - 1)) != 0 || (cap_types & obj_type) != obj_type))
    return 0;
  /* Per-operation storage rules */
  int64_t old_sinks = ld64(f + 232), new_sinks = ld64(f + 240), ceil = ld64(f + 288);
  int64_t new_cls = ld64(f + 216), min_cls = ld64(f + 264), new_sealed = ld64(f + 224);
  int64_t old_foreign = ld64(f + 248), new_foreign = ld64(f + 256);
  int64_t hwm = ld64(f + 272), fhwm = ld64(f + 280);
  if (!inr(req, 1, 32) || (req & (req - 1)) != 0 || !inr(cap_ops, 0, 63) ||
      (cap_ops & req) != req)
    return 0;
  if (!inr(cap_sinks, 0, 63) || !inr(old_sinks, 0, 63) || !inr(new_sinks, 0, 63) ||
      !inr(ceil, 0, 63))
    return 0;
  if (!inr(new_cls, 0, 3) || !inr(min_cls, 0, 3) || !inr(new_sealed, 0, 1) ||
      !inr(old_foreign, 0, 1) || !inr(new_foreign, 0, 1) || !inr(hwm, 0, 4) || !inr(fhwm, 0, 4))
    return 0;
  if (conf == 2 && caller != owner && req != 1) return 0;
  if ((req == 1 || req == 32) && ((cap_sinks & 1) != 1 || (old_sinks & 1) != 1)) return 0;
  if ((req == 2 || req == 4 || req == 8) && (sealed != 0 || new_sealed != 0)) return 0;
  if ((req == 2 || req == 4) &&
      (new_cls < hwm || new_cls < min_cls || new_cls > cap_max_cls ||
       (new_sinks & (old_sinks & ceil)) != new_sinks || (fhwm >= 2 && new_foreign != 1)))
    return 0;
  if (req == 2 && (new_cls < conf || (old_foreign != 0 && new_foreign != 1) ||
                   (new_cls >= 2 && caller != owner)))
    return 0;
  if (req == 4 && ((cap_flags & 2) != 0 || caller != owner || conf != new_cls || old_foreign != 0))
    return 0;
  if (req == 8 && hwm >= 2 && conf < hwm) return 0;
  return 1;
}

/* -------------------------------------------------------------------------
 * 2. CRC-32C slicing-by-8 and AOSLOG1 frame verification (os-fs-decode-record)
 * ------------------------------------------------------------------------- */

static void crc32c_tbl_init_c(uint32_t tbl[8][256]) {
  for (uint32_t i = 0; i < 256; i++) {
    uint32_t c = i;
    for (int k = 0; k < 8; k++) c = (c & 1U) ? ((c >> 1) ^ 0x82F63B78U) : (c >> 1);
    tbl[0][i] = c;
  }
  for (int t = 1; t < 8; t++)
    for (int i = 0; i < 256; i++) tbl[t][i] = (tbl[t - 1][i] >> 8) ^ tbl[0][tbl[t - 1][i] & 255U];
}

static int64_t crc32c_c(const uint32_t tbl[8][256], const uint8_t *buf, int64_t blen, int64_t off,
                        int64_t n) {
  if (off < 0 || n < 0 || off > blen || n > blen - off) return -1;
  uint32_t crc = 0xFFFFFFFFU;
  int64_t p = off, end = off + n;
  while (p + 8 <= end) {
    uint64_t w = (uint64_t)ld64(buf + p);
    uint32_t x = crc ^ (uint32_t)w;
    uint32_t hi = (uint32_t)(w >> 32);
    crc = tbl[7][x & 255U] ^ tbl[6][(x >> 8) & 255U] ^ tbl[5][(x >> 16) & 255U] ^ tbl[4][x >> 24] ^
          tbl[3][hi & 255U] ^ tbl[2][(hi >> 8) & 255U] ^ tbl[1][(hi >> 16) & 255U] ^ tbl[0][hi >> 24];
    p += 8;
  }
  while (p < end) {
    crc = (crc >> 8) ^ tbl[0][(crc ^ buf[p]) & 255U];
    p++;
  }
  return (int64_t)(crc ^ 0xFFFFFFFFU);
}

NOIPA
static int64_t aoslog_frame_verify_c(const uint8_t *buf, int64_t blen, const uint32_t tbl[8][256],
                                     int64_t off, int64_t max_pl) {
  if (blen < 32 || off < 0 || off > blen - 32 || max_pl < 0) return -1;
  if (ld32(buf + off) != 0x4C534F41LL) return -1;
  if (buf[off + 4] != 1) return -1;
  int64_t rt = buf[off + 5];
  int64_t fl = ld16(buf + off + 6);
  uint64_t seq = (uint64_t)ld64(buf + off + 8);
  uint64_t sid = (uint64_t)ld64(buf + off + 16);
  int64_t plen = ld32(buf + off + 24);
  if (rt > 6 || fl > 3 || (seq >> 52) != 0 || (sid >> 52) != 0 || plen > max_pl ||
      plen > blen - off - 32)
    return -1;
  int64_t pl_end = off + 28 + plen;
  if (crc32c_c(tbl, buf, blen, off, 28 + plen) != ld32(buf + pl_end)) return -1;
  if (rt == 0) {
    if (fl != 0 || seq != 0 || sid != 0) return -1;
    for (int64_t p = off + 28; p < pl_end; p++)
      if (buf[p] != 0) return -1;
  }
  if (rt != 4 && (fl & 2) == 2) return -1;
  if (rt == 4 && (sid != 0 || (fl & 1) == 1)) return -1;
  return pl_end + 4;
}

/* -------------------------------------------------------------------------
 * 3. Hot log append and 4,096 B range read over a bounded ring segment
 * ------------------------------------------------------------------------- */

NOIPA
static int64_t hot_log_append_c(uint8_t *ring, int64_t rlen, const uint8_t *src, int64_t slen,
                                int64_t eoff, int64_t elen) {
  if (rlen < 64) return -1;
  int64_t used = ld64(ring + 0), cap = ld64(ring + 8), base = ld64(ring + 16);
  int64_t maxb = ld64(ring + 24), seq = ld64(ring + 32);
  if (cap < 8 || cap > rlen - 64 || (cap & (cap - 1)) != 0 || used < 0 || used > cap ||
      !natp(base) || !natp(maxb) || seq < 0 || seq >= MAX_ID)
    return -1;
  if (eoff < 0 || elen <= 0 || eoff > slen || elen > slen - eoff || elen > cap - 4) return -1;
  int64_t nused = used + 4 + elen;
  if (nused > cap) return -2;
  if (base + ((nused + (cap - 1)) & -cap) > maxb) return -3;
  st32(ring + 64 + used, elen);
  int64_t q = 68 + used, p = eoff, pend = eoff + elen;
  while (p + 8 <= pend) {
    memcpy(ring + q, src + p, 8);
    p += 8;
    q += 8;
  }
  while (p < pend) ring[q++] = src[p++];
  st64(ring + 0, nused);
  st64(ring + 32, seq + 1);
  return base + nused;
}

NOIPA
static int64_t hot_log_read_4k_c(const uint8_t *ring, int64_t rlen, uint8_t *out, int64_t olen,
                                 int64_t start, int64_t maxn) {
  if (rlen < 64 || olen < 8) return -1;
  int64_t used = ld64(ring + 0), cap = ld64(ring + 8);
  if (cap < 8 || cap > rlen - 64 || used < 0 || used > cap) return -1;
  if (start < 0 || maxn < 0 || maxn > cap || maxn > olen - 8) return -1;
  int64_t avail = start < used ? used - start : 0;
  int64_t n = maxn < avail ? maxn : avail;
  uint64_t h = 0xCBF29CE484222325ULL;
  int64_t p = 64 + (start < used ? start : used), pend = p + n, q = 8;
  while (p + 8 <= pend) {
    uint64_t w;
    memcpy(&w, ring + p, 8);
    memcpy(out + q, &w, 8);
    h = (h ^ w) * 1099511628211ULL;
    p += 8;
    q += 8;
  }
  while (p < pend) {
    uint8_t b = ring[p++];
    out[q++] = b;
    h = (h ^ b) * 1099511628211ULL;
  }
  memcpy(out, &h, 8);
  return n;
}

/* -------------------------------------------------------------------------
 * 4. O(1) CoW snapshot root-handle pin
 * ------------------------------------------------------------------------- */

NOIPA
static int64_t cow_snapshot_pin_c(uint8_t *tbl, int64_t tlen, const uint8_t *src, int64_t slen,
                                  int64_t roff, int64_t gen) {
  if (tlen < 64) return -1;
  int64_t cnt = ld64(tbl + 0), maxs = ld64(tbl + 8), cur = ld64(tbl + 16), nid = ld64(tbl + 24);
  if (maxs < 1 || maxs > ((tlen - 64) >> 6) || cnt < 0 || cnt > maxs || nid < 1 || nid >= MAX_ID ||
      !idp(cur))
    return -1;
  if (roff < 0 || roff > slen || 32 > slen - roff) return -1;
  int64_t r0 = ld64(src + roff), r1 = ld64(src + roff + 8);
  int64_t r2 = ld64(src + roff + 16), r3 = ld64(src + roff + 24);
  if ((r0 | r1 | r2 | r3) == 0) return -1;
  if (gen != cur) return -2;
  if (cnt >= maxs) return -3;
  uint8_t *s = tbl + 64 + (cnt << 6);
  st64(s, nid);
  st64(s + 8, gen);
  st64(s + 16, r0);
  st64(s + 24, r1);
  st64(s + 32, r2);
  st64(s + 40, r3);
  st64(s + 48, 1);
  st64(s + 56, 0);
  st64(tbl + 0, cnt + 1);
  st64(tbl + 24, nid + 1);
  return nid;
}

/* -------------------------------------------------------------------------
 * 5. Benchmark batches (identical to the S2 *_bench leaves in alienfs_bench.aln)
 * ------------------------------------------------------------------------- */

static uint8_t g_in[FIX_LEN];
static uint8_t g_wk[WK_LEN];
static uint8_t g_out[OUT_LEN];
static uint32_t g_tbl[8][256];

static void append_hdr(uint8_t *ring, int64_t base) {
  memset(ring, 0, 64);
  st64(ring + 8, 4096);
  st64(ring + 16, base);
  st64(ring + 24, 1048576);
}

static void snap_hdr(uint8_t *tbl) {
  memset(tbl, 0, 64);
  st64(tbl + 8, 16);
  st64(tbl + 16, 5);
  st64(tbl + 24, 1);
}

static int64_t acc_bench(uint8_t *in, int64_t n) {
  int64_t acc = 0;
  for (int64_t k = 0; k < n; k++) {
    st64(in + 128, 1 + (k & 15));
    st64(in + 328, 100 + k);
    acc += os_acc_fs_allowed_c(in, FIX_LEN);
  }
  st64(in + 128, 1);
  st64(in + 328, 100);
  return acc;
}

static int64_t frame_bench(const uint8_t *in, int64_t n) {
  int64_t acc = 0;
  for (int64_t k = 0; k < n; k++) acc += aoslog_frame_verify_c(in, FIX_LEN, g_tbl, keep_i64(512), 4096);
  return acc;
}

static int64_t append_bench(uint8_t *ring, const uint8_t *in, int64_t n) {
  int64_t acc = 0, j = 0;
  append_hdr(ring, 8192);
  for (int64_t k = 0; k < n; k++) {
    if (j == 20) {
      st64(ring + 0, 0);
      j = 0;
    }
    int64_t r = hot_log_append_c(ring, WK_LEN, in, FIX_LEN, 1024, keep_i64(128));
    if (r < 0) return -1;
    acc += r;
    j++;
  }
  return acc;
}

static int64_t read_init(uint8_t *ring, const uint8_t *in) {
  append_hdr(ring, 0);
  for (int i = 0; i < 32; i++)
    if (hot_log_append_c(ring, WK_LEN, in, FIX_LEN, 1152, 124) < 0) return -1;
  return memcmp(ring + 64, in + 4096, 4096) == 0 && ld64(ring) == 4096 ? 0 : -1;
}

static int64_t read_bench(const uint8_t *ring, uint8_t *out, int64_t n) {
  int64_t acc = 0;
  for (int64_t k = 0; k < n; k++) {
    int64_t r = hot_log_read_4k_c(ring, WK_LEN, out, OUT_LEN, keep_i64(0), 4096);
    if (r < 0) return -1;
    acc += r + (ld64(out) & 0xFFFFFFFFLL);
  }
  return acc;
}

static int64_t snap_bench(uint8_t *tbl, const uint8_t *in, int64_t n) {
  int64_t acc = 0;
  snap_hdr(tbl);
  for (int64_t k = 0; k < n; k++) {
    if (ld64(tbl) == 16) st64(tbl, 0);
    int64_t r = cow_snapshot_pin_c(tbl, WK_LEN, in, FIX_LEN, keep_i64(2048), 5);
    if (r < 0) return -1;
    acc += r;
  }
  return acc;
}

/* -------------------------------------------------------------------------
 * 6. Parity and negative security probes
 * ------------------------------------------------------------------------- */

static int64_t acc_probe(int idx, int64_t val) {
  int64_t old = ld64(g_in + idx * 8);
  st64(g_in + idx * 8, val);
  int64_t r = os_acc_fs_allowed_c(g_in, FIX_LEN);
  st64(g_in + idx * 8, old);
  return r;
}

static int64_t frame_probe_byte(int64_t pos, int val, int64_t off, int64_t max_pl) {
  uint8_t old = g_in[pos];
  g_in[pos] = (uint8_t)val;
  int64_t r = aoslog_frame_verify_c(g_in, FIX_LEN, g_tbl, off, max_pl);
  g_in[pos] = old;
  return r;
}

static int64_t append_probe(int hdr_off, int64_t hdr_val, int64_t eoff, int64_t elen) {
  append_hdr(g_wk, 8192);
  if (hdr_off >= 0) st64(g_wk + hdr_off, hdr_val);
  return hot_log_append_c(g_wk, WK_LEN, g_in, FIX_LEN, eoff, elen);
}

static int64_t read_probe(int64_t used, int64_t start, int64_t maxn) {
  int64_t old = ld64(g_wk);
  st64(g_wk, used);
  int64_t r = hot_log_read_4k_c(g_wk, WK_LEN, g_out, OUT_LEN, start, maxn);
  st64(g_wk, old);
  return r;
}

static int64_t snap_probe(int hdr_off, int64_t hdr_val, int64_t roff, int64_t gen) {
  snap_hdr(g_wk);
  if (hdr_off >= 0) st64(g_wk + hdr_off, hdr_val);
  return cow_snapshot_pin_c(g_wk, WK_LEN, g_in, FIX_LEN, roff, gen);
}

static int run_parity(void) {
  int64_t acc_ok = os_acc_fs_allowed_c(g_in, FIX_LEN);
  int64_t acc_denied_cap = acc_probe(0, 0);
  int64_t acc_bad_class = acc_probe(25, 4);
  int64_t acc_bad_sink = acc_probe(29, 62);
  int64_t acc_lease_expired = acc_probe(42, 50);
  int64_t acc_boot_mismatch = acc_probe(4, 8);
  int64_t acc_scoped_mismatch = acc_probe(23, 2);
  int64_t acc_write_ok = acc_probe(40, 2);
  int64_t acc_short = os_acc_fs_allowed_c(g_in, 343);
  int64_t acc_batch = acc_bench(g_in, N_ACC);

  int64_t fr_ok = aoslog_frame_verify_c(g_in, FIX_LEN, g_tbl, 512, 4096);
  int64_t fr_pad_ok = aoslog_frame_verify_c(g_in, FIX_LEN, g_tbl, 768, 4096);
  int64_t fr_bad_magic = frame_probe_byte(512, g_in[512] ^ 1, 512, 4096);
  int64_t fr_bad_crc = frame_probe_byte(545, g_in[545] ^ 1, 512, 4096);
  int64_t fr_bad_ver = frame_probe_byte(516, 2, 512, 4096);
  int64_t fr_bad_type = frame_probe_byte(517, 7, 512, 4096);
  int64_t fr_bad_fl_hi = frame_probe_byte(519, 0x80, 512, 4096);
  int64_t fr_seq_52 = frame_probe_byte(527, 1, 512, 4096);
  int64_t fr_pad_dirty = frame_probe_byte(800, 1, 768, 4096);
  int64_t fr_plen_trunc = frame_probe_byte(537, 31, 512, 1048576);
  int64_t fr_oob_off = aoslog_frame_verify_c(g_in, FIX_LEN, g_tbl, FIX_LEN - 31, 4096);
  int64_t fr_neg_off = aoslog_frame_verify_c(g_in, FIX_LEN, g_tbl, -1, 4096);
  int64_t fr_plen_quota = aoslog_frame_verify_c(g_in, FIX_LEN, g_tbl, 512, 127);
  int64_t crc_check = crc32c_c(g_tbl, g_in, FIX_LEN, 2112, 9);
  int64_t fr_batch = frame_bench(g_in, N_FRAME);

  append_hdr(g_wk, 8192);
  int64_t ap_ok = hot_log_append_c(g_wk, WK_LEN, g_in, FIX_LEN, 1024, 128);
  int64_t ap_data_ok = (ld32(g_wk + 64) == 128 && memcmp(g_wk + 68, g_in + 1024, 128) == 0 &&
                        ld64(g_wk) == 132 && ld64(g_wk + 32) == 1) ? 1 : 0;
  append_hdr(g_wk, 8192);
  int64_t ap_260_ok = hot_log_append_c(g_wk, WK_LEN, g_in, FIX_LEN, 1024, 260);
  int64_t ap_260_data_ok = (ld32(g_wk + 64) == 260 && memcmp(g_wk + 68, g_in + 1024, 260) == 0 &&
                            ld64(g_wk) == 264 && ld64(g_wk + 32) == 1) ? 1 : 0;
  int64_t ap_quota = append_probe(24, 12287, 1024, 128);
  int64_t ap_full = append_probe(0, 4000, 1024, 128);
  int64_t ap_big = append_probe(-1, 0, 1024, 4093);
  int64_t ap_zero = append_probe(-1, 0, 1024, 0);
  int64_t ap_min_elen = append_probe(-1, 0, 1024, INT64_MIN);
  int64_t ap_src_oob = append_probe(-1, 0, 8100, 128);
  int64_t ap_neg_eoff = append_probe(-1, 0, -1, 128);
  int64_t ap_bad_used = append_probe(0, 4097, 1024, 128);
  int64_t ap_bad_cap = append_probe(8, 3000, 1024, 128);
  int64_t ap_cap_big = append_probe(8, 1048576, 1024, 128);
  int64_t ap_batch = append_bench(g_wk, g_in, N_APPEND);

  int64_t rd_init = read_init(g_wk, g_in);
  int64_t rd_ok = hot_log_read_4k_c(g_wk, WK_LEN, g_out, OUT_LEN, 0, 4096);
  int64_t rd_dig = ld64(g_out) & 0xFFFFFFFFLL;
  int64_t rd_copy_ok = memcmp(g_out + 8, g_in + 4096, 4096) == 0 ? 1 : 0;
  int64_t rd_tail = hot_log_read_4k_c(g_wk, WK_LEN, g_out, OUT_LEN, 4000, 4096);
  int64_t rd_tail_dig = ld64(g_out) & 0xFFFFFFFFLL;
  int64_t rd_end = hot_log_read_4k_c(g_wk, WK_LEN, g_out, OUT_LEN, 4096, 4096);
  int64_t rd_past = hot_log_read_4k_c(g_wk, WK_LEN, g_out, OUT_LEN, 5000, 16);
  int64_t rd_neg = hot_log_read_4k_c(g_wk, WK_LEN, g_out, OUT_LEN, -1, 16);
  int64_t rd_max_big = hot_log_read_4k_c(g_wk, WK_LEN, g_out, OUT_LEN, 0, 4097);
  int64_t rd_max_neg = hot_log_read_4k_c(g_wk, WK_LEN, g_out, OUT_LEN, 0, -1);
  int64_t rd_bad_used = read_probe(4097, 0, 16);
  int64_t rd_batch = read_bench(g_wk, g_out, N_READ);

  int64_t sn_ok = snap_probe(-1, 0, 2048, 5);
  int64_t sn_slot_ok = (ld64(g_wk + 64) == 1 && ld64(g_wk + 72) == 5 &&
                        memcmp(g_wk + 80, g_in + 2048, 32) == 0 && ld64(g_wk + 112) == 1 &&
                        ld64(g_wk) == 1 && ld64(g_wk + 24) == 2) ? 1 : 0;
  int64_t sn_stale = snap_probe(-1, 0, 2048, 4);
  int64_t sn_gen0 = snap_probe(-1, 0, 2048, 0);
  int64_t sn_quota = snap_probe(0, 16, 2048, 5);
  int64_t sn_zero_root = snap_probe(-1, 0, 2560, 5);
  int64_t sn_oob = snap_probe(-1, 0, FIX_LEN - 31, 5);
  int64_t sn_bad_max = snap_probe(8, 256, 2048, 5);
  int64_t sn_nid_max = snap_probe(24, MAX_ID, 2048, 5);
  int64_t sn_batch = snap_bench(g_wk, g_in, N_SNAP);

  printf("{\"iters\":{\"acc\":%d,\"frame\":%d,\"append\":%d,\"read\":%d,\"snap\":%d},"
         "\"acc_ok\":%lld,\"acc_denied_cap\":%lld,\"acc_bad_class\":%lld,\"acc_bad_sink\":%lld,"
         "\"acc_lease_expired\":%lld,\"acc_boot_mismatch\":%lld,\"acc_scoped_mismatch\":%lld,"
         "\"acc_write_ok\":%lld,\"acc_short\":%lld,\"acc_batch\":%lld,"
         "\"fr_ok\":%lld,\"fr_pad_ok\":%lld,\"fr_bad_magic\":%lld,\"fr_bad_crc\":%lld,"
         "\"fr_bad_ver\":%lld,\"fr_bad_type\":%lld,\"fr_bad_fl_hi\":%lld,\"fr_seq_52\":%lld,\"fr_pad_dirty\":%lld,"
         "\"fr_plen_trunc\":%lld,\"fr_oob_off\":%lld,\"fr_neg_off\":%lld,\"fr_plen_quota\":%lld,"
         "\"crc_check\":%lld,\"fr_batch\":%lld,"
         "\"ap_ok\":%lld,\"ap_data_ok\":%lld,\"ap_260_ok\":%lld,\"ap_260_data_ok\":%lld,\"ap_quota\":%lld,\"ap_full\":%lld,\"ap_big\":%lld,"
         "\"ap_zero\":%lld,\"ap_min_elen\":%lld,\"ap_src_oob\":%lld,\"ap_neg_eoff\":%lld,\"ap_bad_used\":%lld,"
         "\"ap_bad_cap\":%lld,\"ap_cap_big\":%lld,\"ap_batch\":%lld,"
         "\"rd_init\":%lld,\"rd_ok\":%lld,\"rd_dig\":%lld,\"rd_copy_ok\":%lld,\"rd_tail\":%lld,"
         "\"rd_tail_dig\":%lld,\"rd_end\":%lld,\"rd_past\":%lld,\"rd_neg\":%lld,\"rd_max_big\":%lld,"
         "\"rd_max_neg\":%lld,\"rd_bad_used\":%lld,\"rd_batch\":%lld,"
         "\"sn_ok\":%lld,\"sn_slot_ok\":%lld,\"sn_stale\":%lld,\"sn_gen0\":%lld,\"sn_quota\":%lld,"
         "\"sn_zero_root\":%lld,\"sn_oob\":%lld,\"sn_bad_max\":%lld,\"sn_nid_max\":%lld,"
         "\"sn_batch\":%lld}\n",
         N_ACC, N_FRAME, N_APPEND, N_READ, N_SNAP,
         (long long)acc_ok, (long long)acc_denied_cap, (long long)acc_bad_class,
         (long long)acc_bad_sink, (long long)acc_lease_expired, (long long)acc_boot_mismatch,
         (long long)acc_scoped_mismatch, (long long)acc_write_ok, (long long)acc_short,
         (long long)acc_batch,
         (long long)fr_ok, (long long)fr_pad_ok, (long long)fr_bad_magic, (long long)fr_bad_crc,
         (long long)fr_bad_ver, (long long)fr_bad_type, (long long)fr_bad_fl_hi, (long long)fr_seq_52,
         (long long)fr_pad_dirty, (long long)fr_plen_trunc, (long long)fr_oob_off,
         (long long)fr_neg_off, (long long)fr_plen_quota, (long long)crc_check,
         (long long)fr_batch,
         (long long)ap_ok, (long long)ap_data_ok, (long long)ap_260_ok, (long long)ap_260_data_ok, (long long)ap_quota, (long long)ap_full,
         (long long)ap_big, (long long)ap_zero, (long long)ap_min_elen, (long long)ap_src_oob, (long long)ap_neg_eoff,
         (long long)ap_bad_used, (long long)ap_bad_cap, (long long)ap_cap_big,
         (long long)ap_batch,
         (long long)rd_init, (long long)rd_ok, (long long)rd_dig, (long long)rd_copy_ok,
         (long long)rd_tail, (long long)rd_tail_dig, (long long)rd_end, (long long)rd_past,
         (long long)rd_neg, (long long)rd_max_big, (long long)rd_max_neg,
         (long long)rd_bad_used, (long long)rd_batch,
         (long long)sn_ok, (long long)sn_slot_ok, (long long)sn_stale, (long long)sn_gen0,
         (long long)sn_quota, (long long)sn_zero_root, (long long)sn_oob, (long long)sn_bad_max,
         (long long)sn_nid_max, (long long)sn_batch);
  return 0;
}

/* -------------------------------------------------------------------------
 * 7. Timed samples (ns per op) with batch digest verification outside timing
 * ------------------------------------------------------------------------- */

#define N_LEAVES 5
static const char *const leaf_names[N_LEAVES] = {"os_acc_fs_allowed", "aoslog_frame_verify",
                                                 "hot_log_append", "hot_log_read_4k",
                                                 "cow_snapshot_pin"};
static const int leaf_iters[N_LEAVES] = {N_ACC, N_FRAME, N_APPEND, N_READ, N_SNAP};

static int64_t leaf_batch(int a) {
  switch (a) {
    case 0: return acc_bench(g_in, N_ACC);
    case 1: return frame_bench(g_in, N_FRAME);
    case 2: return append_bench(g_wk, g_in, N_APPEND);
    case 3: return read_bench(g_wk, g_out, N_READ);
    default: return snap_bench(g_wk, g_in, N_SNAP);
  }
}

/* Time leaves (all, or just `only`): one untimed warm-up batch, then `samples` timed batches each. */
static int run_bench(int samples, int raw, int only) {
  double s[64];
  int first = 1;
  printf("{");
  for (int a = 0; a < N_LEAVES; a++) {
    if (only >= 0 && a != only) continue;
    if (a == 3 && read_init(g_wk, g_in) != 0) return 4;
    int64_t want = leaf_batch(a);
    if (want <= 0 || (a == 0 && want != N_ACC)) return 4;
    for (int i = 0; i < samples; i++) {
      uint64_t t0 = now_ns();
      int64_t r = leaf_batch(a);
      s[i] = (double)(now_ns() - t0) / leaf_iters[a];
      if (r != want) return 4;
      g_sink ^= (uint64_t)r;
    }
    printf("%s\"%s\":", first ? "" : ",", leaf_names[a]);
    first = 0;
    if (raw) {
      for (int i = 0; i < samples; i++) printf("%s%.6f", i ? "," : "[", s[i]);
      printf("]");
    } else {
      qsort(s, (size_t)samples, sizeof(double), cmp_f64);
      printf("{\"p50\":%.2f,\"p99\":%.2f}", s[((samples - 1) * 50) / 100],
             s[((samples - 1) * 99) / 100]);
    }
  }
  printf("}\n");
  return 0;
}

int main(int argc, char **argv) {
  const char *fix = NULL;
  int parity = 0, raw = 0, samples = 20, only = -1;
  for (int i = 1; i < argc; i++) {
    if (strcmp(argv[i], "--fixture") == 0 && i + 1 < argc) fix = argv[++i];
    else if (strcmp(argv[i], "--parity") == 0) parity = 1;
    else if (strcmp(argv[i], "--raw") == 0) raw = 1;
    else if (strcmp(argv[i], "--samples") == 0 && i + 1 < argc) samples = atoi(argv[++i]);
    else if (strcmp(argv[i], "--only") == 0) {
      const char *leaf = i + 1 < argc ? argv[++i] : "";
      for (only = N_LEAVES - 1; only >= 0 && strcmp(leaf, leaf_names[only]) != 0; only--) {}
      if (only < 0) {
        fprintf(stderr, "unknown leaf: %s\n", leaf);
        return 2;
      }
    }
  }
  if (samples < 1) samples = 1;
  if (samples > 64) samples = 64;
  if (!fix) {
    fprintf(stderr, "usage: %s --fixture <path> [--parity] [--only LEAF] [--samples N] [--raw]\n", argv[0]);
    return 2;
  }
  FILE *f = fopen(fix, "rb");
  if (!f) return 3;
  size_t got = fread(g_in, 1, FIX_LEN, f);
  int extra = fgetc(f);
  fclose(f);
  if (got != FIX_LEN || extra != EOF) {
    fprintf(stderr, "fixture must be exactly %d bytes\n", FIX_LEN);
    return 3;
  }
  crc32c_tbl_init_c(g_tbl);
  return parity ? run_parity() : run_bench(samples, raw, only);
}
