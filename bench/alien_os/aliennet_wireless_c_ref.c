/*
 * bench/alien_os/aliennet_wireless_c_ref.c -- Wire-compatible C11 (-O3) baseline
 * for AlienOS Wireless Networking v3 Section 8.2 benchmarks.
 *
 * Implements the exact same 6 decision kernel roots (accept & reject, 100k ops)
 * and 6 pure sans-I/O wireless codecs (10k ops) with full validation (no shortcuts).
 */
#define _POSIX_C_SOURCE 200809L
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#define WL_U32_MAX 4294967295LL

static uint64_t now_ns(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (uint64_t)ts.tv_sec * 1000000000ULL + (uint64_t)ts.tv_nsec;
}

static int cmp_dbl(const void *a, const void *b) {
  double x = *(const double *)a, y = *(const double *)b;
  return (x > y) - (x < y);
}

static double pct(const double *sorted, int n, int p) {
  int idx = (n * p) / 100;
  if (idx < 0) idx = 0;
  if (idx >= n) idx = n - 1;
  return sorted[idx];
}

/* --- 1. Six Decision Kernel Roots (noinline to preserve call boundary) --- */

__attribute__((noinline))
static int os_wl_wifi_auth_ok(int64_t auth_mode, int64_t akm, int64_t sae_h2e_only,
                              int64_t sae_status, int64_t mfpc, int64_t mfpr,
                              int64_t pairwise, int64_t group, int64_t mgmt,
                              int64_t trans_mode, int64_t qual_ext, int64_t entropy_ok,
                              int64_t rfkill, int64_t quarantined) {
  if (rfkill != 0 || quarantined != 0 || qual_ext != 1 || entropy_ok != 1) return 0;
  if (mfpc != 1 || mfpr != 1 || pairwise != 4 || group != 4 || mgmt != 6) return 0;
  if (trans_mode != 0) return 0;
  if (auth_mode == 1) return (akm == 8 && sae_h2e_only == 1 && sae_status == 126);
  if (auth_mode == 2) return (akm == 18 && sae_h2e_only == 0 && sae_status == 0);
  return 0;
}

__attribute__((noinline))
static int os_wl_eapol_rx_ok(int64_t msg_kind, int64_t phase, int64_t desc_type,
                             int64_t desc_ver, int64_t req_bit, int64_t err_bit,
                             int64_t key_info_extra_zero, int64_t hdr_len_ok,
                             int64_t pairwise, int64_t key_ack, int64_t key_mic,
                             int64_t install_bit, int64_t secure_bit, int64_t enc_kd,
                             int64_t attempt_eq, int64_t mic_ok, int64_t rsne_match,
                             int64_t anonce_match, int64_t kde_valid, int64_t has_last_rc,
                             int64_t rx_hi, int64_t rx_lo, int64_t last_hi, int64_t last_lo,
                             int64_t ptk_installed, int64_t rfkill, int64_t quarantined) {
  if (desc_type != 2 || desc_ver != 0 || req_bit != 0 || err_bit != 0) return 0;
  if (key_info_extra_zero != 1 || hdr_len_ok != 1 || attempt_eq != 1) return 0;
  if (rx_hi < 0 || rx_hi > WL_U32_MAX || rx_lo < 0 || rx_lo > WL_U32_MAX) return 0;
  if (last_hi < 0 || last_hi > WL_U32_MAX || last_lo < 0 || last_lo > WL_U32_MAX) return 0;
  if (rfkill != 0 || quarantined != 0) return 0;
  int rc_gt = (rx_hi > last_hi) || (rx_hi == last_hi && rx_lo > last_lo);
  if (msg_kind == 1) return (phase == 1 && pairwise == 1 && key_ack == 1 && key_mic == 0 &&
                             install_bit == 0 && secure_bit == 0 && enc_kd == 0);
  if (msg_kind == 2) return ((phase == 2 || phase == 3) && pairwise == 1 && key_ack == 1 &&
                             key_mic == 1 && install_bit == 1 && secure_bit == 1 && enc_kd == 1 &&
                             mic_ok == 1 && rsne_match == 1 && anonce_match == 1 && kde_valid == 1 &&
                             (has_last_rc == 0 || rc_gt));
  if (msg_kind == 3) return (phase == 3 && ptk_installed == 1 && pairwise == 0 && key_ack == 1 &&
                             key_mic == 1 && install_bit == 0 && secure_bit == 1 && enc_kd == 1 &&
                             mic_ok == 1 && kde_valid == 1 && has_last_rc == 1 && rc_gt);
  return 0;
}

static inline void bb_mem(const void *p) {
  __asm__ volatile("" : : "r"(p) : "memory");
}

