/* bench/alien_os/alienhal_c_ref.c -- Clean C11 -O3 comparison twin for AlienOS HW-HAL
 * Section 10 benchmarks: Policy Roots (5, 14, 24), TimePage (AOSTP1) 120-byte seqlock read,
 * NVMe 4 KiB QD1 per-command CPU path, 64 KiB version-17 FDT parse, and server ACPI table walk.
 *
 * Compile: cc -O3 -std=c11 -Wall -Wextra -Werror bench/alien_os/alienhal_c_ref.c -o /tmp/alienhal_c_ref
 * Usage:
 *   alienhal_c_ref --dtb <path> --acpi-dir <dir> [--parity]
 */
#define _POSIX_C_SOURCE 200809L
#include <stdatomic.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#define ACC_MAX_ID 4503599627370495LL
#define FDT_MAGIC 0xD00DFEEDU
#define FDT_BEGIN_NODE 1U
#define FDT_END_NODE 2U
#define FDT_PROP 3U
#define FDT_NOP 4U
#define FDT_END 9U
#define FDT_MAX_DEPTH 32
#define FDT_MAX_PROPS 4096

#if defined(__GNUC__) && !defined(__clang__)
#define NOIPA __attribute__((noinline, noipa))
#else
#define NOIPA __attribute__((noinline))
#endif

static volatile uint64_t g_sink = 0;

static uint64_t now_ns(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (uint64_t)ts.tv_sec * 1000000000ULL + (uint64_t)ts.tv_nsec;
}

static int cmp_u64(const void *a, const void *b) {
  uint64_t x = *(const uint64_t *)a, y = *(const uint64_t *)b;
  return (x > y) - (x < y);
}

static uint16_t rd_u16_le(const uint8_t *p) {
  return (uint16_t)p[0] | ((uint16_t)p[1] << 8);
}

static uint32_t rd_u32_le(const uint8_t *p) {
  return (uint32_t)p[0] | ((uint32_t)p[1] << 8) | ((uint32_t)p[2] << 16) | ((uint32_t)p[3] << 24);
}

static uint64_t rd_u64_le(const uint8_t *p) {
  return (uint64_t)rd_u32_le(p) | ((uint64_t)rd_u32_le(p + 4) << 32);
}

static uint32_t rd_u32_be(const uint8_t *p) {
  return ((uint32_t)p[0] << 24) | ((uint32_t)p[1] << 16) | ((uint32_t)p[2] << 8) | (uint32_t)p[3];
}

static uint64_t rd_u64_be(const uint8_t *p) {
  return ((uint64_t)rd_u32_be(p) << 32) | (uint64_t)rd_u32_be(p + 4);
}

static void wr_u32_le(uint8_t *p, uint32_t v) {
  p[0] = (uint8_t)(v & 0xFFU);
  p[1] = (uint8_t)((v >> 8) & 0xFFU);
  p[2] = (uint8_t)((v >> 16) & 0xFFU);
  p[3] = (uint8_t)((v >> 24) & 0xFFU);
}

static void wr_u64_le(uint8_t *p, uint64_t v) {
  wr_u32_le(p, (uint32_t)(v & 0xFFFFFFFFULL));
  wr_u32_le(p + 4, (uint32_t)(v >> 32));
}

/* -------------------------------------------------------------------------
 * 1. Policy Roots (exact scalar mirrors of lib/os_dev_access.aln)
 * ------------------------------------------------------------------------- */

static inline bool in_p(int64_t x, int64_t lo, int64_t hi) { return x >= lo && x <= hi; }
static inline bool bit_p(int64_t x) { return x == 0 || x == 1; }
static inline bool id_p(int64_t x) { return x >= 1 && x <= ACC_MAX_ID; }
static inline bool nat_p(int64_t x) { return x >= 0 && x <= ACC_MAX_ID; }
static inline bool page_p(int64_t x) { return (x & 4095LL) == 0; }

static inline bool os_dev_lifecycle_ok(
    int64_t cap_active, int64_t anc_alive, int64_t cap_boot, int64_t live_boot,
    int64_t cap_owner, int64_t caller_dom, int64_t cap_gen, int64_t caller_gen,
    int64_t cap_dev_ep, int64_t live_dev_ep, int64_t cap_slot_ep, int64_t live_slot_ep,
    int64_t now_ms, int64_t lease_exp, int64_t dev_quarantined) {
  return cap_active == 1 && anc_alive == 1 &&
         id_p(cap_boot) && cap_boot == live_boot &&
         id_p(cap_owner) && cap_owner == caller_dom &&
         id_p(cap_gen) && cap_gen == caller_gen &&
         id_p(cap_dev_ep) && cap_dev_ep == live_dev_ep &&
         id_p(cap_slot_ep) && cap_slot_ep == live_slot_ep &&
         nat_p(now_ms) && nat_p(lease_exp) &&
         (lease_exp == 0 || now_ms < lease_exp) &&
         dev_quarantined == 0;
}