__attribute__((noinline))
static int os_wl_ble_att_ok(int64_t op_ok, int64_t conn_live, int64_t enc_link,
                            int64_t sec_gen_eq, int64_t db_ver, int64_t db_gen_eq,
                            int64_t svc_ok, int64_t char_ok, int64_t handle_ok,
                            int64_t prop_ok, int64_t cccd_ok, int64_t req_ok,
                            int64_t now_ms, int64_t exp_ms, int64_t lease_ok,
                            int64_t key_bits, int64_t cid, int64_t exp_cid,
                            int64_t l2cap_ok, int64_t pdu_len, int64_t mtu_ok,
                            int64_t mtu, int64_t max_mtu, int64_t used,
                            int64_t delta, int64_t quota, int64_t prov_cls,
                            int64_t cap_cls, int64_t sink_mask, int64_t rfkill,
                            int64_t quarantined) {
  if (rfkill != 0 || quarantined != 0) return 0;
  if (!op_ok || !conn_live || !enc_link || !sec_gen_eq || !db_ver || !db_gen_eq) return 0;
  if (!svc_ok || !char_ok || !handle_ok || !prop_ok || !cccd_ok || !req_ok || !lease_ok) return 0;
  if (now_ms < 0 || exp_ms <= now_ms || key_bits != 16 || cid != exp_cid || cid != 4) return 0;
  if (!l2cap_ok || !mtu_ok || pdu_len < 1 || pdu_len > mtu || mtu < 23 || mtu > max_mtu) return 0;
  if (used < 0 || delta < 0 || quota < 0 || used + delta > quota) return 0;
  if (prov_cls < 0 || prov_cls > 3 || cap_cls < 0 || cap_cls > 3 || prov_cls > cap_cls) return 0;
  if ((sink_mask & 16) == 0) return 0;
  return 1;
}

__attribute__((noinline))
static int os_wl_wpan_rx_ok(int64_t sec_lvl, int64_t req_lvl, int64_t ccm_ok,
                            int64_t has_fc, int64_t rx_fc, int64_t last_fc,
                            int64_t floor_ok, int64_t peer_ok, int64_t pan_ok,
                            int64_t ep_eq, int64_t src_ok, int64_t rfkill,
                            int64_t quarantined) {
  if (rfkill != 0 || quarantined != 0) return 0;
  if (sec_lvl < 6 || sec_lvl > 7 || sec_lvl != req_lvl) return 0;
  if (!ccm_ok || !floor_ok || !peer_ok || !pan_ok || !ep_eq || !src_ok) return 0;
  if (rx_fc < 0 || rx_fc >= WL_U32_MAX) return 0;
  if (has_fc && rx_fc <= last_fc) return 0;
  return 1;
}

__attribute__((noinline))
static int os_wl_wwan_pdn_ok(int64_t apn_ok, int64_t fam_ok, int64_t reg_state,
                             int64_t roaming, int64_t roam_cons, int64_t plmn_match,
                             int64_t sim_ok, int64_t session_ok, int64_t ntb_ok,
                             int64_t used, int64_t delta, int64_t quota,
                             int64_t mtu, int64_t rfkill, int64_t quarantined) {
  if (rfkill != 0 || quarantined != 0) return 0;
  if (!apn_ok || !fam_ok || !sim_ok || !session_ok || !ntb_ok) return 0;
  if (mtu < 1280 || mtu > 1500) return 0;
  if (used < 0 || delta < 0 || quota < 0 || used + delta > quota) return 0;
  if (reg_state == 3) return (roaming == 0);
  if (reg_state == 4 || reg_state == 5) return (roaming == 1 && roam_cons == 1 && plmn_match == 1);
  return 0;
}

__attribute__((noinline))
static int os_wl_tx_emit_ok(int64_t tx_phase, int64_t cmd_class, int64_t radio_st,
                            int64_t fw_qual, int64_t ticket_ok, int64_t ep_eq,
                            int64_t func_eq, int64_t sha_ok, int64_t link_up,
                            int64_t gate_closed, int64_t pending_close,
                            int64_t cred_ok, int64_t size_ok, int64_t allow_ok,
                            int64_t rfkill, int64_t quarantined) {
  if (rfkill != 0 || quarantined != 0 || gate_closed != 0 || pending_close != 0) return 0;
  if (!ticket_ok || !ep_eq || !func_eq || !sha_ok || !cred_ok || !size_ok || !allow_ok) return 0;
  if (tx_phase == 0) return (radio_st == 2 && cmd_class == 6);
  if (tx_phase == 1) return (radio_st == 0 && fw_qual == 1 && cmd_class >= 1 && cmd_class <= 4);
  if (tx_phase == 2) return (radio_st == 0 && fw_qual == 1 && link_up == 1 && cmd_class == 5);
  return 0;
}

/* --- 2. Six Pure Sans-I/O Wireless Codecs (wire-compatible, full validation) --- */

static inline uint16_t rd_u16_be(const uint8_t *p) { return (uint16_t)((p[0] << 8) | p[1]); }
static inline uint32_t rd_u32_be(const uint8_t *p) {
  return ((uint32_t)p[0] << 24) | ((uint32_t)p[1] << 16) | ((uint32_t)p[2] << 8) | p[3];
}
static inline uint16_t rd_u16_le(const uint8_t *p) { return (uint16_t)(p[0] | (p[1] << 8)); }
static inline uint32_t rd_u32_le(const uint8_t *p) {
  return (uint32_t)p[0] | ((uint32_t)p[1] << 8) | ((uint32_t)p[2] << 16) | ((uint32_t)p[3] << 24);
}

typedef struct {
  uint8_t ver, ptype, desc_type;
  uint16_t body_len, key_len, kd_len;
  uint8_t desc_ver, pw, kidx, inst, ack, kmic, sec, ebit, rbit, ekd, smk, resv;
  uint32_t rc_hi, rc_lo;
  uint8_t anonce[32], rsc[8], mic[16], kd[64];
  int hdr_ok, extra_zero;
} EapolKeyPdu;

__attribute__((noinline))
static int wpa3_parse_and_classify(const uint8_t *pdu, size_t n) {
  if (n < 99) return 0;
  uint8_t ver = pdu[0], ptype = pdu[1], desc_type = pdu[4];
  uint16_t body_len = rd_u16_be(pdu + 2);
  uint16_t ki = rd_u16_be(pdu + 5);
  uint16_t key_len = rd_u16_be(pdu + 7);
  uint16_t kd_len = rd_u16_be(pdu + 97);
  if (ver < 1 || ver > 3 || ptype != 3 || desc_type != 2) return 0;
  if ((size_t)body_len + 4 != n || (size_t)kd_len + 99 != n) return 0;
  for (int i = 49; i < 65; i++) if (pdu[i] != 0) return 0;
  for (int i = 73; i < 81; i++) if (pdu[i] != 0) return 0;
  EapolKeyPdu out;
  out.ver = ver; out.ptype = ptype; out.body_len = body_len; out.desc_type = desc_type;
  out.key_len = key_len; out.kd_len = kd_len;
  out.rc_hi = rd_u32_be(pdu + 9); out.rc_lo = rd_u32_be(pdu + 13);
  out.desc_ver = ki & 7; out.pw = (ki >> 3) & 1; out.kidx = (ki >> 4) & 3;
  out.inst = (ki >> 6) & 1; out.ack = (ki >> 7) & 1; out.kmic = (ki >> 8) & 1;
  out.sec = (ki >> 9) & 1; out.ebit = (ki >> 10) & 1; out.rbit = (ki >> 11) & 1;
  out.ekd = (ki >> 12) & 1; out.smk = (ki >> 13) & 1; out.resv = (ki >> 14) & 3;
  out.extra_zero = (out.kidx == 0 && out.smk == 0 && out.resv == 0);
  int ekd_ok = (!out.ekd || (kd_len >= 24 && (kd_len & 7) == 0));
  int klen_ok = out.pw ? (key_len == 16) : (key_len == 0);
  out.hdr_ok = (ekd_ok && klen_ok);
  if (kd_len > sizeof(out.kd)) return 0;
  memcpy(out.anonce, pdu + 17, 32);
  memcpy(out.rsc, pdu + 65, 8);
  memcpy(out.mic, pdu + 81, 16);
  memcpy(out.kd, pdu + 99, kd_len);
  bb_mem(&out);
  if (!out.hdr_ok || !out.extra_zero || out.ebit || out.rbit) return 0;
  if (out.pw && out.ack && !out.kmic && !out.inst && !out.sec && !out.ekd) return 1;
  if (out.pw && out.ack && out.kmic && out.inst && out.sec && out.ekd) return 2;
  if (!out.pw && out.ack && out.kmic && !out.inst && out.sec && out.ekd) return 3;
  return 0;
}

/* BLE GATT 256B fragment (MPS=27) + HCI arrival-order L2CAP reassembly */
typedef struct { uint8_t pb; uint16_t len; uint8_t data[32]; } BleFrag;