static inline bool dma_frame_ok(
    int64_t caller_dom, int64_t frame_kind, int64_t frame_owner, int64_t frame_holder,
    int64_t owner_hwm, int64_t owner_sinks, int64_t owner_frozen) {
  return in_p(frame_kind, 0, 3) && id_p(frame_owner) && id_p(frame_holder) &&
         in_p(owner_hwm, 0, 3) && in_p(owner_sinks, 0, 63) && bit_p(owner_frozen) &&
         ((frame_kind == 0 && frame_owner == caller_dom && frame_holder == caller_dom &&
           owner_hwm == 0 && owner_sinks == 63 && owner_frozen == 0) ||
          (frame_kind == 2 && frame_owner == 1));
}

/* Root 5: os-dev-dma-map-allowed-core */
NOIPA
static int root5_dma_map_ok(
    int64_t cap_active, int64_t anc_alive, int64_t cap_boot, int64_t live_boot,
    int64_t cap_owner, int64_t caller_dom, int64_t cap_gen, int64_t caller_gen,
    int64_t cap_dev_ep, int64_t live_dev_ep, int64_t cap_slot_ep, int64_t live_slot_ep,
    int64_t now_ms, int64_t lease_exp, int64_t dev_quarantined,
    int64_t cap_kind, int64_t cap_ops, int64_t cap_flags,
    int64_t iova_lo, int64_t iova_hi, int64_t iova, int64_t len, int64_t perm,
    int64_t frame_kind, int64_t frame_owner, int64_t frame_holder,
    int64_t owner_hwm, int64_t owner_sinks, int64_t owner_frozen, int64_t iommu_ok) {
  return os_dev_lifecycle_ok(cap_active, anc_alive, cap_boot, live_boot, cap_owner, caller_dom,
                             cap_gen, caller_gen, cap_dev_ep, live_dev_ep, cap_slot_ep,
                             live_slot_ep, now_ms, lease_exp, dev_quarantined) &&
         lease_exp == 0 && cap_kind == 3 && in_p(cap_ops, 0, 63) && (cap_ops & 4) == 4 &&
         in_p(cap_flags, 0, 31) && in_p(perm, 1, 3) && (cap_ops & perm) == perm &&
         nat_p(iova_lo) && nat_p(iova_hi) && iova_lo < iova_hi && page_p(iova_lo) &&
         page_p(iova_hi) && nat_p(iova) && page_p(iova) && in_p(len, 4096, ACC_MAX_ID) &&
         page_p(len) && iova >= iova_lo && len <= (iova_hi - iova) &&
         dma_frame_ok(caller_dom, frame_kind, frame_owner, frame_holder, owner_hwm, owner_sinks,
                      owner_frozen) &&
         bit_p(iommu_ok) && ((cap_flags & 4) == 0 || iommu_ok == 1);
}

/* Root 7: os-dev-blk-range-ok */
NOIPA
static int root7_blk_range_ok(int64_t cap_lo, int64_t cap_hi, int64_t lba, int64_t count,
                              int64_t ns_lbas) {
  return nat_p(cap_lo) && nat_p(cap_hi) && nat_p(ns_lbas) && nat_p(lba) &&
         cap_lo < cap_hi && cap_hi <= ns_lbas && in_p(count, 1, 65536) &&
         lba >= cap_lo && lba <= cap_hi && count <= (cap_hi - lba);
}

/* Root 14: os-time-cert-ok */
NOIPA
static int root14_time_cert_ok(int64_t q, int64_t now_lo, int64_t now_hi, int64_t not_before,
                               int64_t not_after, int64_t min_q) {
  return in_p(min_q, 2, 3) && in_p(q, 0, 3) && q >= min_q &&
         nat_p(now_lo) && nat_p(now_hi) && now_lo <= now_hi &&
         nat_p(not_before) && nat_p(not_after) && not_before <= not_after &&
         not_before <= now_lo && now_hi <= not_after;
}

/* Root 24: os-ej-blank-cert */
NOIPA
static int root24_ej_blank_cert(int64_t reads_erased, int64_t ecc_clean, int64_t blk_state,
                                int64_t unit_idx, int64_t cert_from, int64_t units_per_blk) {
  return reads_erased == 1 && ecc_clean == 1 && in_p(blk_state, 0, 1) &&
         in_p(units_per_blk, 1, 32768) && in_p(cert_from, 0, units_per_blk) &&
         unit_idx >= cert_from && unit_idx < units_per_blk &&
         (blk_state == 0 ? cert_from == 0 : cert_from >= 1);
}

/* -------------------------------------------------------------------------
 * 2. TimePage (AOSTP1) 120-byte seqlock reader
 * ------------------------------------------------------------------------- */

typedef struct __attribute__((aligned(64))) {
  uint32_t magic;
  uint32_t version;
  _Atomic uint64_t seq;
  uint64_t boot_id;
  uint64_t base_mono_us;
  uint64_t counter_base;
  uint64_t mult;
  uint32_t shift;
  uint32_t flags;
  uint64_t utc_lo_ms;
  uint64_t utc_hi_ms;
  uint64_t floor_ms;
  uint32_t drift_ppm;
  uint32_t quality;
  uint64_t epoch;
  uint64_t valid_until_mono_us;
  uint32_t coarse_quantum_us;
  uint32_t reserved;
  uint64_t coarse_now_us;
} TimePageWire;

_Static_assert(sizeof(TimePageWire) == 128, "aligned struct padding");

NOIPA
static int64_t time_page_seqlock_read(const TimePageWire *tp, uint64_t now_us) {
  uint64_t s1 = atomic_load_explicit(&tp->seq, memory_order_acquire);
  if ((s1 & 1ULL) != 0ULL) return -1;
  uint32_t magic = tp->magic;
  uint32_t version = tp->version;
  uint64_t utc_lo = tp->utc_lo_ms;
  uint64_t utc_hi = tp->utc_hi_ms;
  uint64_t floor_ms = tp->floor_ms;
  uint64_t valid_until = tp->valid_until_mono_us;
  atomic_thread_fence(memory_order_acquire);
  uint64_t s2 = atomic_load_explicit(&tp->seq, memory_order_acquire);
  if (s1 != s2) return -1;
  if (magic != 0x54534F41U || version != 2U) return -1;
  if (now_us > valid_until || utc_lo > utc_hi) return -1;
  return (int64_t)(utc_lo + (utc_hi - floor_ms));
}

/* -------------------------------------------------------------------------
 * 3. NVMe 4 KiB QD1 per-command CPU path
 * ------------------------------------------------------------------------- */

typedef struct {
  int64_t qid;
  int64_t depth;
  int64_t sq_tail;
  int64_t sq_head;
  int64_t tail_pos;
  int64_t head_pos;
  int64_t cq_head;
  int64_t cq_phase;
  int64_t next_cid;
  int64_t inflight_count;
  uint8_t cid_active[65];
  int64_t cid_submit_pos[65];
} NvmeQueueC;

static void nvme_q_init_c(NvmeQueueC *q, int64_t qid, int64_t depth) {
  memset(q, 0, sizeof(*q));
  q->qid = qid;
  q->depth = depth < 2 ? 2 : (depth > 64 ? 64 : depth);
  q->cq_phase = 1;
  q->next_cid = 1;
}