__attribute__((noinline))
static int ble_256b_frag_and_reasm(const uint8_t *pdu, size_t plen, uint16_t cid, uint16_t mps) {
  if (cid != 4 || plen < 1 || plen > 517 || mps < 5 || mps > 28) return 0;
  BleFrag frags[16];
  size_t total_len = plen + 4;
  size_t nfrags = (total_len + mps - 1) / mps;
  if (nfrags > 16) return 0;
  size_t first_pay = ((size_t)(mps - 4) < plen) ? (size_t)(mps - 4) : plen;
  frags[0].pb = 0;
  frags[0].len = (uint16_t)(4 + first_pay);
  frags[0].data[0] = (uint8_t)(plen & 0xFF);
  frags[0].data[1] = (uint8_t)((plen >> 8) & 0xFF);
  frags[0].data[2] = (uint8_t)(cid & 0xFF);
  frags[0].data[3] = (uint8_t)((cid >> 8) & 0xFF);
  memcpy(frags[0].data + 4, pdu, first_pay);
  size_t off = first_pay;
  for (size_t i = 1; i < nfrags; i++) {
    size_t chunk = (plen - off < mps) ? (plen - off) : (size_t)mps;
    frags[i].pb = 1;
    frags[i].len = (uint16_t)chunk;
    memcpy(frags[i].data, pdu + off, chunk);
    off += chunk;
  }
  /* Arrival-order HCI intake & L2CAP reassembly */
  uint8_t reasm[520];
  int active = 0;
  uint16_t exp_len = 0, cur_len = 0;
  int att_req_pending = 1;
  uint8_t exp_rsp_op = 0x0B; /* ATT_READ_RSP */
  for (size_t i = 0; i < nfrags; i++) {
    if (frags[i].pb == 0) {
      if (active || frags[i].len < 5) return 0;
      uint16_t l2_len = rd_u16_le(frags[i].data);
      uint16_t rcid = rd_u16_le(frags[i].data + 2);
      if (rcid != 4 || l2_len == 0 || l2_len > 517) return 0;
      uint8_t att_op = frags[i].data[4];
      if (!att_req_pending || att_op != exp_rsp_op) return 0;
      att_req_pending = 0;
      uint16_t pl = (uint16_t)(frags[i].len - 4);
      if (pl > l2_len) return 0;
      memcpy(reasm, frags[i].data + 4, pl);
      exp_len = l2_len; cur_len = pl; active = 1;
      if (cur_len == exp_len) return (int)cur_len;
    } else {
      if (!active || frags[i].len == 0) return 0;
      if ((uint32_t)cur_len + frags[i].len > exp_len) return 0;
      memcpy(reasm + cur_len, frags[i].data, frags[i].len);
      cur_len = (uint16_t)(cur_len + frags[i].len);
      if (cur_len == exp_len) {
        if (cur_len == 5 && reasm[0] == 0x01 && reasm[4] == 0x12) return 0;
        bb_mem(reasm);
        return (int)cur_len;
      }
    }
  }
  return 0;
}

/* 802.15.4 6LoWPAN IPHC + 12-frag 1280B reassembly (1-slot or 4-slot) */
typedef struct {
  int used;
  int64_t ifc_id, rf_ep, ifc_ep, key_ep, created_ms;
  uint16_t tag, dgram_size;
  uint8_t peer_ext[8], dst_ext[8];
  int nranges;
  uint16_t r_start[16], r_end[16];
  uint16_t covered;
  uint8_t buf[1280];
} SixLoSlot;

typedef struct {
  SixLoSlot slots[4];
} SixLoTable;

static int wpan_iphc_decompress_frag1(const uint8_t *w, size_t wlen, uint16_t dgram_size,
                                      uint8_t *out, size_t *out_len) {
  if (wlen < 41 || dgram_size < 48 || dgram_size > 1280) return 0;
  uint8_t b0 = w[0], b1 = w[1];
  if ((b0 & 0xE0) != 0x60 || (b1 & 0xC4) != 0) return 0;
  if (w[34] != 0xF0) return 0;
  size_t upay_len = wlen - 41;
  if (48 + upay_len > dgram_size) return 0;
  uint16_t ip_plen = (uint16_t)(dgram_size - 40);
  out[0] = 0x60; out[1] = 0; out[2] = 0; out[3] = 0;
  out[4] = (uint8_t)(ip_plen >> 8); out[5] = (uint8_t)(ip_plen & 0xFF);
  out[6] = 17; out[7] = 64;
  memcpy(out + 8, w + 2, 16);
  memcpy(out + 24, w + 18, 16);
  out[40] = w[35]; out[41] = w[36]; out[42] = w[37]; out[43] = w[38];
  out[44] = (uint8_t)(ip_plen >> 8); out[45] = (uint8_t)(ip_plen & 0xFF);
  out[46] = w[39]; out[47] = w[40];
  memcpy(out + 48, w + 41, upay_len);
  *out_len = 48 + upay_len;
  return 1;
}

static int wpan_validate_completed(const uint8_t *pkt, uint16_t dsize, const uint8_t *peer_ip6) {
  if (dsize < 40 || (pkt[0] >> 4) != 6) return 0;
  if ((uint16_t)(rd_u16_be(pkt + 4) + 40) != dsize) return 0;
  if (memcmp(pkt + 8, peer_ip6, 16) != 0) return 0;
  return 1;
}