NOIPA
static int64_t nvme_4k_qd1_step(NvmeQueueC *q, uint64_t iova, uint64_t slba, uint8_t sqe[64],
                                uint8_t cqe[16]) {
  const uint64_t dma_lo = 65536ULL, dma_hi = 4194304ULL;
  const uint64_t byte_len = 4096ULL, max_bytes = 65536ULL;
  const int64_t cap_lo = 0, cap_hi = 4096, ns_lbas = 4096, count = 8;

  /* 1. PRP1 / PRP2 build */
  if ((iova & 3ULL) != 0ULL || byte_len == 0ULL || byte_len > max_bytes) return -1;
  if (iova < dma_lo || iova >= dma_hi || byte_len > dma_hi - iova) return -1;
  uint64_t prp1 = iova;
  uint64_t off_in_pg = iova & 4095ULL;
  uint64_t first_len = 4096ULL - off_in_pg;
  uint64_t prp2 = 0ULL;
  if (byte_len > first_len) {
    uint64_t rem = byte_len - first_len;
    if (rem <= 4096ULL) prp2 = (iova - off_in_pg) + 4096ULL;
    else return -1;
  }

  /* 2. Root 7 block-range confinement */
  if (!root7_blk_range_ok(cap_lo, cap_hi, (int64_t)slba, count, ns_lbas)) return -1;

  /* 3. Allocate CID & submit */
  if (q->inflight_count >= q->depth - 1) return -1;
  int64_t cid = q->next_cid;
  if (cid <= 0 || cid > q->depth || q->cid_active[cid]) return -1;

  /* 4. Build 64-byte WRITE SQE with FUA */
  memset(sqe, 0, 64);
  uint32_t dw0 = 1U | ((uint32_t)cid << 16);
  uint32_t dw12 = (uint32_t)(count - 1) | 0x40000000U;
  wr_u32_le(sqe + 0, dw0);
  wr_u32_le(sqe + 4, 1U);
  wr_u64_le(sqe + 24, prp1);
  wr_u64_le(sqe + 32, prp2);
  wr_u64_le(sqe + 40, slba);
  wr_u32_le(sqe + 48, dw12);

  int64_t submit_pos = q->tail_pos;
  q->cid_active[cid] = 1;
  q->cid_submit_pos[cid] = submit_pos;
  q->sq_tail = (q->sq_tail + 1) % q->depth;
  q->tail_pos += 1;
  q->next_cid = (cid >= q->depth) ? 1 : (cid + 1);
  q->inflight_count += 1;

  /* 5. Build synthetic 16-byte CQE and decode + match */
  memset(cqe, 0, 16);
  uint16_t new_sq_head = (uint16_t)q->sq_tail;
  cqe[8] = (uint8_t)(new_sq_head & 0xFFU);
  cqe[9] = (uint8_t)(new_sq_head >> 8);
  cqe[10] = (uint8_t)(q->qid & 0xFF);
  cqe[11] = (uint8_t)(q->qid >> 8);
  cqe[12] = (uint8_t)(cid & 0xFF);
  cqe[13] = (uint8_t)(cid >> 8);
  uint16_t st_word = (uint16_t)(q->cq_phase & 1);
  cqe[14] = (uint8_t)(st_word & 0xFFU);
  cqe[15] = (uint8_t)(st_word >> 8);

  uint16_t cqe_sq_head = rd_u16_le(cqe + 8);
  uint16_t cqe_sq_id = rd_u16_le(cqe + 10);
  uint16_t cqe_cid = rd_u16_le(cqe + 12);
  uint16_t cqe_st = rd_u16_le(cqe + 14);
  int64_t phase = (int64_t)(cqe_st & 1U);
  int64_t status = (int64_t)(cqe_st >> 1);
  if (phase != q->cq_phase || cqe_sq_id != q->qid || status != 0) return -1;
  int64_t dist_new = (cqe_sq_head - q->sq_head + q->depth) % q->depth;
  int64_t dist_tail = (q->sq_tail - q->sq_head + q->depth) % q->depth;
  if (dist_new > dist_tail) return -1;
  int64_t new_hpos = q->head_pos + dist_new;
  if (cqe_cid == 0 || cqe_cid > q->depth || !q->cid_active[cqe_cid]) return -1;
  if (new_hpos <= q->cid_submit_pos[cqe_cid]) return -1;

  q->cid_active[cqe_cid] = 0;
  q->inflight_count -= 1;
  q->sq_head = cqe_sq_head;
  q->head_pos = new_hpos;
  q->cq_head += 1;
  if (q->cq_head >= q->depth) {
    q->cq_head = 0;
    q->cq_phase ^= 1;
  }
  return (int64_t)rd_u32_le(sqe + 0) + (int64_t)rd_u32_le(sqe + 48);
}

/* -------------------------------------------------------------------------
 * 4. FDT version-17 64 KiB DTB parser
 * ------------------------------------------------------------------------- */

typedef struct {
  int ok;
  int nodes;
  int props;
  uint64_t checksum;
} FdtParseRes;