static int wpan_ingest_frag(SixLoTable *tbl, const uint8_t *peer_ext, const uint8_t *peer_ip6,
                            const uint8_t *dst_ext, const uint8_t *f, size_t flen,
                            int64_t now_ms, uint8_t *done_out) {
  for (int i = 0; i < 4; i++) {
    if (tbl->slots[i].used && now_ms > tbl->slots[i].created_ms + 10000) tbl->slots[i].used = 0;
  }
  if (flen < 4) return -1;
  uint8_t disp = f[0] & 0xF8;
  uint16_t dsize = (uint16_t)(((f[0] & 7) << 8) | f[1]);
  uint16_t dtag = rd_u16_be(f + 2);
  if (dsize == 0 || dsize > 1280) return -1;
  int idx = -1;
  for (int i = 0; i < 4; i++) {
    SixLoSlot *s = &tbl->slots[i];
    if (s->used && s->tag == dtag && s->dgram_size == dsize &&
        memcmp(s->peer_ext, peer_ext, 8) == 0 && memcmp(s->dst_ext, dst_ext, 8) == 0) {
      idx = i; break;
    }
  }
  if (disp == 0xC0) {
    if (idx >= 0) return -1;
    for (int i = 0; i < 4; i++) if (!tbl->slots[i].used) { idx = i; break; }
    if (idx < 0) return -1;
    SixLoSlot *s = &tbl->slots[idx];
    size_t plen = 0;
    if (!wpan_iphc_decompress_frag1(f + 4, flen - 4, dsize, s->buf, &plen) || plen > dsize) return -1;
    s->used = 1; s->tag = dtag; s->dgram_size = dsize; s->created_ms = now_ms;
    memcpy(s->peer_ext, peer_ext, 8); memcpy(s->dst_ext, dst_ext, 8);
    s->nranges = 1; s->r_start[0] = 0; s->r_end[0] = (uint16_t)plen; s->covered = (uint16_t)plen;
    if (s->covered == dsize) {
      if (!wpan_validate_completed(s->buf, dsize, peer_ip6)) return -1;
      memcpy(done_out, s->buf, dsize); s->used = 0; return (int)dsize;
    }
    return 0;
  } else if (disp == 0xE0) {
    if (idx < 0 || flen < 5) return -1;
    SixLoSlot *s = &tbl->slots[idx];
    uint16_t start = (uint16_t)(f[4] * 8);
    uint16_t clen = (uint16_t)(flen - 5);
    uint16_t end = (uint16_t)(start + clen);
    if (clen == 0 || end > dsize || s->nranges >= 16) return -1;
    for (int i = 0; i < s->nranges; i++) {
      if (start < s->r_end[i] && s->r_start[i] < end) return -1;
    }
    memcpy(s->buf + start, f + 5, clen);
    s->r_start[s->nranges] = start; s->r_end[s->nranges] = end; s->nranges++;
    s->covered = (uint16_t)(s->covered + clen);
    if (s->covered == dsize) {
      if (!wpan_validate_completed(s->buf, dsize, peer_ip6)) return -1;
      memcpy(done_out, s->buf, dsize); s->used = 0; return (int)dsize;
    }
    return 0;
  }
  return -1;
}

__attribute__((noinline))
static int wpan_run_12frags(const SixLoTable *base_tbl, const uint8_t *peer_ext,
                            const uint8_t *peer_ip6, const uint8_t *dst_ext,
                            const uint8_t frags[12][128], const size_t flens[12]) {
  SixLoTable tbl = *base_tbl;
  uint8_t out[1280];
  for (int i = 0; i < 12; i++) {
    int r = wpan_ingest_frag(&tbl, peer_ext, peer_ip6, dst_ext, frags[i], flens[i], 1000, out);
    if (r < 0) return 0;
    if (r > 0) { bb_mem(out); return r; }
  }
  return 0;
}

/* WWAN MBIM NTB16 / NTB32 4x1500B deframer */
__attribute__((noinline))
static int wwan_ntb_deframe(const uint8_t *ntb, size_t rx_len, int is32, uint8_t session_id) {
  size_t hdr_len = is32 ? 16 : 12;
  if (rx_len < hdr_len || rx_len > 16384) return 0;
  uint32_t want_nth = is32 ? 0x686D636EU : 0x484D434EU;
  if (rd_u32_le(ntb) != want_nth) return 0;
  if (rd_u16_le(ntb + 4) != hdr_len) return 0;
  uint32_t block_len = is32 ? rd_u32_le(ntb + 8) : rd_u16_le(ntb + 8);
  uint32_t ndp_idx = is32 ? rd_u32_le(ntb + 12) : rd_u16_le(ntb + 10);
  if (block_len < hdr_len || block_len > rx_len || block_len > 16384) return 0;

  uint64_t reg_s[40], reg_e[40];
  int nreg = 0, ndp_cnt = 0, dgram_cnt = 0;
  reg_s[nreg] = 0; reg_e[nreg] = (uint64_t)hdr_len; nreg++;
  uint32_t want_ndp = (is32 ? 0x00737069U : 0x00535049U) | ((uint32_t)session_id << 24);
  uint64_t min_ndp = is32 ? 32 : 16, ndp_hdr = is32 ? 16 : 8, stride = is32 ? 8 : 4;
  uint8_t dgram_copy[4][1500];

  while (ndp_idx != 0) {
    uint64_t nidx = (uint64_t)ndp_idx;
    if (ndp_cnt >= 4 || (nidx & 3) != 0) return 0;
    if (nidx < hdr_len || nidx + min_ndp > block_len) return 0;
    if (rd_u32_le(ntb + nidx) != want_ndp) return 0;
    uint64_t ndp_len = rd_u16_le(ntb + nidx + 4);
    uint32_t next_ndp = is32 ? rd_u32_le(ntb + nidx + 8) : rd_u16_le(ntb + nidx + 6);
    if (ndp_len < min_ndp || (ndp_len & (stride - 1)) != 0 || nidx + ndp_len > block_len) return 0;
    for (int i = 0; i < nreg; i++) {
      if (nidx < reg_e[i] && reg_s[i] < nidx + ndp_len) return 0;
    }
    reg_s[nreg] = nidx; reg_e[nreg] = nidx + ndp_len; nreg++;
    uint64_t pos = nidx + ndp_hdr, end = nidx + ndp_len;
    int saw_term = 0;
    while (pos + stride <= end) {
      uint64_t off = is32 ? rd_u32_le(ntb + pos) : rd_u16_le(ntb + pos);
      uint64_t dlen = is32 ? rd_u32_le(ntb + pos + 4) : rd_u16_le(ntb + pos + 2);
      if (off == 0 && dlen == 0) { saw_term = 1; break; }
      if (off == 0 || dlen == 0 || dgram_cnt >= 32 || dlen > 1500) return 0;
      if (off < hdr_len || off + dlen > block_len || (off & 3) != 0) return 0;
      if ((ntb[off] >> 4) != 6) return 0;
      for (int i = 0; i < nreg; i++) {
        if (off < reg_e[i] && reg_s[i] < off + dlen) return 0;
      }
      reg_s[nreg] = off; reg_e[nreg] = off + dlen; nreg++;
      if (dgram_cnt < 4) memcpy(dgram_copy[dgram_cnt], ntb + off, (size_t)dlen);
      dgram_cnt++;
      pos += stride;
    }
    if (!saw_term) return 0;
    ndp_cnt++;
    ndp_idx = next_ndp;
  }
  bb_mem(dgram_copy);
  return dgram_cnt;
}

static void print_row(const char *id, double *samples, int n, int64_t chk, int comma) {
  qsort(samples, (size_t)n, sizeof(double), cmp_dbl);
  printf("    {\"id\":\"%s\",\"batch_mean_p50_ns\":%.2f,\"batch_mean_p99_ns\":%.2f,"
         "\"batch_mean_min_ns\":%.2f,\"batch_mean_max_ns\":%.2f,\"checksum\":%lld}%s\n",
         id, pct(samples, n, 50), pct(samples, n, 99), samples[0], samples[n - 1],
         (long long)chk, comma ? "," : "");
}

static inline int64_t bb_i64(int64_t v) {
  __asm__ volatile("" : "+r"(v));
  return v;
}
static inline const uint8_t *bb_ptr(const uint8_t *p) {
  __asm__ volatile("" : "+r"(p));
  return p;
}