NOIPA
static FdtParseRes fdt_parse_c(const uint8_t *buf, size_t len) {
  FdtParseRes r = {0, 0, 0, 0};
  if (len < 40) return r;
  uint32_t magic = rd_u32_be(buf + 0);
  uint32_t totalsize = rd_u32_be(buf + 4);
  uint32_t off_struct = rd_u32_be(buf + 8);
  uint32_t off_strings = rd_u32_be(buf + 12);
  uint32_t off_rsv = rd_u32_be(buf + 16);
  uint32_t version = rd_u32_be(buf + 20);
  uint32_t last_comp = rd_u32_be(buf + 24);
  uint32_t sz_strings = rd_u32_be(buf + 32);
  uint32_t sz_struct = rd_u32_be(buf + 36);

  if (magic != FDT_MAGIC || version < 17U || last_comp > 17U || totalsize > len || totalsize < 40U)
    return r;
  if ((off_rsv & 7U) != 0U || (off_struct & 3U) != 0U || (sz_struct & 3U) != 0U) return r;
  if (off_rsv < 40U || off_struct < off_rsv || off_strings < off_struct) return r;
  if ((uint64_t)off_struct + sz_struct > totalsize) return r;
  if ((uint64_t)off_strings + sz_strings > totalsize) return r;
  if (off_struct + sz_struct > off_strings) return r;

  /* Walk memrsvmap */
  size_t rp = off_rsv;
  while (rp + 16 <= off_struct) {
    uint64_t addr = rd_u64_be(buf + rp);
    uint64_t sz = rd_u64_be(buf + rp + 8);
    rp += 16;
    if (addr == 0ULL && sz == 0ULL) break;
    r.checksum ^= addr + sz;
  }

  /* Walk struct block */
  size_t p = off_struct;
  size_t end = (size_t)off_struct + sz_struct;
  int depth = 0;
  int saw_end = 0;
  while (p + 4 <= end) {
    uint32_t tok = rd_u32_be(buf + p);
    p += 4;
    if (tok == FDT_NOP) {
      continue;
    } else if (tok == FDT_BEGIN_NODE) {
      depth++;
      if (depth > FDT_MAX_DEPTH) return r;
      size_t nstart = p;
      while (p < end && buf[p] != 0) p++;
      if (p >= end) return r;
      r.checksum += (uint64_t)(p - nstart);
      p = (p + 1 + 3) & ~(size_t)3;
      r.nodes++;
    } else if (tok == FDT_END_NODE) {
      if (depth <= 0) return r;
      depth--;
    } else if (tok == FDT_PROP) {
      if (depth <= 0 || p + 8 > end) return r;
      uint32_t plen = rd_u32_be(buf + p);
      uint32_t noff = rd_u32_be(buf + p + 4);
      p += 8;
      if (noff >= sz_strings) return r;
      size_t sp = (size_t)off_strings + noff;
      size_t send = (size_t)off_strings + sz_strings;
      size_t ns = sp;
      while (sp < send && buf[sp] != 0) sp++;
      if (sp >= send || sp == ns) return r;
      if ((uint64_t)p + plen > end) return r;
      r.props++;
      if (r.props > FDT_MAX_PROPS) return r;
      r.checksum += (uint64_t)plen + (uint64_t)(sp - ns);
      p = (p + plen + 3) & ~(size_t)3;
    } else if (tok == FDT_END) {
      if (depth != 0) return r;
      saw_end = 1;
      break;
    } else {
      return r;
    }
  }
  if (!saw_end) return r;
  r.ok = 1;
  return r;
}

/* -------------------------------------------------------------------------
 * 5. ACPI static table set walker (RSDP + XSDT + MADT + MCFG + DMAR + FADT + HPET + SPCR)
 * ------------------------------------------------------------------------- */

typedef struct {
  uint8_t *data;
  size_t len;
} Blob;

typedef struct {
  Blob rsdp, xsdt, madt, mcfg, dmar, fadt, hpet, spcr;
} AcpiSet;

static bool acpi_cksum_ok(const uint8_t *buf, size_t len) {
  uint8_t sum = 0;
  for (size_t i = 0; i < len; i++) sum = (uint8_t)(sum + buf[i]);
  return sum == 0;
}

static bool acpi_sdt_hdr_ok(const Blob *b, const char sig[4]) {
  if (b->len < 36) return false;
  if (memcmp(b->data, sig, 4) != 0) return false;
  uint32_t tlen = rd_u32_le(b->data + 4);
  if (tlen < 36 || tlen > b->len) return false;
  return acpi_cksum_ok(b->data, tlen);
}

NOIPA
static int acpi_walk_server_set(const AcpiSet *s) {
  int count = 0;
  /* RSDP v2 */
  if (s->rsdp.len < 36 || memcmp(s->rsdp.data, "RSD PTR ", 8) != 0) return -1;
  if (!acpi_cksum_ok(s->rsdp.data, 20) || !acpi_cksum_ok(s->rsdp.data, 36)) return -1;
  if (s->rsdp.data[15] < 2) return -1;
  count++;

  /* XSDT */
  if (!acpi_sdt_hdr_ok(&s->xsdt, "XSDT")) return -1;
  uint32_t xlen = rd_u32_le(s->xsdt.data + 4);
  if (((xlen - 36U) & 7U) != 0U) return -1;
  int xsdt_entries = (int)((xlen - 36U) / 8U);
  for (int i = 0; i < xsdt_entries; i++) g_sink ^= rd_u64_le(s->xsdt.data + 36 + (size_t)i * 8);
  count += xsdt_entries;

  /* MADT (APIC) */
  if (!acpi_sdt_hdr_ok(&s->madt, "APIC")) return -1;
  uint32_t mlen = rd_u32_le(s->madt.data + 4);
  if (mlen < 44) return -1;
  size_t off = 44;
  while (off + 2 <= mlen) {
    uint8_t elen = s->madt.data[off + 1];
    if (elen < 2 || off + elen > mlen) return -1;
    off += elen;
    count++;
  }
  if (off != mlen) return -1;

  /* MCFG */
  if (!acpi_sdt_hdr_ok(&s->mcfg, "MCFG")) return -1;
  uint32_t mc_len = rd_u32_le(s->mcfg.data + 4);
  if (mc_len < 44 || ((mc_len - 44U) % 16U) != 0U) return -1;
  count += (int)((mc_len - 44U) / 16U);

  /* DMAR */
  if (!acpi_sdt_hdr_ok(&s->dmar, "DMAR")) return -1;
  uint32_t dlen = rd_u32_le(s->dmar.data + 4);
  if (dlen < 48) return -1;
  off = 48;
  while (off + 4 <= dlen) {
    uint16_t rlen = rd_u16_le(s->dmar.data + off + 2);
    if (rlen < 4 || off + rlen > dlen) return -1;
    off += rlen;
    count++;
  }
  if (off != dlen) return -1;

  /* FADT (FACP) */
  if (!acpi_sdt_hdr_ok(&s->fadt, "FACP")) return -1;
  uint32_t flen = rd_u32_le(s->fadt.data + 4);
  if (flen < 116) return -1;
  count++;

  /* HPET */
  if (!acpi_sdt_hdr_ok(&s->hpet, "HPET")) return -1;
  if (rd_u32_le(s->hpet.data + 4) < 56) return -1;
  count++;

  /* SPCR */
  if (!acpi_sdt_hdr_ok(&s->spcr, "SPCR")) return -1;
  if (rd_u32_le(s->spcr.data + 4) < 80) return -1;
  count++;

  return count;
}

static Blob load_file(const char *path) {
  Blob b = {NULL, 0};
  FILE *f = fopen(path, "rb");
  if (!f) return b;
  if (fseek(f, 0, SEEK_END) != 0) { fclose(f); return b; }
  long sz = ftell(f);
  if (sz < 0) { fclose(f); return b; }
  rewind(f);
  b.data = (uint8_t *)malloc((size_t)sz + 1);
  if (!b.data) { fclose(f); return b; }
  b.len = fread(b.data, 1, (size_t)sz, f);
  fclose(f);
  return b;
}

static Blob load_joined(const char *dir, const char *name) {
  char path[1024];
  snprintf(path, sizeof(path), "%s/%s", dir, name);
  return load_file(path);
}

static void init_timepage(TimePageWire *tp) {
  memset(tp, 0, sizeof(*tp));
  tp->magic = 0x54534F41U;
  tp->version = 2U;
  atomic_store_explicit(&tp->seq, 4ULL, memory_order_release);
  tp->boot_id = 1ULL;
  tp->base_mono_us = 1000000ULL;
  tp->counter_base = 1000000000ULL;
  tp->mult = 4294967296ULL;
  tp->shift = 32U;
  tp->flags = 1U;
  tp->utc_lo_ms = 1750000000000ULL;
  tp->utc_hi_ms = 1750000001000ULL;
  tp->floor_ms = 1750000000000ULL;
  tp->drift_ppm = 50U;
  tp->quality = 3U;
  tp->epoch = 1ULL;
  tp->valid_until_mono_us = 1000000000ULL;
  tp->coarse_quantum_us = 1000U;
  tp->coarse_now_us = 0ULL;
}