int main(void) {
  double samples[100];
  volatile int sink = 0;

  /* Prepare WPA3 M3 wire bytes (123 B) */
  uint8_t m3[123];
  memset(m3, 0, sizeof(m3));
  m3[0] = 2; m3[1] = 3; m3[2] = 0; m3[3] = 119; m3[4] = 2;
  uint16_t ki = (1 << 3) | (1 << 6) | (1 << 7) | (1 << 8) | (1 << 9) | (1 << 12);
  m3[5] = (uint8_t)(ki >> 8); m3[6] = (uint8_t)(ki & 0xFF);
  m3[7] = 0; m3[8] = 16; m3[16] = 2;
  memset(m3 + 17, 165, 32); memset(m3 + 81, 90, 16);
  m3[97] = 0; m3[98] = 24; memset(m3 + 99, 119, 24);

  /* Prepare BLE 256B ATT_READ_RSP */
  uint8_t pdu256[256];
  pdu256[0] = 0x0B; memset(pdu256 + 1, 66, 255);

  /* Prepare WPAN 12 fragments */
  uint8_t peer_ext[8], dst_ext[8], src16[16], dst16[16];
  memset(peer_ext, 17, 8); memset(dst_ext, 34, 8);
  memset(src16, 0, 16); src16[0] = 0xFE; src16[1] = 0x80; src16[15] = 1;
  memset(dst16, 0, 16); dst16[0] = 0xFE; dst16[1] = 0x80; dst16[15] = 2;
  uint8_t wfrags[12][128]; size_t wflens[12];
  wfrags[0][0] = 0xC0 | ((1280 >> 8) & 7); wfrags[0][1] = 1280 & 0xFF;
  wfrags[0][2] = 0; wfrags[0][3] = 104;
  wfrags[0][4] = 126; wfrags[0][5] = 0;
  memcpy(wfrags[0] + 6, src16, 16); memcpy(wfrags[0] + 22, dst16, 16);
  wfrags[0][38] = 240;
  wfrags[0][39] = 5683 >> 8; wfrags[0][40] = 5683 & 0xFF;
  wfrags[0][41] = 5683 >> 8; wfrags[0][42] = 5683 & 0xFF;
  wfrags[0][43] = 4660 >> 8; wfrags[0][44] = 4660 & 0xFF;
  memset(wfrags[0] + 45, 85, 56);
  wflens[0] = 101;
  for (int k = 0; k < 10; k++) {
    uint16_t off = (uint16_t)(104 + k * 112);
    wfrags[k + 1][0] = 0xE0 | ((1280 >> 8) & 7); wfrags[k + 1][1] = 1280 & 0xFF;
    wfrags[k + 1][2] = 0; wfrags[k + 1][3] = 104; wfrags[k + 1][4] = (uint8_t)(off >> 3);
    memset(wfrags[k + 1] + 5, 86, 112); wflens[k + 1] = 117;
  }
  wfrags[11][0] = 0xE0 | ((1280 >> 8) & 7); wfrags[11][1] = 1280 & 0xFF;
  wfrags[11][2] = 0; wfrags[11][3] = 104; wfrags[11][4] = (uint8_t)(1224 >> 3);
  memset(wfrags[11] + 5, 87, 56); wflens[11] = 61;

  SixLoTable tbl1, tbl4;
  memset(&tbl1, 0, sizeof(tbl1)); memset(&tbl4, 0, sizeof(tbl4));
  uint8_t dummy[1280];
  for (int s = 0; s < 3; s++) {
    uint8_t p[101]; memcpy(p, wfrags[0], 101); p[3] = (uint8_t)(101 + s);
    wpan_ingest_frag(&tbl4, peer_ext, src16, dst_ext, p, 101, 1000, dummy);
  }

  /* Prepare WWAN NTB16 & NTB32 4x1500B */
  uint8_t ntb16[7000], ntb32[7000];
  memset(ntb16, 0, sizeof(ntb16)); memset(ntb32, 0, sizeof(ntb32));
  /* NTB16: hdr=12, ndp at 12 len=28 (8+5*4), dgrams at 40, 1540, 3040, 4540 => block=6040 */
  memcpy(ntb16, "NCMH", 4); ntb16[4] = 12; ntb16[8] = 6040 & 0xFF; ntb16[9] = 6040 >> 8; ntb16[10] = 12;
  memcpy(ntb16 + 12, "IPS\0", 4); ntb16[16] = 28;
  for (int d = 0; d < 4; d++) {
    uint16_t off = (uint16_t)(40 + d * 1500);
    ntb16[20 + d * 4] = off & 0xFF; ntb16[21 + d * 4] = off >> 8;
    ntb16[22 + d * 4] = 1500 & 0xFF; ntb16[23 + d * 4] = 1500 >> 8;
    ntb16[off] = 0x60; memset(ntb16 + off + 1, 42, 1499);
  }
  /* NTB32: hdr=16, ndp at 16 len=56 (16+5*8), dgrams at 72, 1572, 3072, 4572 => block=6072 */
  memcpy(ntb32, "ncmh", 4); ntb32[4] = 16; ntb32[8] = 6072 & 0xFF; ntb32[9] = 6072 >> 8; ntb32[12] = 16;
  memcpy(ntb32 + 16, "ips\0", 4); ntb32[20] = 56;
  for (int d = 0; d < 4; d++) {
    uint32_t off = (uint32_t)(72 + d * 1500);
    ntb32[32 + d * 8] = off & 0xFF; ntb32[33 + d * 8] = (off >> 8) & 0xFF;
    ntb32[36 + d * 8] = 1500 & 0xFF; ntb32[37 + d * 8] = 1500 >> 8;
    ntb32[off] = 0x60; memset(ntb32 + off + 1, 42, 1499);
  }

  printf("{\n  \"lang\": \"c11_o3\",\n  \"decision_kernel\": [\n");
#define BENCH_DK(ID, CALL, COMMA) do { \
    int64_t chk = 0; \
    for (int w = 0; w < 1000; w++) sink += (CALL); \
    for (int b = 0; b < 100; b++) { \
      uint64_t t0 = now_ns(); int64_t c = 0; \
      for (int i = 0; i < 1000; i++) c += (CALL); \
      uint64_t dt = now_ns() - t0; \
      samples[b] = (double)dt / 1000.0; chk += c; \
    } \
    print_row(ID, samples, 100, chk, COMMA); \
  } while (0)

  BENCH_DK("os_wl_wifi_auth_ok_accept", os_wl_wifi_auth_ok(bb_i64(1),8,1,126,1,1,4,4,6,0,1,1,0,0), 1);
  BENCH_DK("os_wl_wifi_auth_ok_reject", os_wl_wifi_auth_ok(bb_i64(1),8,0,126,1,1,4,4,6,0,1,1,0,0), 1);
  BENCH_DK("os_wl_eapol_rx_ok_accept", os_wl_eapol_rx_ok(bb_i64(2),2,2,0,0,0,1,1,1,1,1,1,1,1,1,1,1,1,1,1,0,2,0,1,0,0,0), 1);
  BENCH_DK("os_wl_eapol_rx_ok_reject", os_wl_eapol_rx_ok(bb_i64(2),2,2,0,0,0,1,1,1,1,1,1,1,1,1,1,1,1,1,1,0,1,0,1,0,0,0), 1);
  BENCH_DK("os_wl_ble_att_ok_accept", os_wl_ble_att_ok(bb_i64(1),1,1,1,1,1,1,1,1,1,1,1,1000,60000,1,16,4,4,1,31,1,247,247,1024,256,1048576,1,1,16,0,0), 1);
  BENCH_DK("os_wl_ble_att_ok_reject", os_wl_ble_att_ok(bb_i64(1),1,1,1,1,1,1,1,1,1,1,1,1000,60000,1,16,4,4,1,31,1,247,247,1024,256,1048576,2,1,16,0,0), 1);
  BENCH_DK("os_wl_wpan_rx_ok_accept", os_wl_wpan_rx_ok(bb_i64(7),7,1,1,100,99,1,1,1,1,1,0,0), 1);
  BENCH_DK("os_wl_wpan_rx_ok_reject", os_wl_wpan_rx_ok(bb_i64(7),7,1,1,99,99,1,1,1,1,1,0,0), 1);
  BENCH_DK("os_wl_wwan_pdn_ok_accept", os_wl_wwan_pdn_ok(bb_i64(1),1,3,0,0,0,1,1,1,4096,1500,1048576,1500,0,0), 1);
  BENCH_DK("os_wl_wwan_pdn_ok_reject", os_wl_wwan_pdn_ok(bb_i64(1),1,4,1,0,0,1,1,1,4096,1500,1048576,1500,0,0), 1);
  BENCH_DK("os_wl_tx_emit_ok_accept", os_wl_tx_emit_ok(bb_i64(2),5,0,1,1,1,1,1,1,0,0,1,1,1,0,0), 1);
  BENCH_DK("os_wl_tx_emit_ok_reject", os_wl_tx_emit_ok(bb_i64(2),5,0,1,1,1,1,1,0,0,0,1,1,1,0,0), 0);

  printf("  ],\n  \"codecs\": [\n");