int main(int argc, char **argv) {
  const char *dtb_path = NULL;
  const char *acpi_dir = NULL;
  int parity_mode = 0;

  for (int i = 1; i < argc; i++) {
    if (strcmp(argv[i], "--dtb") == 0 && i + 1 < argc) dtb_path = argv[++i];
    else if (strcmp(argv[i], "--acpi-dir") == 0 && i + 1 < argc) acpi_dir = argv[++i];
    else if (strcmp(argv[i], "--parity") == 0) parity_mode = 1;
  }
  if (!dtb_path || !acpi_dir) {
    fprintf(stderr, "usage: %s --dtb <path> --acpi-dir <dir> [--parity]\n", argv[0]);
    return 2;
  }

  Blob dtb = load_file(dtb_path);
  AcpiSet acpi;
  acpi.rsdp = load_joined(acpi_dir, "rsdp.bin");
  acpi.xsdt = load_joined(acpi_dir, "xsdt.bin");
  acpi.madt = load_joined(acpi_dir, "madt.bin");
  acpi.mcfg = load_joined(acpi_dir, "mcfg.bin");
  acpi.dmar = load_joined(acpi_dir, "dmar.bin");
  acpi.fadt = load_joined(acpi_dir, "fadt.bin");
  acpi.hpet = load_joined(acpi_dir, "hpet.bin");
  acpi.spcr = load_joined(acpi_dir, "spcr.bin");

  if (!dtb.data || !acpi.rsdp.data || !acpi.xsdt.data || !acpi.madt.data ||
      !acpi.mcfg.data || !acpi.dmar.data || !acpi.fadt.data || !acpi.hpet.data ||
      !acpi.spcr.data) {
    fprintf(stderr, "failed to load input fixtures\n");
    return 3;
  }

  TimePageWire tp;
  init_timepage(&tp);

  if (parity_mode) {
    int r5_ok = root5_dma_map_ok(1, 1, 7, 7, 40, 40, 1, 1, 1, 1, 1, 1, 1000, 0, 0, 3, 7, 12,
                                 65536, 4194304, 65536, 4096, 3, 0, 40, 40, 0, 63, 0, 1);
    int r5_bad = root5_dma_map_ok(1, 1, 7, 7, 40, 40, 1, 1, 1, 1, 1, 1, 1000, 0, 0, 3, 7, 12,
                                  65536, 4194304, 65536, 4096, 3, 0, 40, 40, 0, 63, 0, 0);
    int r14_ok = root14_time_cert_ok(3, 1750000000000LL, 1750000001000LL, 1700000000000LL,
                                     1800000000000LL, 2);
    int r14_bad = root14_time_cert_ok(1, 1750000000000LL, 1750000001000LL, 1700000000000LL,
                                      1800000000000LL, 2);
    int r24_ok = root24_ej_blank_cert(1, 1, 0, 0, 0, 64);
    int r24_bad = root24_ej_blank_cert(1, 1, 1, 0, 1, 64);
    int64_t tp_val = time_page_seqlock_read(&tp, 5000000ULL);
    NvmeQueueC q;
    nvme_q_init_c(&q, 1, 32);
    uint8_t sqe[64], cqe[16];
    int64_t nv_val = nvme_4k_qd1_step(&q, 1048576ULL, 16ULL, sqe, cqe);
    FdtParseRes fr = fdt_parse_c(dtb.data, dtb.len);
    int acpi_cnt = acpi_walk_server_set(&acpi);
    printf("{\"r5_ok\":%d,\"r5_bad\":%d,\"r14_ok\":%d,\"r14_bad\":%d,"
           "\"r24_ok\":%d,\"r24_bad\":%d,\"tp_val\":%lld,\"nvme_val\":%lld,"
           "\"fdt_ok\":%d,\"fdt_nodes\":%d,\"fdt_props\":%d,\"acpi_cnt\":%d}\n",
           r5_ok, r5_bad, r14_ok, r14_bad, r24_ok, r24_bad, (long long)tp_val,
           (long long)nv_val, fr.ok, fr.nodes, fr.props, acpi_cnt);
    return 0;
  }

  const int SAMPLES = 40;
  uint64_t r5[40], r14[40], r24[40], tp_s[40], nv_s[40], fdt_s[40], acpi_s[40];

  /* 1. Root 5 */
  for (int i = 0; i < SAMPLES; i++) {
    uint64_t t0 = now_ns();
    uint64_t acc = 0;
    for (int k = 0; k < 100000; k++) {
      int64_t iova = 65536LL + ((int64_t)(k & 255) << 12);
      acc += (uint64_t)root5_dma_map_ok(1, 1, 7, 7, 40, 40, 1, 1, 1, 1, 1, 1, 1000, 0, 0, 3, 7, 12,
                                        65536, 4194304, iova, 4096, 3, 0, 40, 40, 0, 63, 0, 1);
    }
    uint64_t dt = now_ns() - t0;
    g_sink ^= acc;
    r5[i] = dt;
  }
  qsort(r5, SAMPLES, sizeof(uint64_t), cmp_u64);

  /* 2. Root 14 */
  for (int i = 0; i < SAMPLES; i++) {
    uint64_t t0 = now_ns();
    uint64_t acc = 0;
    for (int k = 0; k < 100000; k++) {
      int64_t lo = 1750000000000LL + (int64_t)k;
      acc += (uint64_t)root14_time_cert_ok(3, lo, lo + 1000LL, 1700000000000LL, 1800000000000LL, 2);
    }
    uint64_t dt = now_ns() - t0;
    g_sink ^= acc;
    r14[i] = dt;
  }
  qsort(r14, SAMPLES, sizeof(uint64_t), cmp_u64);

  /* 3. Root 24 */
  for (int i = 0; i < SAMPLES; i++) {
    uint64_t t0 = now_ns();
    uint64_t acc = 0;
    for (int k = 0; k < 100000; k++) {
      acc += (uint64_t)root24_ej_blank_cert(1, 1, 0, k & 63, 0, 64);
    }
    uint64_t dt = now_ns() - t0;
    g_sink ^= acc;
    r24[i] = dt;
  }
  qsort(r24, SAMPLES, sizeof(uint64_t), cmp_u64);

  /* 4. TimePage (AOSTP1) seqlock read */
  for (int i = 0; i < SAMPLES; i++) {
    uint64_t t0 = now_ns();
    uint64_t acc = 0;
    for (int k = 0; k < 100000; k++) {
      acc += (uint64_t)time_page_seqlock_read(&tp, 5000000ULL + (uint64_t)(k & 15));
    }
    uint64_t dt = now_ns() - t0;
    g_sink ^= acc;
    tp_s[i] = dt;
  }
  qsort(tp_s, SAMPLES, sizeof(uint64_t), cmp_u64);

  /* 5. NVMe 4 KiB QD1 per-command CPU path */
  NvmeQueueC q;
  nvme_q_init_c(&q, 1, 32);
  uint8_t sqe[64], cqe[16];
  for (int i = 0; i < SAMPLES; i++) {
    uint64_t t0 = now_ns();
    uint64_t acc = 0;
    for (int k = 0; k < 50000; k++) {
      uint64_t slba = (uint64_t)((k & 255) * 8);
      acc += (uint64_t)nvme_4k_qd1_step(&q, 1048576ULL, slba, sqe, cqe);
    }
    uint64_t dt = now_ns() - t0;
    g_sink ^= acc;
    nv_s[i] = dt;
  }
  qsort(nv_s, SAMPLES, sizeof(uint64_t), cmp_u64);

  /* 6. FDT 64 KiB parse */
  for (int w = 0; w < 5; w++) {
    FdtParseRes fr = fdt_parse_c(dtb.data, dtb.len);
    g_sink ^= fr.checksum;
  }
  for (int i = 0; i < SAMPLES; i++) {
    uint64_t t0 = now_ns();
    uint64_t acc = 0;
    for (int k = 0; k < 50; k++) {
      FdtParseRes fr = fdt_parse_c(dtb.data, dtb.len);
      acc += fr.checksum + (uint64_t)fr.ok;
    }
    uint64_t dt = now_ns() - t0;
    g_sink ^= acc;
    fdt_s[i] = dt;
  }
  qsort(fdt_s, SAMPLES, sizeof(uint64_t), cmp_u64);

  /* 7. ACPI server table set walk */
  for (int w = 0; w < 5; w++) g_sink ^= (uint64_t)acpi_walk_server_set(&acpi);
  for (int i = 0; i < SAMPLES; i++) {
    uint64_t t0 = now_ns();
    uint64_t acc = 0;
    for (int k = 0; k < 2000; k++) {
      acc += (uint64_t)acpi_walk_server_set(&acpi);
    }
    uint64_t dt = now_ns() - t0;
    g_sink ^= acc;
    acpi_s[i] = dt;
  }
  qsort(acpi_s, SAMPLES, sizeof(uint64_t), cmp_u64);

  int p50 = SAMPLES / 2;
  int p99 = SAMPLES - 1;
  printf("{\"root5_ns\":{\"p50\":%.2f,\"p99\":%.2f},"
         "\"root14_ns\":{\"p50\":%.2f,\"p99\":%.2f},"
         "\"root24_ns\":{\"p50\":%.2f,\"p99\":%.2f},"
         "\"timepage_seqlock_ns\":{\"p50\":%.2f,\"p99\":%.2f},"
         "\"nvme_4k_qd1_ns\":{\"p50\":%.2f,\"p99\":%.2f},"
         "\"fdt_64k_us\":{\"p50\":%.2f,\"p99\":%.2f},"
         "\"acpi_walk_us\":{\"p50\":%.2f,\"p99\":%.2f}}\n",
         r5[p50] / 100000.0, r5[p99] / 100000.0,
         r14[p50] / 100000.0, r14[p99] / 100000.0,
         r24[p50] / 100000.0, r24[p99] / 100000.0,
         tp_s[p50] / 100000.0, tp_s[p99] / 100000.0,
         nv_s[p50] / 50000.0, nv_s[p99] / 50000.0,
         fdt_s[p50] / 50000.0, fdt_s[p99] / 50000.0,
         acpi_s[p50] / 2000000.0, acpi_s[p99] / 2000000.0);

  free(dtb.data);
  free(acpi.rsdp.data); free(acpi.xsdt.data); free(acpi.madt.data); free(acpi.mcfg.data);
  free(acpi.dmar.data); free(acpi.fadt.data); free(acpi.hpet.data); free(acpi.spcr.data);
  return 0;
}