#define BENCH_CODEC(ID, CALL, COMMA) do { \
    int64_t chk = 0; \
    for (int w = 0; w < 1000; w++) sink += (CALL); \
    for (int b = 0; b < 100; b++) { \
      uint64_t t0 = now_ns(); int64_t c = 0; \
      for (int i = 0; i < 100; i++) c += (CALL); \
      uint64_t dt = now_ns() - t0; \
      samples[b] = (double)dt / 100.0; chk += c; \
    } \
    print_row(ID, samples, 100, chk, COMMA); \
  } while (0)

  BENCH_CODEC("wpa3_eapol_m3_parse_and_classify", wpa3_parse_and_classify(bb_ptr(m3), 123), 1);
  BENCH_CODEC("ble_gatt_256b_fragment_and_reasm", ble_256b_frag_and_reasm(bb_ptr(pdu256), 256, 4, 27), 1);
  BENCH_CODEC("wpan_iphc_1280b_decompress_and_12frag_reasm_1slot", wpan_run_12frags((const SixLoTable *)bb_ptr((const uint8_t *)&tbl1), peer_ext, src16, dst_ext, wfrags, wflens), 1);
  BENCH_CODEC("wpan_iphc_1280b_decompress_and_12frag_reasm_4slots", wpan_run_12frags((const SixLoTable *)bb_ptr((const uint8_t *)&tbl4), peer_ext, src16, dst_ext, wfrags, wflens), 1);
  BENCH_CODEC("wwan_ntb16_1500b_4dgram_deframe", wwan_ntb_deframe(bb_ptr(ntb16), 6040, 0, 0), 1);
  BENCH_CODEC("wwan_ntb32_1500b_4dgram_deframe", wwan_ntb_deframe(bb_ptr(ntb32), 6072, 1, 0), 0);
  printf("  ]\n}\n");
  (void)sink;
  return 0;
}
