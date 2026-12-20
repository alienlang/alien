/* examples/alien_os/unified_a64/kernel_a64.c -- Tier-2 freestanding EL1 microkernel for CAPSTONE-A64-V1:
 *   - AOSFLR1 dual-mirror floor read/verify/atomic commit routed strictly through virtio_mmio_a64.c
 *   - Full Stage-1 verified boot (AOSC Slot A/B selection, AOSSLOT1, SIG-HYBRID-1 Ed25519 + ML-DSA-65,
 *     AOSU1 + 6 arch-pinned policy digests, AOSB1 Merkle CID, elf_hdr_check_a64) delegating pure
 *     framing/policy/parsing/IPC/reap logic to MIR-verified Typed Alien-S leaves
 *   - Certified EL0 domain bootstrap (init=2, files=3, blk_drv=40, nic_drv=46) in low user VA
 *     [0x00400000, 0x00600000) with strict W^X BBM tables, capability enforcement, duplicate dom_id
 *     rejection (-EEXIST), and real Cut-2 slot reclamation (a64_domain_reap_cut2)
 *   - Syscall 0..26 dispatch (9/18/21/22 disabled), Cut-1/Cut-2 quiescence, and zero FP/SIMD EL1. */
#include "unified_a64.h"
#include "capstone_a64_mlpk.h"
#include "capstone_a64_sigblk.h"

#ifdef A64_HOST_TEST
#include <string.h>
#endif

/* Compiled MIR-verified --strict-unpriv Typed Alien-S Stage-1, IPC, and domain leaves. */
extern int64_t aos_a64_memeq32(const uint8_t *a, uint64_t alen, const uint8_t *b, uint64_t blen);
extern int64_t aos_a64_floor_mirror_check(const uint8_t *sec, uint64_t slen, int64_t crc);
extern int64_t aos_a64_floor_select_dual(const uint8_t *sec0, uint64_t l0,
                                         const uint8_t *sec8, uint64_t l8,
                                         uint8_t *out, uint64_t olen);
extern int64_t aos_a64_floor_build_sec(uint8_t *sec, uint64_t slen, int64_t seq, int64_t floor_ver);
extern int64_t aos_a64_boot_info_check(const uint8_t *bi, uint64_t blen);
extern int64_t aos_a64_aosc_select(const uint8_t *aosc8k, uint64_t alen, int64_t v0, int64_t v1);
extern int64_t aos_a64_aosu1_check_and_pack(const uint8_t *u, uint64_t ulen,
                                            const uint8_t *ctx, uint64_t clen,
                                            uint8_t *ba_out, uint64_t blen);
extern int64_t aos_a64_aosu1_check_digests_and_sizes(const uint8_t *u, uint64_t ulen,
                                                     const uint8_t *bi_sha, uint64_t slen,
                                                     int64_t region_len);
extern int64_t aos_a64_aosu1_next_bundle(const uint8_t *u, uint64_t ulen,
                                         uint8_t *meta, uint64_t mlen);
extern int64_t aos_a64_parse_aosa1_svc(const uint8_t *w, uint64_t wlen,
                                       const uint8_t *aid, uint64_t alen,
                                       uint8_t *out, uint64_t olen);
extern int64_t aos_a64_aosu1_check_tail(const uint8_t *u, uint64_t ulen, int64_t ap, int64_t seen_mask);
extern int64_t aos_a64_slot_copy_chunk(uint8_t *dst, uint64_t dlen,
                                       const uint8_t *chunk, uint64_t clen,
                                       uint8_t *meta, uint64_t mlen);
extern int64_t aos_a64_elf_seg_plan(const uint8_t *elf, uint64_t elen, int64_t seg_idx,
                                    uint8_t *out, uint64_t olen);
extern int64_t aos_a64_elf_copy_page(uint8_t *dst_pg, uint64_t dlen,
                                     const uint8_t *elf, uint64_t elen,
                                     const uint8_t *meta, uint64_t mlen);
extern int64_t aos_a64_dom_id_allowed(int64_t dom_id);
extern int64_t aos_a64_ipc_route_allowed(int64_t src_dom, int64_t dst_dom, int64_t is_reply);
extern int64_t aos_a64_all_crit_ready(const uint8_t *doms, uint64_t dlen);
extern int64_t aos_a64_cap_permit_check(const uint8_t *dom, uint64_t dlen,
                                        int64_t expected_gen, int64_t cap_handle, int64_t req_packed);
extern int64_t aos_a64_dom_find_spawn_slot(const uint8_t *doms, uint64_t dlen, int64_t dom_id);
extern int64_t aos_a64_dom_init_record(uint8_t *dom, uint64_t dlen, const uint8_t *args, uint64_t alen);
extern int64_t aos_a64_ipc_check_send_args(int64_t dst_dom_id, int64_t msg, int64_t page_va, int64_t flags);
extern int64_t aos_a64_check_el0_rw_pte(int64_t pte, int64_t pte_cls, int64_t expect_pa);
extern int64_t aos_a64_ipc_find_dst(const uint8_t *doms, uint64_t dlen,
                                    int64_t caller_slot, int64_t dst_dom_id, int64_t flags);
extern int64_t aos_a64_ipc_find_free_ms(const uint8_t *dom, uint64_t dlen);
extern int64_t aos_a64_ipc_deliver_locked(uint8_t *dst, uint64_t dlen,
                                          const uint8_t *ent, uint64_t elen, int64_t src_slot);
extern int64_t aos_a64_ipc_dequeue(uint8_t *caller, uint64_t clen,
                                   int64_t want_reply_dom, uint8_t *out_ent, uint64_t olen);
extern int64_t aos_a64_reap_purge_peer(uint8_t *peer, uint64_t plen,
                                       int64_t dead_slot, int64_t dead_sw,
                                       uint8_t *scrub_out, uint64_t slen);
extern int64_t aos_a64_reap_scrub_pool_slots(uint8_t *peer, uint64_t plen,
                                             int64_t pool_lo, int64_t pool_hi,
                                             uint8_t *scrub_out, uint64_t slen);
extern int64_t aos_a64_sched_pick_runnable(uint8_t *doms, uint64_t dlen, int64_t cpu,
                                           uint8_t *out, uint64_t olen);
extern int64_t aos_a64_caller_auth_check(const uint8_t *dom, uint64_t dlen, int64_t loaded_gen);
extern int64_t aos_a64_svc_ready_bump(uint8_t *dom, uint64_t dlen, int64_t loaded_gen);
extern int64_t aos_a64_ipc_check_recv_args(int64_t caller_slot, int64_t want_reply_dom, int64_t rx_va_hint);
extern int64_t aos_a64_ipc_claim_rx_move(uint8_t *caller, uint64_t clen, int64_t ms,
                                         uint8_t *out, uint64_t olen);

/* ---- Arch-pinned CAPSTONE-A64-V1 release anchor (os_capstone_pack.aln --arch aarch64) ---- */
static const uint8_t CAP_A64_AOST1_ED_PK[32] = {
  0x93, 0xd7, 0x50, 0x01, 0x8a, 0x09, 0xa7, 0xb2, 0x3e, 0x93, 0x09, 0x1e,
  0xd7, 0x8e, 0xe2, 0x59, 0x04, 0x07, 0xd6, 0x49, 0xcc, 0x26, 0x20, 0x14,
  0x31, 0xeb, 0x1d, 0x98, 0x29, 0xca, 0x7a, 0xfd
};

static const uint8_t CAP_A64_AOST1_KEY_ID[32] = {
  0xe7, 0xc1, 0x65, 0x4a, 0x94, 0x08, 0x60, 0x86, 0xa7, 0xa4, 0x81, 0x5b,
  0x80, 0xd1, 0xb0, 0x76, 0x3b, 0xde, 0x39, 0xac, 0xcc, 0xde, 0x91, 0x78,
  0x34, 0xb6, 0x93, 0xaf, 0x04, 0xdb, 0x3b, 0x2e
};

/* Compile-time layout invariants: address map and shared C/Alien-S struct layouts. */
_Static_assert((A64_BOOT_INFO_GPA & (A64_PG_SZ - 1ULL)) == 0ULL &&
                 A64_BOOT_INFO_GPA >= A64_RAM_PA_BASE + 0x01000000ULL &&
                 A64_BOOT_INFO_GPA + A64_PG_SZ <= A64_DMA_PA_BASE,
               "A64_BOOT_INFO_GPA must sit page-aligned between kernel L3 RAM and DMA");
_Static_assert(A64_U_LO < A64_U_ELF_HI && A64_U_ELF_HI <= A64_U_HEAP_LO &&
                 A64_U_HEAP_LO < A64_U_HEAP_HI && A64_U_HEAP_HI <= A64_U_STACK_PG_VA &&
                 A64_U_STACK_PG_VA + A64_PG_SZ == A64_U_HI,
               "EL0 ELF, heap, and stack windows must be pairwise disjoint");
_Static_assert(A64_DOM_NIC <= A64_IPC_SRC_DOM_MASK &&
                 A64_MAX_DOM_GEN == ((1ULL << (64U - A64_IPC_SRC_GEN_SHIFT)) - 1ULL),
               "IPC source-identity packing must fit all allowed domain IDs and 52-bit generations");
_Static_assert(sizeof(a64_dom_t) == 1304U && sizeof(a64_ipc_entry_t) == 24U &&
                 sizeof(a64_cap_entry_t) == 24U && sizeof(a64_floor_state_t) == 24U &&
                 sizeof(a64_floor_mirror_t) == 32U && sizeof(a64_boot_info_t) == 56U &&
                 offsetof(a64_dom_t, used) == 0U && offsetof(a64_dom_t, d_state) == 4U &&
                 offsetof(a64_dom_t, dom_id) == 8U && offsetof(a64_dom_t, ipc_closed) == 16U &&
                 offsetof(a64_dom_t, ready_ver) == 32U && offsetof(a64_dom_t, snap_idx) == 36U &&
                 offsetof(a64_dom_t, dom_gen) == 48U && offsetof(a64_dom_t, move_slot_state) == 96U &&
                 offsetof(a64_dom_t, move_slot_pa) == 192U && offsetof(a64_dom_t, ipc_q_head) == 320U &&
                 offsetof(a64_dom_t, ipc_q_cnt) == 324U && offsetof(a64_dom_t, ipc_q) == 328U &&
                 offsetof(a64_dom_t, ipc_rep_valid) == 520U && offsetof(a64_dom_t, ipc_rep_slot) == 536U &&
                 offsetof(a64_dom_t, caps) == 920U &&
                 offsetof(a64_floor_mirror_t, seq) == 8U && offsetof(a64_floor_mirror_t, floor_ver) == 16U &&
                 offsetof(a64_floor_mirror_t, crc32c) == 24U &&
                 offsetof(a64_floor_state_t, seq) == 8U && offsetof(a64_floor_state_t, floor_ver) == 16U,
               "Kernel struct layouts must match a64_os_{stage1,ipc}_leaves.aln");

/* ---- Kernel globals & non-DMA Stage-1 verification/snapshot buffers ---- */
uint64_t g_boot_flags = G_A64_BOOT_INFO_FLAG_CAPSTONE;
uint32_t g_kernel_snapshot_valid = 0U;
a64_spinlock_t g_sched_lock = {0U};
a64_spinlock_t g_permit_lock = {0U};
a64_spinlock_t g_frame_lock = {0U};
a64_el1_fault_info_t g_el1_fatal_fault = {0U, 0U, 0ULL, 0ULL, 0ULL};
static uint32_t g_floor_advance_busy = 0U;
uint64_t g_floor_seq = 0ULL;
static a64_floor_state_t g_floor_state = {0U, 0U, 0ULL, 1ULL};
static uint32_t g_aosu1_svn = 0U;

typedef struct {
  uint32_t valid;
  uint32_t dom_id;
  uint64_t len;
  uint8_t  elf[A64_MAX_ELF_BYTES];
} a64_snapshot_t;

static a64_snapshot_t g_snaps[A64_MAX_SNAPS];
static uint8_t g_stage1_verify_buf[A64_MAX_ELF_BYTES + 4100U];
static uint8_t g_stage1_aosu1_buf[65540U];
static uint8_t g_stage1_sig_buf[55296U];
static uint8_t g_stage1_pq_msg_sig[4U + 40U + A64_MLDSA65_SIG_BYTES];
uint8_t a64_pq_scratch[A64_MLDSA65_SCRATCH_BYTES] __attribute__((aligned(4096)));
static uint8_t g_stage1_scratch[8192U];
static uint8_t g_stage1_aosc_buf[8192U];
static uint8_t g_stage1_cids[64][32];

_Static_assert(sizeof(a64_pq_scratch) == A64_MLDSA65_SCRATCH_BYTES &&
                 A64_MLDSA65_SCRATCH_BYTES >= A64_MLDSA65_SCRATCH_MIN,
               "a64_pq_scratch must be exactly 64 KiB and satisfy CAP_MLDSA65_SCRATCH_MIN");

/* Dedicated per-domain EL0 backing memory pool (non-DMA, 4 KiB aligned: 64 ELF + 2 heap + 1 stack). */
#define A64_DOM_ELF_MAX_PAGES 64U
#define A64_DOM_HEAP_PAGES    2U
#define A64_DOM_MAX_PAGES     (A64_DOM_ELF_MAX_PAGES + A64_DOM_HEAP_PAGES + 1U)
static uint8_t g_dom_ram_pool[A64_MAX_SNAPS][A64_DOM_MAX_PAGES * A64_PG_SZ] __attribute__((aligned(4096)));

#ifdef A64_HOST_TEST
uint32_t g_host_ipc_wait_blocked_cnt = 0U;
static const a64_boot_info_t *g_host_boot_info = NULL;
static a64_host_hook_fn_t g_host_floor_pre_write_hook = NULL;

void a64_host_set_boot_info(const a64_boot_info_t *bi) {
  g_host_boot_info = bi;
}

void a64_host_set_floor_pre_write_hook(a64_host_hook_fn_t hook) {
  g_host_floor_pre_write_hook = hook;
}

void a64_host_reset_kernel_state(void) {
  memset(g_doms, 0, sizeof(g_doms));
  for (uint32_t c = 0U; c < A64_MAX_CPUS; c++) {
    g_percpu[c].loaded_slot = ST_ND;
    g_percpu[c].cur_dom_dying = 0U;
    g_percpu[c].loaded_gen = 0ULL;
    g_percpu[c].in_dom_syscall = 0U;
  }
  memset(g_snaps, 0, sizeof(g_snaps));
  memset(g_dom_ram_pool, 0, sizeof(g_dom_ram_pool));
  memset(a64_pq_scratch, 0, sizeof(a64_pq_scratch));
  memset(g_host_tlbi_asid_cnt, 0, sizeof(g_host_tlbi_asid_cnt));
  g_host_ipc_wait_blocked_cnt = 0U;
  memset(&g_el1_fatal_fault, 0, sizeof(g_el1_fatal_fault));
  g_health_state = HEALTH_LIVE;
  g_health_dirty = 0U;
  g_next_dom_gen = 1ULL;
  g_boot_flags = G_A64_BOOT_INFO_FLAG_CAPSTONE;
  g_kernel_snapshot_valid = 0U;
  g_sched_lock.locked = 0U;
  g_permit_lock.locked = 0U;
  g_frame_lock.locked = 0U;
  g_floor_advance_busy = 0U;
  g_floor_seq = 0ULL;
  g_floor_state.valid = 0U;
  g_floor_state.active_mirror = 0U;
  g_floor_state.seq = 0ULL;
  g_floor_state.floor_ver = 1ULL;
  g_aosu1_svn = 0U;
  g_host_cpu_id = 0U;
  g_host_floor_pre_write_hook = NULL;
}

int a64_host_dom_ram_is_zero(uint32_t snap_idx) {
  if (snap_idx >= A64_MAX_SNAPS) {
    return 0;
  }
  uint8_t acc = 0U;
  for (uint32_t i = 0U; i < A64_DOM_MAX_PAGES * (uint32_t)A64_PG_SZ; i++) {
    acc |= g_dom_ram_pool[snap_idx][i];
  }
  return acc == 0U;
}

int a64_host_get_snapshot(uint32_t dom_id, const uint8_t **out_elf, uint64_t *out_len) {
  for (uint32_t i = 0U; i < A64_MAX_SNAPS; i++) {
    if (g_snaps[i].valid && g_snaps[i].dom_id == dom_id) {
      if (out_elf != NULL) {
        *out_elf = g_snaps[i].elf;
      }
      if (out_len != NULL) {
        *out_len = g_snaps[i].len;
      }
      return 1;
    }
  }
  return 0;
}

static const a64_boot_info_t *a64_get_boot_info(void) {
  return g_host_boot_info;
}
#else
/* ---- Freestanding zero-FP byte helpers ---- */
void *memcpy(void *dst, const void *src, size_t n) {
  uint8_t *d = (uint8_t *)dst;
  const uint8_t *s = (const uint8_t *)src;
  for (size_t i = 0U; i < n; i++) {
    d[i] = s[i];
  }
  return dst;
}

void *memset(void *dst, int c, size_t n) {
  uint8_t *d = (uint8_t *)dst;
  uint8_t v = (uint8_t)c;
  for (size_t i = 0U; i < n; i++) {
    d[i] = v;
  }
  return dst;
}

static const a64_boot_info_t *a64_get_boot_info(void) {
  return (const a64_boot_info_t *)(uintptr_t)A64_PA_TO_KVA(A64_BOOT_INFO_GPA);
}
#endif

static uint32_t rd_u32_le(const uint8_t *p, uint64_t off) {
  return (uint32_t)p[off] | ((uint32_t)p[off + 1ULL] << 8) |
         ((uint32_t)p[off + 2ULL] << 16) | ((uint32_t)p[off + 3ULL] << 24);
}

static uint64_t rd_u64_le(const uint8_t *p, uint64_t off) {
  return (uint64_t)rd_u32_le(p, off) | ((uint64_t)rd_u32_le(p, off + 4ULL) << 32);
}

static void wr_u32_le(uint8_t *p, uint64_t off, uint32_t v) {
  p[off] = (uint8_t)(v & 0xffU);
  p[off + 1ULL] = (uint8_t)((v >> 8) & 0xffU);
  p[off + 2ULL] = (uint8_t)((v >> 16) & 0xffU);
  p[off + 3ULL] = (uint8_t)((v >> 24) & 0xffU);
}

static inline uint64_t a64_kva_to_pa(const void *p) {
  uint64_t va = (uint64_t)(uintptr_t)p;
  if (va >= A64_KERNEL_VA_BASE) {
    va -= (A64_KERNEL_VA_BASE - A64_RAM_PA_BASE);
  }
  return va & 0x0000fffffffff000ULL;
}

static int a64_dom_state_is_live(uint32_t st) {
  return (st == DS_RUNNABLE || st == DS_RUNNING || st == DS_BLOCKED) ? 1 : 0;
}

static int a64_all_crit_services_ready_locked(void) {
  return (int)aos_a64_all_crit_ready((const uint8_t *)g_doms, sizeof(g_doms));
}

/* Generation-pinned capability check under PermitLock delegating to aos_a64_cap_permit_check. */
static int a64_cap_permit_for_gen(const a64_dom_t *caller, uint64_t expected_gen, uint64_t cap_handle,
                                  uint32_t req_obj, uint32_t req_perm) {
  if (caller == NULL || expected_gen == 0ULL) {
    return 0;
  }
  a64_spin_lock(&g_permit_lock);
  int64_t req_packed = (int64_t)((uint64_t)req_obj | ((uint64_t)req_perm << 32));
  int ok = (int)aos_a64_cap_permit_check((const uint8_t *)caller, sizeof(*caller),
                                         (int64_t)expected_gen, (int64_t)cap_handle, req_packed);
  a64_spin_unlock(&g_permit_lock);
  return ok;
}

int a64_cap_permit(const a64_dom_t *caller, uint64_t cap_handle,
                   uint32_t req_obj, uint32_t req_perm) {
  if (caller == NULL || caller->dom_gen == 0ULL) {
    return 0;
  }
  return a64_cap_permit_for_gen(caller, caller->dom_gen, cap_handle, req_obj, req_perm);
}

/* Validates per-CPU caller slot liveness and exact loaded_gen match under SchedLock,
 * preventing generation-ABA capability confusion when a slot is reaped and reused. */
static int a64_caller_auth_valid(uint32_t cpu, uint32_t caller_slot,
                                 uint64_t *out_gen, uint32_t *out_dom_id) {
  if (caller_slot >= ST_ND) {
    return 0;
  }
  uint64_t lgen = g_percpu[cpu].loaded_gen;
  a64_spin_lock(&g_sched_lock);
  int64_t did = aos_a64_caller_auth_check((const uint8_t *)&g_doms[caller_slot],
                                          sizeof(g_doms[caller_slot]), (int64_t)lgen);
  a64_spin_unlock(&g_sched_lock);
  if (did <= 0LL) {
    return 0;
  }
  if (out_gen != NULL) {
    *out_gen = lgen;
  }
  if (out_dom_id != NULL) {
    *out_dom_id = (uint32_t)did;
  }
  return 1;
}

/* Reads byte range [rel_off, rel_off + len) from active release slot via virtio_mmio_a64.c
 * with strict slot_cap bounds enforcement (zero out-of-slot reads). */
static int a64_slot_read_bytes(uint64_t slot_base_sector, uint64_t slot_cap,
                               uint64_t rel_off, uint64_t len, uint8_t *dst) {
  if (len == 0ULL) {
    return 1;
  }
  if (rel_off > slot_cap || len > slot_cap - rel_off) {
    return 0;
  }
  uint64_t end_rel = rel_off + len;
  uint64_t sec_lo = rel_off / 512ULL;
  uint64_t sec_hi = (end_rel + 511ULL) / 512ULL;
  if (sec_hi * 512ULL > slot_cap) {
    return 0;
  }
  uint8_t chunk[4096];
  uint64_t meta[5] = { 0ULL, 0ULL, rel_off, end_rel, 0ULL };
  for (uint64_t cur_sec = sec_lo; cur_sec < sec_hi; ) {
    uint64_t take_secs = (sec_hi - cur_sec > 8ULL) ? 8ULL : (sec_hi - cur_sec);
    if (a64_virtio_blk_read(A64_VSLOT_RELEASE, slot_base_sector + cur_sec,
                            chunk, (uint32_t)(take_secs * 512ULL)) != 0) {
      return 0;
    }
    meta[0] = cur_sec * 512ULL;
    meta[1] = (cur_sec + take_secs) * 512ULL;
    if (aos_a64_slot_copy_chunk(dst, len, chunk, take_secs * 512ULL,
                                (uint8_t *)meta, sizeof(meta)) < 0LL) {
      return 0;
    }
    cur_sec += take_secs;
  }
  return (meta[4] == len) ? 1 : 0;
}

/* ---- Real AOSFLR1 dual-mirror floor read, CRC32C verification, and atomic commit via virtio_mmio_a64.c ---- */
int a64_floor_mirror_verify(const a64_floor_mirror_t *m) {
  if (m == NULL) {
    return 0;
  }
  int64_t crc = cap_crc32c((const uint8_t *)m, 24ULL, 24LL);
  return (int)aos_a64_floor_mirror_check((const uint8_t *)m, sizeof(*m), crc);
}

int a64_floor_read_dual(a64_floor_state_t *out) {
  if (out == NULL) {
    return -1;
  }
  uint8_t sec0[512];
  uint8_t sec8[512];
  if (a64_virtio_blk_read(A64_VSLOT_FLOOR, A64_FLOOR_MIRROR0_SEC, sec0, 512U) != 0 ||
      a64_virtio_blk_read(A64_VSLOT_FLOOR, A64_FLOOR_MIRROR1_SEC, sec8, 512U) != 0) {
    return -1;
  }
  int64_t crc_in[3] = { cap_crc32c(sec0, 24ULL, 24LL), cap_crc32c(sec8, 24ULL, 24LL), 0LL };
  int rc = (int)aos_a64_floor_select_dual(sec0, 512ULL, sec8, 512ULL,
                                          (uint8_t *)crc_in, sizeof(crc_in));
  if (rc == 0) {
    memcpy(out, crc_in, sizeof(*out));
  }
  return rc;
}

int64_t a64_floor_advance_commit(uint64_t *outcome_out) {
  if (outcome_out != NULL) {
    *outcome_out = A64_OUTCOME_CLEAN_NONE;
  }
  if (__atomic_exchange_n(&g_floor_advance_busy, 1U, __ATOMIC_ACQ_REL) != 0U) {
    return AOS_EBUSY;
  }
  a64_spin_lock(&g_permit_lock);
  a64_spin_lock(&g_sched_lock);
  /* Linearization point under PermitLock -> SchedLock (4-state atomic CAS protocol mirroring
   * x86-64 kcapstone.c: HEALTH_LIVE -> HEALTH_ADVANCING -> HEALTH_COMMITTED / HEALTH_DEGRADED). */
  if (!g_floor_state.valid || !a64_all_crit_services_ready_locked()) {
    a64_spin_unlock(&g_sched_lock);
    a64_spin_unlock(&g_permit_lock);
    __atomic_store_n(&g_floor_advance_busy, 0U, __ATOMIC_RELEASE);
    return AOS_EPERM;
  }
  uint32_t cur_h = __atomic_load_n(&g_health_state, __ATOMIC_SEQ_CST);
  /* NEG-3d: never overshoot g_aosu1_svn; report CLEAN_NONE without issuing any mirror write. */
  if ((uint64_t)g_aosu1_svn <= g_floor_state.floor_ver) {
    uint64_t cur_ver = g_floor_state.floor_ver;
    a64_spin_unlock(&g_sched_lock);
    a64_spin_unlock(&g_permit_lock);
    __atomic_store_n(&g_floor_advance_busy, 0U, __ATOMIC_RELEASE);
    return (cur_h == HEALTH_LIVE || cur_h == HEALTH_COMMITTED) ? (int64_t)cur_ver : AOS_EPERM;
  }
  __atomic_store_n(&g_health_dirty, 0U, __ATOMIC_SEQ_CST);
  uint32_t exp_h = HEALTH_LIVE;
  if (!__atomic_compare_exchange_n(&g_health_state, &exp_h, HEALTH_ADVANCING, 0,
                                   __ATOMIC_SEQ_CST, __ATOMIC_SEQ_CST)) {
    a64_spin_unlock(&g_sched_lock);
    a64_spin_unlock(&g_permit_lock);
    __atomic_store_n(&g_floor_advance_busy, 0U, __ATOMIC_RELEASE);
    return AOS_EPERM;
  }
  uint32_t target_mirror = g_floor_state.active_mirror ^ 1U;
  uint64_t next_seq = g_floor_state.seq + 1ULL;
  uint64_t next_ver = (uint64_t)g_aosu1_svn;
  a64_spin_unlock(&g_sched_lock);
  a64_spin_unlock(&g_permit_lock);

  uint8_t sec[512];
  (void)aos_a64_floor_build_sec(sec, sizeof(sec), (int64_t)next_seq, (int64_t)next_ver);
  int64_t crc = cap_crc32c(sec, 24ULL, 24LL);
  if (crc < 0LL) {
    __atomic_store_n(&g_health_state, HEALTH_DEGRADED, __ATOMIC_SEQ_CST);
    __atomic_store_n(&g_floor_advance_busy, 0U, __ATOMIC_RELEASE);
    return AOS_EINVAL;
  }
  wr_u32_le(sec, 24ULL, (uint32_t)crc);

#ifdef A64_HOST_TEST
  if (g_host_floor_pre_write_hook != NULL) {
    g_host_floor_pre_write_hook();
  }
#endif

  /* H2 TOCTOU gate: recheck HEALTH_ADVANCING && !g_health_dirty && critical services under lock
   * immediately before issuing a64_virtio_blk_write. */
  a64_spin_lock(&g_permit_lock);
  a64_spin_lock(&g_sched_lock);
  if (__atomic_load_n(&g_health_state, __ATOMIC_SEQ_CST) != HEALTH_ADVANCING ||
      __atomic_load_n(&g_health_dirty, __ATOMIC_SEQ_CST) != 0U ||
      !a64_all_crit_services_ready_locked()) {
    __atomic_store_n(&g_health_state, HEALTH_DEGRADED, __ATOMIC_SEQ_CST);
    a64_spin_unlock(&g_sched_lock);
    a64_spin_unlock(&g_permit_lock);
    __atomic_store_n(&g_floor_advance_busy, 0U, __ATOMIC_RELEASE);
    return AOS_EPERM;
  }
  a64_spin_unlock(&g_sched_lock);
  a64_spin_unlock(&g_permit_lock);

  uint64_t target_sec = target_mirror ? A64_FLOOR_MIRROR1_SEC : A64_FLOOR_MIRROR0_SEC;
  int wrc = a64_virtio_blk_write(A64_VSLOT_FLOOR, target_sec, sec, 512U);
  if (wrc != 0 || a64_virtio_blk_flush(A64_VSLOT_FLOOR) != 0) {
    /* A write or post-write flush failure leaves mirror durability indeterminate (the write
     * may already have reached storage); mark HEALTH_DEGRADED and report ISSUED_INDETERMINATE
     * unless the transfer was rejected pre-issue with AOS_ESTALE/AOS_EPERM. */
    __atomic_store_n(&g_health_state, HEALTH_DEGRADED, __ATOMIC_SEQ_CST);
    __atomic_store_n(&g_floor_advance_busy, 0U, __ATOMIC_RELEASE);
    if (wrc == (int)AOS_ESTALE || wrc == (int)AOS_EPERM) {
      return (int64_t)wrc;
    }
    if (outcome_out != NULL) {
      *outcome_out = A64_OUTCOME_ISSUED_INDETERMINATE;
    }
    return AOS_EIO;
  }

  a64_spin_lock(&g_permit_lock);
  a64_spin_lock(&g_sched_lock);
  g_floor_state.active_mirror = target_mirror;
  g_floor_state.seq = next_seq;
  g_floor_state.floor_ver = next_ver;
  __atomic_store_n(&g_floor_seq, next_seq, __ATOMIC_RELEASE);
  if (__atomic_load_n(&g_health_dirty, __ATOMIC_SEQ_CST) != 0U ||
      !a64_all_crit_services_ready_locked()) {
    __atomic_store_n(&g_health_state, HEALTH_DEGRADED, __ATOMIC_SEQ_CST);
  } else {
    uint32_t adv_h = HEALTH_ADVANCING;
    if (!__atomic_compare_exchange_n(&g_health_state, &adv_h, HEALTH_COMMITTED, 0,
                                     __ATOMIC_SEQ_CST, __ATOMIC_SEQ_CST)) {
      __atomic_store_n(&g_health_state, HEALTH_DEGRADED, __ATOMIC_SEQ_CST);
    }
  }
  a64_spin_unlock(&g_sched_lock);
  a64_spin_unlock(&g_permit_lock);
  __atomic_store_n(&g_floor_advance_busy, 0U, __ATOMIC_RELEASE);
  if (outcome_out != NULL) {
    *outcome_out = A64_OUTCOME_COMMITTED;
  }
  return (int64_t)next_ver;
}

/* ---- AOSB1 64-ary chunk Merkle CID using verified cap_aosb1_leaf / cap_aosb1_node leaves ---- */
static int a64_aosb1_merkle_cid(const uint8_t *buf, uint64_t len, uint8_t out[32]) {
  if (len == 0ULL) {
    return cap_aosb1_leaf(buf, 0ULL, out, 32ULL, g_stage1_scratch, 512ULL) == 0LL;
  }
  uint64_t nchunks = (len + 4095ULL) / 4096ULL;
  if (nchunks > 64ULL) {
    return 0;
  }
  for (uint64_t i = 0ULL; i < nchunks; i++) {
    uint64_t off = i * 4096ULL;
    uint64_t clen = (len - off < 4096ULL) ? (len - off) : 4096ULL;
    if (cap_aosb1_leaf(buf + off, clen, g_stage1_cids[i], 32ULL, g_stage1_scratch, 512ULL) != 0LL) {
      return 0;
    }
  }
  if (nchunks == 1ULL) {
    memcpy(out, g_stage1_cids[0], 32U);
    return 1;
  }
  return cap_aosb1_node((const uint8_t *)g_stage1_cids, nchunks * 32ULL,
                        out, 32ULL, g_stage1_scratch, 512ULL) == 0LL;
}

static int a64_store_snapshot(uint32_t dom_id, const uint8_t *img, uint64_t len) {
  if (len == 0ULL || len > A64_MAX_ELF_BYTES) {
    return 0;
  }
  for (uint32_t i = 0U; i < A64_MAX_SNAPS; i++) {
    if (!g_snaps[i].valid) {
      g_snaps[i].dom_id = dom_id;
      g_snaps[i].len = len;
      memcpy(g_snaps[i].elf, img, (size_t)len);
      g_snaps[i].valid = 1U;
      return 1;
    }
  }
  return 0;
}

static const a64_snapshot_t *a64_find_snapshot(uint32_t dom_id, uint32_t *out_idx) {
  for (uint32_t i = 0U; i < A64_MAX_SNAPS; i++) {
    if (g_snaps[i].valid && g_snaps[i].dom_id == dom_id) {
      if (out_idx != NULL) {
        *out_idx = i;
      }
      return &g_snaps[i];
    }
  }
  return NULL;
}

/* ---- Certified EL0 domain bootstrap (init=2, files=3, blk_drv=40, nic_drv=46) & Cut-2 reap ---- */
int64_t a64_spawn_certified_domain(uint32_t dom_id) {
  if (aos_a64_dom_id_allowed((int64_t)dom_id) == 0LL ||
      !__atomic_load_n(&g_kernel_snapshot_valid, __ATOMIC_ACQUIRE)) {
    return AOS_EPERM;
  }
  uint32_t snap_idx = 0U;
  const a64_snapshot_t *sn = a64_find_snapshot(dom_id, &snap_idx);
  if (sn == NULL || elf_hdr_check_a64(sn->elf, sn->len) < 1LL) {
    return AOS_EINVAL;
  }

  a64_spin_lock(&g_sched_lock);
  /* H2: Reject duplicate dom_id (-EEXIST) or select first DS_FREE slot via aos_a64_dom_find_spawn_slot. */
  int64_t s_res = aos_a64_dom_find_spawn_slot((const uint8_t *)g_doms, sizeof(g_doms), (int64_t)dom_id);
  if (s_res < 0LL) {
    a64_spin_unlock(&g_sched_lock);
    return s_res;
  }
  uint32_t slot = (uint32_t)s_res;
  int64_t gen = a64_alloc_dom_gen();
  if (gen < 0LL) {
    a64_spin_unlock(&g_sched_lock);
    return gen;
  }
  uint16_t asid = (uint16_t)(slot + 1U);
  uint64_t l0_pa = 0ULL;
  uint64_t *l3_pt = NULL;
  if (a64_mmu_init_dom_tables(slot, &l0_pa, &l3_pt) != 0) {
    a64_spin_unlock(&g_sched_lock);
    return AOS_ENOMEM;
  }

  /* Map verified EM_AARCH64 PT_LOAD segments in [A64_U_LO, A64_U_ELF_HI) via aos_a64_elf_seg_plan. */
  uint64_t entry_va = rd_u64_le(sn->elf, 24ULL);
  uint16_t phnum = (uint16_t)((uint16_t)sn->elf[56] | ((uint16_t)sn->elf[57] << 8));
  if (entry_va < A64_USER_VA_LO || entry_va >= A64_U_ELF_HI) {
    a64_mmu_clear_dom_tables(slot);
    a64_spin_unlock(&g_sched_lock);
    return AOS_EINVAL;
  }
  uint32_t page_cursor = 0U;
  for (uint16_t i = 0U; i < phnum; i++) {
    uint64_t seg[6] = {0};
    int64_t prc = aos_a64_elf_seg_plan(sn->elf, sn->len, (int64_t)i, (uint8_t *)seg, sizeof(seg));
    if (prc < 0LL) {
      a64_mmu_clear_dom_tables(slot);
      a64_spin_unlock(&g_sched_lock);
      return AOS_EINVAL;
    }
    if (prc == 0LL) {
      continue;
    }
    for (uint64_t pg = seg[3]; pg < seg[4]; pg += A64_PG_SZ) {
      if (page_cursor >= A64_DOM_ELF_MAX_PAGES) {
        a64_mmu_clear_dom_tables(slot);
        a64_spin_unlock(&g_sched_lock);
        return AOS_ENOMEM;
      }
      uint8_t *dst_pg = &g_dom_ram_pool[snap_idx][page_cursor * A64_PG_SZ];
      uint64_t cmeta[4] = { seg[1], seg[0], seg[2], pg };
      if (aos_a64_elf_copy_page(dst_pg, A64_PG_SZ, sn->elf, sn->len,
                                (const uint8_t *)cmeta, sizeof(cmeta)) != 0LL ||
          a64_mmu_map_page(l3_pt, pg, asid, a64_kva_to_pa(dst_pg), (int64_t)seg[5]) != AOS_OK) {
        a64_mmu_clear_dom_tables(slot);
        a64_spin_unlock(&g_sched_lock);
        return AOS_EINVAL;
      }
      page_cursor++;
    }
  }

  /* Map dedicated RW non-exec EL0 heap pages + top stack page. */
  for (uint32_t h = 0U; h <= A64_DOM_HEAP_PAGES; h++) {
    uint64_t pg_va = (h < A64_DOM_HEAP_PAGES)
                       ? (A64_U_HEAP_LO + (uint64_t)h * A64_PG_SZ) : A64_U_STACK_PG_VA;
    uint32_t pool_pg = (h < A64_DOM_HEAP_PAGES)
                         ? (A64_DOM_ELF_MAX_PAGES + h) : (A64_DOM_MAX_PAGES - 1U);
    uint8_t *pg_ptr = &g_dom_ram_pool[snap_idx][pool_pg * A64_PG_SZ];
    memset(pg_ptr, 0, A64_PG_SZ);
    if (a64_mmu_map_page(l3_pt, pg_va, asid, a64_kva_to_pa(pg_ptr),
                         A64_PTE_F_USER | A64_PTE_F_W) != AOS_OK) {
      a64_mmu_clear_dom_tables(slot);
      a64_spin_unlock(&g_sched_lock);
      return AOS_EINVAL;
    }
  }

  uint64_t dargs[10] = {
    (uint64_t)dom_id,
    (uint64_t)((dom_id == A64_DOM_BLK || dom_id == A64_DOM_FILES) ? 1U : 0U),
    (uint64_t)snap_idx,
    (uint64_t)asid,
    (uint64_t)(page_cursor + A64_DOM_HEAP_PAGES + 1U),
    (uint64_t)gen,
    l0_pa,
    entry_va,
    A64_U_HI - 16ULL,
    (uint64_t)(uintptr_t)l3_pt
  };
  (void)aos_a64_dom_init_record((uint8_t *)&g_doms[slot], sizeof(g_doms[slot]),
                                (const uint8_t *)dargs, sizeof(dargs));
  if (dom_id == A64_DOM_BLK) {
    a64_virtio_bind_owner(A64_VSLOT_RELEASE, (int32_t)slot, (uint64_t)gen);
  } else if (dom_id == A64_DOM_NIC) {
    a64_virtio_bind_owner(A64_VSLOT_NET, (int32_t)slot, (uint64_t)gen);
  }

  a64_spin_unlock(&g_sched_lock);
  return (int64_t)(((uint64_t)slot << 52) | (uint64_t)gen);
}

static void a64_scrub_pa_list(const uint64_t *pas, int64_t cnt) {
  for (int64_t i = 0LL; i < cnt; i++) {
    if (pas[i] != 0ULL) {
      memset((void *)(uintptr_t)A64_PA_TO_KVA(pas[i]), 0, A64_PG_SZ);
    }
  }
}

/* H2: Real Cut-2 slot reclamation: requires DS_DYING with zero loaded CPUs and zero inflight moves,
 * clears capabilities & 4-level TTBR0 tables, invalidates ASID via a64_tlbi_asid(slot), purges
 * peer queues/replies & scrubs all backing RAM/moved pages, and returns slot to DS_FREE. */
int a64_domain_reap_cut2(uint32_t slot) {
  if (slot >= ST_ND) {
    return (int)AOS_EINVAL;
  }
  a64_spin_lock(&g_frame_lock);
  a64_spin_lock(&g_permit_lock);
  a64_spin_lock(&g_sched_lock);
  a64_dom_t *d = &g_doms[slot];
  if (!d->used || d->d_state != DS_DYING) {
    a64_spin_unlock(&g_sched_lock);
    a64_spin_unlock(&g_permit_lock);
    a64_spin_unlock(&g_frame_lock);
    return (int)AOS_EINVAL;
  }
  if (d->loaded_cpu_mask != 0ULL || d->move_inflight_cnt != 0U) {
    a64_spin_unlock(&g_sched_lock);
    a64_spin_unlock(&g_permit_lock);
    a64_spin_unlock(&g_frame_lock);
    return (int)AOS_EBUSY;
  }
  uint32_t snap_idx = d->snap_idx;
  uint32_t old_dom_id = d->dom_id;
  uint64_t old_dom_gen = d->dom_gen;
  uint32_t cur_cpu = a64_cpu_id();
  uint64_t tlb_sgi_mask = 0ULL;
  if (old_dom_id == A64_DOM_BLK) {
    a64_virtio_bind_owner(A64_VSLOT_RELEASE, A64_OWNER_NONE, 0ULL);
  } else if (old_dom_id == A64_DOM_NIC) {
    a64_virtio_bind_owner(A64_VSLOT_NET, A64_OWNER_NONE, 0ULL);
  }
  for (uint32_t m = 0U; m < 8U; m++) {
    if (d->move_slot_state[m] != MOVE_SLOT_FREE && d->move_slot_pa[m] != 0ULL) {
      memset((void *)(uintptr_t)A64_PA_TO_KVA(d->move_slot_pa[m]), 0, A64_PG_SZ);
    }
  }
  if (d->l3_pt != NULL) {
    for (uint64_t va = A64_U_HEAP_LO; va < A64_U_HEAP_HI; va += A64_PG_SZ) {
      uint64_t pte = __atomic_load_n(&d->l3_pt[(uint32_t)((va - A64_U_LO) >> 12)], __ATOMIC_ACQUIRE);
      if (a64_pte_classify((int64_t)pte) == 1LL && (pte & 0x0000fffffffff000ULL) != 0ULL) {
        memset((void *)(uintptr_t)A64_PA_TO_KVA(pte & 0x0000fffffffff000ULL), 0, A64_PG_SZ);
      }
    }
  }
  a64_mmu_clear_dom_tables(slot);
  a64_tlbi_asid(slot);

  /* Purge stale replies (preventing stale-gen reply hijacking after slot reuse) and compact
   * queued ghost requests from this reaped domain across all peer domains. */
  uint64_t dead_sw = (old_dom_id != 0U && old_dom_gen != 0ULL)
                       ? A64_IPC_SRC_PACK(old_dom_id, old_dom_gen) : 0ULL;
  uint64_t scrub_buf[40];
  for (uint32_t j = 0U; j < ST_ND; j++) {
    if (j == slot || !g_doms[j].used) {
      continue;
    }
    int64_t sc = aos_a64_reap_purge_peer((uint8_t *)&g_doms[j], sizeof(g_doms[j]),
                                         (int64_t)slot, (int64_t)dead_sw,
                                         (uint8_t *)scrub_buf, sizeof(scrub_buf));
    a64_scrub_pa_list(scrub_buf, sc);
  }

  if (snap_idx < A64_MAX_SNAPS) {
    /* Tombstone peer L3 mappings and clear pending move_slot PAs pointing into this RAM pool
     * before zeroing g_dom_ram_pool[snap_idx] to prevent cross-domain use-after-free (UAF). */
    uint64_t pool_lo = a64_kva_to_pa(&g_dom_ram_pool[snap_idx][0]);
    uint64_t pool_hi = pool_lo + (uint64_t)A64_DOM_MAX_PAGES * A64_PG_SZ;
    for (uint32_t j = 0U; j < ST_ND; j++) {
      if (j != slot && g_doms[j].used && g_doms[j].l3_pt != NULL) {
        int unmapped_any = 0;
        for (uint64_t va = A64_U_HEAP_LO; va < A64_U_HEAP_HI; va += A64_PG_SZ) {
          uint64_t pte = __atomic_load_n(&g_doms[j].l3_pt[(uint32_t)((va - A64_U_LO) >> 12)], __ATOMIC_ACQUIRE);
          uint64_t pa = pte & 0x0000fffffffff000ULL;
          if (a64_pte_classify((int64_t)pte) == 1LL && pa >= pool_lo && pa < pool_hi) {
            (void)a64_mmu_tombstone_page(g_doms[j].l3_pt, va, g_doms[j].asid);
            unmapped_any = 1;
          }
        }
        if (unmapped_any) {
          tlb_sgi_mask |= (g_doms[j].loaded_cpu_mask & ~(1ULL << cur_cpu));
        }
      }
      int64_t psc = aos_a64_reap_scrub_pool_slots((uint8_t *)&g_doms[j], sizeof(g_doms[j]),
                                                  (int64_t)pool_lo, (int64_t)pool_hi,
                                                  (uint8_t *)scrub_buf, 64ULL);
      a64_scrub_pa_list(scrub_buf, psc);
    }
    memset(g_dom_ram_pool[snap_idx], 0, A64_DOM_MAX_PAGES * A64_PG_SZ);
  }
  int64_t next_gen = a64_alloc_dom_gen();
  memset(d, 0, sizeof(*d));
  d->d_state = DS_FREE;
  a64_spin_unlock(&g_sched_lock);
  a64_spin_unlock(&g_permit_lock);
  a64_spin_unlock(&g_frame_lock);
  if (tlb_sgi_mask != 0ULL) {
    a64_gicv3_send_sgi0(tlb_sgi_mask);
  }
  return (next_gen < 0LL) ? (int)AOS_ENOMEM : 0;
}

static void a64_reap_all_dying_slots(void) {
  for (uint32_t s = 0U; s < ST_ND; s++) {
    if (g_doms[s].used && g_doms[s].d_state == DS_DYING &&
        g_doms[s].loaded_cpu_mask == 0ULL && g_doms[s].move_inflight_cnt == 0U) {
      (void)a64_domain_reap_cut2(s);
    }
  }
}

/* ---- Stage-1 C-PQ1 Hybrid Post-Quantum Verification (Ed25519 + FIPS 204 ML-DSA-65 + cap_hybrid_sig_count) ---- */
int64_t a64_stage1_verify_hybrid_pq(const uint8_t aosu1_hash[32],
                                    const uint8_t *sig_buf, uint64_t sig_buf_len,
                                    uint64_t *out_n_valid) {
  if (out_n_valid != NULL) {
    *out_n_valid = 0ULL;
  }
  if (aosu1_hash == NULL) {
    return A64_SIGBLK_ERR_FRAME;
  }
  int64_t f_rc = a64_sigblk_check_framing_and_order(sig_buf, sig_buf_len);
  if (f_rc != A64_SIGBLK_OK) {
    return f_rc;
  }
  uint8_t sig_cnt = sig_buf[0];
  uint8_t stmt[A64_SIGBLK_STMT_BYTES];
  a64_sigblk_build_stmt(aosu1_hash, stmt);

  uint64_t h_args[3U + A64_SIGBLK_MAX_ENTRIES * 5U];
  memset(h_args, 0, sizeof(h_args));
  h_args[0] = 1ULL;
  h_args[1] = (uint64_t)sig_cnt;
  h_args[2] = (uint64_t)A64_THR_RELEASE;

  uint64_t n_valid = 0ULL;
  uint64_t prev_ord = 0ULL;
  int saw_ed_fail = 0;
  int saw_pq_fail = 0;
  for (uint32_t i = 0U; i < (uint32_t)sig_cnt; i++) {
    const uint8_t *ent = sig_buf + 1U + (uint64_t)i * A64_SIGBLK_ENTRY_BYTES;
    uint64_t ord_id = a64_sigblk_next_ordinal(sig_buf, i, prev_ord);
    prev_ord = ord_id;
    uint64_t is_known = 0ULL;
    uint64_t is_rel = 0ULL;
    int64_t ed_ok = 0LL;
    int64_t pq_ok = 0LL;
    a64_sigblk_classify_key(ent, CAP_A64_AOST1_KEY_ID, CAP_A64_AOST1_PLAT_KEY_ID,
                            &is_known, &is_rel);
    if (is_known == 1ULL && is_rel == 1ULL) {
      uint8_t pksig[96];
      memcpy(pksig, CAP_A64_AOST1_ED_PK, 32U);
      memcpy(pksig + 32U, ent + 32U, 64U);
      if (cap_ed25519_verify(pksig, 96ULL, stmt, A64_SIGBLK_STMT_BYTES,
                             g_stage1_scratch, sizeof(g_stage1_scratch)) == 1LL) {
        ed_ok = 1LL;
      } else {
        saw_ed_fail = 1;
      }
      a64_sigblk_build_pq_input(stmt, ent + 96U, g_stage1_pq_msg_sig);
      if (cap_mldsa65_verify(CAP_A64_AOST1_ML_PK, A64_MLDSA65_PK_BYTES,
                             g_stage1_pq_msg_sig, sizeof(g_stage1_pq_msg_sig),
                             a64_pq_scratch, sizeof(a64_pq_scratch)) == 0LL) {
        pq_ok = 1LL;
      } else {
        saw_pq_fail = 1;
      }
      if (ed_ok != 0LL && pq_ok != 0LL) {
        n_valid++;
      }
    }
    int64_t rflags = (int64_t)is_known | ((int64_t)is_rel << 1) | (ed_ok << 2) | (pq_ok << 3);
    (void)aos_a64_sigblk_pack_row((uint8_t *)h_args, sizeof(h_args), (int64_t)i, (int64_t)ord_id, rflags);
  }

  int64_t admit = cap_hybrid_sig_count((const uint8_t *)h_args, 24ULL + (uint64_t)sig_cnt * 40ULL);
  int64_t rc = a64_sigblk_finalize_rc(admit, saw_pq_fail, saw_ed_fail);
  if (rc == A64_SIGBLK_OK && out_n_valid != NULL) {
    *out_n_valid = n_valid;
  }
  return rc;
}

/* ---- Full CAPSTONE-A64-V1 Stage-1 Boot Verification (zero duplicate crypto/parser/MMIO in C) ---- */
int a64_capstone_stage1_verify(void) {
  if (!a64_virtio_topology_valid() || a64_virtio_stage1_dma_quarantined()) {
    return -1;
  }
  const a64_boot_info_t *bi = a64_get_boot_info();
  if (bi == NULL || aos_a64_boot_info_check((const uint8_t *)bi, sizeof(*bi)) != 1LL) {
    return -1;
  }
  g_boot_flags = bi->flags;

  /* 1. Read & verify AOSFLR1 dual-mirror floor via virtio_mmio_a64.c (bound slot 2, INTID 50). */
  if (a64_floor_read_dual(&g_floor_state) != 0) {
    return -2;
  }
  __atomic_store_n(&g_floor_seq, g_floor_state.seq, __ATOMIC_RELEASE);

  /* 2. Read dual-mirror AOSC and verify via cap_aosc_valid / aos_a64_aosc_select / cap_aosc_check. */
  if (a64_virtio_blk_read(A64_VSLOT_RELEASE, 0ULL, g_stage1_aosc_buf, 8192U) != 0) {
    return -3;
  }
  int64_t aosc_off = aos_a64_aosc_select(g_stage1_aosc_buf, sizeof(g_stage1_aosc_buf),
                                         cap_aosc_valid(g_stage1_aosc_buf, 128ULL),
                                         cap_aosc_valid(g_stage1_aosc_buf + 4096U, 128ULL));
  if (aosc_off < 0LL) {
    return (int)aosc_off;
  }
  const uint8_t *aosc = g_stage1_aosc_buf + (uint64_t)aosc_off;
  int64_t active_slot = cap_aosc_check(aosc, 128ULL);
  if (active_slot != 0LL && active_slot != 1LL) {
    return -6;
  }
  uint64_t slot_base_sec = (active_slot == 0LL) ? A64_SLOT_A_SECTOR : A64_SLOT_B_SECTOR;
  uint64_t slot_cap = (active_slot == 0LL) ? A64_SLOT_A_CAP : A64_SLOT_B_CAP;
  const uint8_t *aosc_release_digest = aosc + ((active_slot == 0LL) ? 32U : 64U);

  /* 3. Incremental pre-auth AOSSLOT1 frame check via cap_aosslot1_frame_check. */
  uint8_t sec0[512];
  if (a64_virtio_blk_read(A64_VSLOT_RELEASE, slot_base_sec, sec0, 512U) != 0) {
    return -7;
  }
  uint32_t n1 = rd_u32_le(sec0, 8ULL);
  uint8_t frame20[20];
  memcpy(frame20, sec0, 8U);
  wr_u32_le(frame20, 8ULL, n1);
  wr_u32_le(frame20, 12ULL, 0U);
  wr_u32_le(frame20, 16ULL, 0U);
  if (cap_aosslot1_frame_check(frame20, 20ULL, (int64_t)slot_cap) < 0LL || n1 == 0U || n1 > 65536U) {
    return -8;
  }
  uint64_t want1 = (uint64_t)n1 + 4ULL;
  uint64_t from_sec0 = (want1 < 500ULL) ? want1 : 500ULL;
  memcpy(g_stage1_aosu1_buf, sec0 + 12U, (size_t)from_sec0);
  if (want1 > from_sec0 &&
      !a64_slot_read_bytes(slot_base_sec, slot_cap, 12ULL + from_sec0,
                           want1 - from_sec0, g_stage1_aosu1_buf + from_sec0)) {
    return -9;
  }
  uint32_t n2 = rd_u32_le(g_stage1_aosu1_buf, (uint64_t)n1);
  wr_u32_le(frame20, 12ULL, n2);
  if (cap_aosslot1_frame_check(frame20, 20ULL, (int64_t)slot_cap) < 0LL || n2 == 0U || n2 > 54481U) {
    return -10;
  }
  if (!a64_slot_read_bytes(slot_base_sec, slot_cap, 16ULL + (uint64_t)n1,
                           (uint64_t)n2 + 4ULL, g_stage1_sig_buf)) {
    return -11;
  }
  uint32_t n3 = rd_u32_le(g_stage1_sig_buf, (uint64_t)n2);
  wr_u32_le(frame20, 16ULL, n3);
  int64_t payload_base = cap_aosslot1_frame_check(frame20, 20ULL, (int64_t)slot_cap);
  if (payload_base < 0LL || n3 != 0U) {
    return -12;
  }

  /* 4. Verify sha256(AOSU1_wire) == AOSC.release_{a|b} and SIG-HYBRID-1 (Ed25519 + ML-DSA-65). */
  uint8_t aosu1_hash[32];
  if (cap_sha256(g_stage1_aosu1_buf, (uint64_t)n1, aosu1_hash, 32ULL, g_stage1_scratch, 512ULL) != 0LL ||
      aos_a64_memeq32(aosu1_hash, 32ULL, aosc_release_digest, 32ULL) != 1LL) {
    return -13;
  }
  uint64_t n_valid = 0ULL;
  int64_t sig_rc = a64_stage1_verify_hybrid_pq(aosu1_hash, g_stage1_sig_buf, (uint64_t)n2, &n_valid);
  if (sig_rc != 0LL) {
    return (int)sig_rc;
  }

  /* 5. Validate AOSU1 manifest, pack cap_ba_release_admit vector, check kernel_cid & 6 policy digests. */
  uint8_t ctx48[48];
  memcpy(ctx48, bi->kernel_sha256, 32U);
  memcpy(ctx48 + 32U, &g_floor_state.floor_ver, 8U);
  memcpy(ctx48 + 40U, &n_valid, 8U);
  uint64_t ba_pack[22];
  int64_t u_rc = aos_a64_aosu1_check_and_pack(g_stage1_aosu1_buf, (uint64_t)n1,
                                              ctx48, sizeof(ctx48),
                                              (uint8_t *)ba_pack, sizeof(ba_pack));
  if (u_rc != 0LL) {
    return (int)u_rc;
  }
  if (cap_ba_release_admit((const uint8_t *)ba_pack, 144ULL) != 1LL) {
    return -21;
  }
  uint64_t region_len = slot_cap - (uint64_t)payload_base;
  int64_t ds_rc = aos_a64_aosu1_check_digests_and_sizes(g_stage1_aosu1_buf, (uint64_t)n1,
                                                        bi->kernel_sha256, 32ULL, (int64_t)region_len);
  if (ds_rc != 0LL) {
    return (int)ds_rc;
  }
  uint32_t rel_svn = (uint32_t)ba_pack[18];
  uint64_t kernel_sz = ba_pack[19];
  uint64_t init_sz = ba_pack[20];
  uint16_t app_cnt = (uint16_t)ba_pack[21];

  /* 6. Verify init (2) ELF via AOSB1 Merkle CID + elf_hdr_check_a64 and store kernel snapshot. */
  memset(g_snaps, 0, sizeof(g_snaps));
  if (!a64_slot_read_bytes(slot_base_sec, slot_cap, (uint64_t)payload_base + kernel_sz,
                           init_sz, g_stage1_verify_buf)) {
    return -25;
  }
  uint8_t got_cid[32];
  if (!a64_aosb1_merkle_cid(g_stage1_verify_buf, init_sz, got_cid) ||
      aos_a64_memeq32(got_cid, 32ULL, g_stage1_aosu1_buf + 91U, 32ULL) != 1LL) {
    return -26;
  }
  if (elf_hdr_check_a64(g_stage1_verify_buf, init_sz) < 1LL) {
    return -27;
  }
  if (!a64_store_snapshot(A64_DOM_INIT, g_stage1_verify_buf, init_sz)) {
    return -28;
  }

  /* 7. Verify all CAPSTONE-A64-V1 SysBundleRefs (blk_drv=40, files=3, nic_drv=46). */
  uint64_t ap = 389ULL;
  uint64_t expect_off = kernel_sz + init_sz;
  uint64_t seen_mask = 0ULL;
  for (uint16_t i = 0U; i < app_cnt; i++) {
    uint64_t bmeta[6] = { ap, expect_off, region_len, sizeof(g_stage1_verify_buf), 0ULL, 0ULL };
    int64_t brc = aos_a64_aosu1_next_bundle(g_stage1_aosu1_buf, (uint64_t)n1,
                                            (uint8_t *)bmeta, sizeof(bmeta));
    if (brc != 0LL) {
      return (int)brc;
    }
    uint64_t slen = bmeta[0];
    const uint8_t *aid = g_stage1_aosu1_buf + bmeta[1];
    const uint8_t *aosa1_dig = g_stage1_aosu1_buf + bmeta[2];
    uint64_t boff = bmeta[3];
    uint64_t blen = bmeta[4];
    ap = bmeta[5];
    expect_off += blen;
    if (!a64_slot_read_bytes(slot_base_sec, slot_cap, (uint64_t)payload_base + boff,
                             blen, g_stage1_verify_buf)) {
      return -32;
    }
    uint32_t aosa1_len = rd_u32_le(g_stage1_verify_buf, 0ULL);
    if (aosa1_len == 0U || aosa1_len > 4096U || 4ULL + (uint64_t)aosa1_len > blen) {
      return -33;
    }
    const uint8_t *aosa1_wire = g_stage1_verify_buf + 4U;
    uint8_t aosa1_hash[32];
    if (cap_sha256(aosa1_wire, (uint64_t)aosa1_len, aosa1_hash, 32ULL, g_stage1_scratch, 512ULL) != 0LL ||
        aos_a64_memeq32(aosa1_hash, 32ULL, aosa1_dig, 32ULL) != 1LL) {
      return -34;
    }
    uint8_t ent_out[40];
    int64_t dom_rc = aos_a64_parse_aosa1_svc(aosa1_wire, (uint64_t)aosa1_len, aid, slen,
                                             ent_out, sizeof(ent_out));
    if (dom_rc == -35LL) {
      return -35;
    }
    uint64_t ent_sz = rd_u64_le(ent_out, 32ULL);
    if (4ULL + (uint64_t)aosa1_len + ent_sz != blen) {
      return -35;
    }
    if (dom_rc < 0LL || dom_rc >= 64LL || (seen_mask & (1ULL << (uint64_t)dom_rc)) != 0ULL) {
      return -36;
    }
    seen_mask |= (1ULL << (uint64_t)dom_rc);
    const uint8_t *ent_elf = g_stage1_verify_buf + 4U + aosa1_len;
    if (!a64_aosb1_merkle_cid(ent_elf, ent_sz, got_cid) ||
        aos_a64_memeq32(got_cid, 32ULL, ent_out, 32ULL) != 1LL ||
        elf_hdr_check_a64(ent_elf, ent_sz) < 1LL ||
        !a64_store_snapshot((uint32_t)dom_rc, ent_elf, ent_sz)) {
      return -37;
    }
  }
  int64_t trc = aos_a64_aosu1_check_tail(g_stage1_aosu1_buf, (uint64_t)n1,
                                         (int64_t)ap, (int64_t)seen_mask);
  if (trc != 0LL) {
    return (int)trc;
  }

  /* H3: Reset release VirtIO-Blk device and scrub kernel-only Stage-1 DMA aperture before handoff to blk_drv. */
  if (a64_virtio_stage1_handoff_blk() != 0) {
    return -42;
  }

  g_aosu1_svn = rel_svn;
  __atomic_store_n(&g_kernel_snapshot_valid, 1U, __ATOMIC_RELEASE);
  return (a64_spawn_certified_domain(A64_DOM_INIT) >= 0LL) ? 0 : -41;
}

/* Scheduler dispatch helper: reaps quiescent DS_DYING slots, selects a DS_RUNNABLE domain,
 * binds loaded_slot/gen, activates its TTBR0_EL1, and enters EL0. */
static int a64_try_dispatch_next(uint32_t cpu) {
  a64_reap_all_dying_slots();
  uint64_t ctx[4] = {0};
  a64_spin_lock(&g_sched_lock);
  int64_t s = aos_a64_sched_pick_runnable((uint8_t *)g_doms, sizeof(g_doms),
                                          (int64_t)cpu, (uint8_t *)ctx, sizeof(ctx));
  if (s >= 0LL) {
    g_percpu[cpu].loaded_slot = (uint32_t)s;
    g_percpu[cpu].loaded_gen = ctx[0];
    g_percpu[cpu].cur_dom_dying = 0U;
    a64_spin_unlock(&g_sched_lock);
    a64_ttbr0_activate(ctx[1], (uint16_t)(s + 1LL));
    a64_enter_el0(ctx[2], ctx[3]);
    return 1;
  }
  a64_spin_unlock(&g_sched_lock);
  return 0;
}

void a64_idle_el1(void) {
#ifdef A64_HOST_TEST
  (void)a64_try_dispatch_next(a64_cpu_id());
#else
  a64_el1_enable_irq_pan();
  uint32_t cpu = a64_cpu_id();
  for (;;) {
    if (!a64_try_dispatch_next(cpu)) {
      a64_el1_wfi();
    }
  }
#endif
}

/* EL0 synchronous exception dispatcher: only EC==0x15 with imm16==0 enters a64_handle_svc;
 * all other EL0 sync faults terminate the domain via cut1_end_locked, switch TTBR0_EL1 to idle,
 * invalidate the retiring ASID, reap if quiescent, and redirect to a64_idle_el1_trampoline. */
void a64_handle_el0_sync(a64_trap_frame_t *tf, uint64_t esr) {
  if (((esr >> 26) & 0x3fULL) == 0x15ULL && (esr & 0xffffULL) == 0ULL) {
    a64_handle_svc(tf, esr);
    return;
  }
  uint32_t cpu = a64_cpu_id();
  uint32_t caller_slot = g_percpu[cpu].loaded_slot;
  uint64_t caller_gen = g_percpu[cpu].loaded_gen;
  a64_spin_lock(&g_sched_lock);
  (void)cut1_end_locked(caller_slot, caller_gen);
  if (caller_slot < ST_ND) {
    g_doms[caller_slot].loaded_cpu_mask &= ~(1ULL << cpu);
  }
  g_percpu[cpu].cur_dom_dying = 1U;
  g_percpu[cpu].loaded_slot = ST_ND;
  g_percpu[cpu].loaded_gen = 0ULL;
  a64_spin_unlock(&g_sched_lock);
  a64_mmu_switch_ttbr0_idle();
  if (caller_slot < ST_ND) {
    a64_tlbi_asid(caller_slot);
    (void)a64_domain_reap_cut2(caller_slot);
  }
  /* Redirect ERET back into EL1h idle trampoline with SPSR_EL1.PAN set (L1+L2). */
  tf->elr_el1 = (uint64_t)(uintptr_t)a64_idle_el1_trampoline;
  tf->spsr_el1 = A64_SPSR_EL1H_PAN;
}

/* Lock-free fatal EL1 synchronous fault handler (Opus L-8a): marks HEALTH_DEGRADED atomically,
 * preserves first fault metadata against re-entrancy, switches TTBR0_EL1 to idle, and halts. */
void a64_el1_fatal_fault(uint64_t esr, uint64_t far, uint64_t elr) {
  __atomic_store_n(&g_health_dirty, 1U, __ATOMIC_SEQ_CST);
  __atomic_store_n(&g_health_state, HEALTH_DEGRADED, __ATOMIC_SEQ_CST);
  if (__atomic_exchange_n(&g_el1_fatal_fault.occurred, 1U, __ATOMIC_ACQ_REL) != 0U) {
    a64_el1_wfe_halt();
    return;
  }
  __atomic_store_n(&g_el1_fatal_fault.esr, esr, __ATOMIC_RELAXED);
  __atomic_store_n(&g_el1_fatal_fault.far, far, __ATOMIC_RELAXED);
  __atomic_store_n(&g_el1_fatal_fault.elr, elr, __ATOMIC_RELAXED);
  __atomic_store_n(&g_el1_fatal_fault.cpu_id, a64_cpu_id(), __ATOMIC_RELAXED);
  a64_mmu_switch_ttbr0_idle();
  a64_el1_psci_system_off();
}

/* Unified lock-protected IPC send (message-only and M2+L-8c EL0 heap page move) enforcing
 * closed-world route permissions, reply-bit consistency, g_frame_lock -> g_sched_lock order,
 * and loaded_gen != 0 ABA checks via MIR-verified Typed Alien-S IPC leaves. */
static int64_t a64_ipc_send(uint32_t cpu, uint32_t caller_slot, uint64_t dst_dom_id,
                            uint64_t msg, uint64_t page_va, uint64_t flags) {
  int is_move = ((flags & A64_IPC_F_MOVE_PAGE) != 0ULL) ? 1 : 0;
  int is_reply = ((flags & A64_IPC_F_REPLY) != 0ULL) ? 1 : 0;
  if (caller_slot >= ST_ND) {
    return is_move ? AOS_EFAULT : AOS_EPERM;
  }
  int64_t chk = aos_a64_ipc_check_send_args((int64_t)dst_dom_id, (int64_t)msg,
                                            (int64_t)page_va, (int64_t)flags);
  if (chk != AOS_OK) {
    return chk;
  }

  a64_spin_lock(&g_frame_lock);
  a64_spin_lock(&g_sched_lock);
  a64_dom_t *caller = &g_doms[caller_slot];
  if (!caller->used || !a64_dom_state_is_live(caller->d_state) || caller->ipc_closed != 0U ||
      (is_move && caller->l3_pt == NULL) ||
      caller->dom_id == 0U || caller->dom_id > A64_IPC_SRC_DOM_MASK ||
      caller->dom_gen == 0ULL || caller->dom_gen > A64_MAX_DOM_GEN ||
      g_percpu[cpu].loaded_gen == 0ULL || g_percpu[cpu].loaded_gen != caller->dom_gen) {
    int64_t err = (is_move && caller->l3_pt == NULL && caller->used &&
                   a64_dom_state_is_live(caller->d_state) && caller->ipc_closed == 0U &&
                   caller->dom_id != 0U && caller->dom_id <= A64_IPC_SRC_DOM_MASK &&
                   caller->dom_gen != 0ULL && caller->dom_gen <= A64_MAX_DOM_GEN &&
                   g_percpu[cpu].loaded_gen != 0ULL && g_percpu[cpu].loaded_gen == caller->dom_gen)
                    ? AOS_EFAULT : AOS_ESTALE;
    a64_spin_unlock(&g_sched_lock);
    a64_spin_unlock(&g_frame_lock);
    return err;
  }

  uint64_t moved_pa = 0ULL;
  if (is_move) {
    uint64_t cur_pte = __atomic_load_n(&caller->l3_pt[(uint32_t)((page_va - A64_U_LO) >> 12)],
                                       __ATOMIC_ACQUIRE);
    int64_t prc = aos_a64_check_el0_rw_pte((int64_t)cur_pte, a64_pte_classify((int64_t)cur_pte), 0LL);
    if (prc != AOS_OK) {
      a64_spin_unlock(&g_sched_lock);
      a64_spin_unlock(&g_frame_lock);
      return prc;
    }
    moved_pa = cur_pte & 0x0000fffffffff000ULL;
  }

  uint32_t dst_slot = ST_ND;
  uint32_t dst_ms = A64_IPC_NO_MOVE_SLOT;
  if (dst_dom_id != 0ULL) {
    if (aos_a64_ipc_route_allowed((int64_t)caller->dom_id, (int64_t)dst_dom_id, (int64_t)is_reply) != 1LL) {
      a64_spin_unlock(&g_sched_lock);
      a64_spin_unlock(&g_frame_lock);
      return AOS_EPERM;
    }
    int64_t dres = aos_a64_ipc_find_dst((const uint8_t *)g_doms, sizeof(g_doms),
                                        (int64_t)caller_slot, (int64_t)dst_dom_id, (int64_t)flags);
    if (dres < 0LL) {
      a64_spin_unlock(&g_sched_lock);
      a64_spin_unlock(&g_frame_lock);
      return dres;
    }
    dst_slot = (uint32_t)(dres & 0xffLL);
    dst_ms = (uint32_t)((dres >> 8) & 0xffLL);
  }

  uint64_t others = 0ULL;
  if (is_move) {
    int64_t src_ms = aos_a64_ipc_find_free_ms((const uint8_t *)caller, sizeof(*caller));
    if (src_ms < 0LL) {
      a64_spin_unlock(&g_sched_lock);
      a64_spin_unlock(&g_frame_lock);
      return src_ms;
    }
    caller->move_slot_state[src_ms] = MOVE_SLOT_RESERVED;
    caller->move_slot_owner_gen[src_ms] = caller->dom_gen;
    caller->move_slot_pa[src_ms] = moved_pa;
    caller->move_slot_va[src_ms] = page_va;
    caller->move_inflight_cnt++;
    int64_t trc = a64_mmu_tombstone_page(caller->l3_pt, page_va, caller->asid);
    caller->move_slot_state[src_ms] = MOVE_SLOT_FREE;
    caller->move_slot_owner_gen[src_ms] = 0ULL;
    caller->move_slot_pa[src_ms] = 0ULL;
    caller->move_slot_va[src_ms] = 0ULL;
    caller->move_inflight_cnt--;
    if (trc != AOS_OK) {
      a64_spin_unlock(&g_sched_lock);
      a64_spin_unlock(&g_frame_lock);
      return trc;
    }
    if (dst_slot < ST_ND && dst_ms < 8U) {
      a64_dom_t *dst = &g_doms[dst_slot];
      dst->move_slot_state[dst_ms] = MOVE_SLOT_PUBLISHED;
      dst->move_slot_owner_gen[dst_ms] = dst->dom_gen;
      dst->move_slot_pa[dst_ms] = moved_pa;
      dst->move_slot_va[dst_ms] = page_va;
    } else {
      /* Unaddressed move: scrub and release immediately so the page is never silently leaked. */
      memset((void *)(uintptr_t)A64_PA_TO_KVA(moved_pa), 0, A64_PG_SZ);
    }
    others = caller->loaded_cpu_mask & ~(1ULL << cpu);
  }

  int64_t rc = AOS_OK;
  if (dst_slot < ST_ND) {
    a64_ipc_entry_t ent = { msg, A64_IPC_SRC_PACK(caller->dom_id, caller->dom_gen), (uint8_t)dst_ms, {0} };
    rc = aos_a64_ipc_deliver_locked((uint8_t *)&g_doms[dst_slot], sizeof(g_doms[dst_slot]),
                                    (const uint8_t *)&ent, sizeof(ent),
                                    is_reply ? (int64_t)caller_slot : -1LL);
  }
  a64_spin_unlock(&g_sched_lock);
  a64_spin_unlock(&g_frame_lock);
  if (others != 0ULL) {
    a64_gicv3_send_sgi0(others);
  }
  if (rc == AOS_OK) {
    a64_cpu_sev();
  }
  return rc;
}

static uint64_t a64_ipc_pick_rx_va_locked(const a64_dom_t *caller, uint64_t hint_va, uint64_t orig_va) {
  if (caller == NULL || caller->l3_pt == NULL) {
    return 0ULL;
  }
  uint64_t cands[2] = { hint_va, orig_va };
  for (uint32_t i = 0U; i < 2U; i++) {
    uint64_t v = cands[i];
    if (v >= A64_U_HEAP_LO && v < A64_U_HEAP_HI && (v & (A64_PG_SZ - 1ULL)) == 0ULL) {
      int64_t cls = a64_mmu_classify_page(caller->l3_pt, v);
      if (cls == 0LL || cls == -2LL) {
        return v;
      }
    }
  }
  for (uint64_t va = A64_U_HEAP_LO; va < A64_U_HEAP_HI; va += A64_PG_SZ) {
    int64_t cls = a64_mmu_classify_page(caller->l3_pt, va);
    if (cls == 0LL || cls == -2LL) {
      return va;
    }
  }
  return 0ULL;
}

/* Lock-protected IPC receive (blocking=0 for SYS_IPC_RECV, blocking=1 for SYS_IPC_WAIT):
 * want_reply_dom == 0 dequeues next request; != 0 dequeues matching reply and maps any moved page. */
static int64_t a64_ipc_recv_msg(uint32_t cpu, uint32_t caller_slot,
                                uint64_t want_reply_dom, uint64_t rx_va_hint,
                                int blocking, uint64_t *out_x1, uint64_t *out_x2) {
  if (out_x1 != NULL) {
    *out_x1 = 0ULL;
  }
  if (out_x2 != NULL) {
    *out_x2 = 0ULL;
  }
  int64_t rchk = aos_a64_ipc_check_recv_args((int64_t)caller_slot, (int64_t)want_reply_dom,
                                             (int64_t)rx_va_hint);
  if (rchk != AOS_OK) {
    return rchk;
  }

#ifdef A64_HOST_TEST
  const uint32_t max_spins = 1U;
#else
  const uint32_t max_spins = blocking ? 4096U : 1U;
#endif
  for (uint32_t spin = 0U; spin < max_spins; spin++) {
    a64_spin_lock(&g_frame_lock);
    a64_spin_lock(&g_sched_lock);
    a64_dom_t *caller = &g_doms[caller_slot];
    if (!caller->used || !a64_dom_state_is_live(caller->d_state) ||
        caller->ipc_closed != 0U || g_percpu[cpu].loaded_gen == 0ULL ||
        g_percpu[cpu].loaded_gen != caller->dom_gen) {
      a64_spin_unlock(&g_sched_lock);
      a64_spin_unlock(&g_frame_lock);
      return AOS_ESTALE;
    }
    if (want_reply_dom != 0ULL && want_reply_dom == (uint64_t)caller->dom_id) {
      a64_spin_unlock(&g_sched_lock);
      a64_spin_unlock(&g_frame_lock);
      return AOS_EINVAL;
    }
    a64_ipc_entry_t ent;
    if (aos_a64_ipc_dequeue((uint8_t *)caller, sizeof(*caller), (int64_t)want_reply_dom,
                            (uint8_t *)&ent, sizeof(ent)) == 1LL) {
      uint64_t mapped_va = 0ULL;
      uint64_t mv[2] = {0};
      if (aos_a64_ipc_claim_rx_move((uint8_t *)caller, sizeof(*caller),
                                    (int64_t)ent.move_slot_idx, (uint8_t *)mv, sizeof(mv)) == 1LL) {
        uint64_t dst_va = a64_ipc_pick_rx_va_locked(caller, rx_va_hint, mv[1]);
        if (dst_va != 0ULL &&
            a64_mmu_map_page(caller->l3_pt, dst_va, caller->asid, mv[0],
                             A64_PTE_F_USER | A64_PTE_F_W) == AOS_OK) {
          mapped_va = dst_va;
        } else {
          memset((void *)(uintptr_t)A64_PA_TO_KVA(mv[0]), 0, A64_PG_SZ);
        }
      }
      if (caller->d_state == DS_BLOCKED) {
        caller->d_state = DS_RUNNING;
      }
      a64_spin_unlock(&g_sched_lock);
      a64_spin_unlock(&g_frame_lock);
      if (out_x1 != NULL) {
        *out_x1 = ent.src_word;
      }
      if (out_x2 != NULL) {
        *out_x2 = mapped_va;
      }
      return (int64_t)ent.msg;
    }

    if (!blocking) {
      a64_spin_unlock(&g_sched_lock);
      a64_spin_unlock(&g_frame_lock);
      return AOS_EBUSY;
    }
    caller->d_state = DS_BLOCKED;
#ifdef A64_HOST_TEST
    g_host_ipc_wait_blocked_cnt++;
    caller->d_state = DS_RUNNING;
    a64_spin_unlock(&g_sched_lock);
    a64_spin_unlock(&g_frame_lock);
    return AOS_EBUSY;
#else
    if (spin + 1U >= max_spins) {
      caller->d_state = DS_RUNNING;
      a64_spin_unlock(&g_sched_lock);
      a64_spin_unlock(&g_frame_lock);
      return AOS_EBUSY;
    }
    a64_spin_unlock(&g_sched_lock);
    a64_spin_unlock(&g_frame_lock);
    a64_cpu_yield();
#endif
  }
  return AOS_EBUSY;
}

void a64_handle_svc(a64_trap_frame_t *tf, uint64_t esr) {
  (void)esr;
  uint64_t nr = tf->x[8];
  uint64_t a0 = tf->x[0];
  uint64_t a1 = tf->x[1];
  uint64_t a2 = tf->x[2];
  uint64_t a3 = tf->x[3];
  int64_t ret = AOS_ENOSYS;
  uint64_t out_x1 = 0ULL;
  uint64_t out_x2 = 0ULL;
  if (nr < SYS_COUNT) {
    uint32_t cpu = a64_cpu_id();
    uint32_t caller_slot = g_percpu[cpu].loaded_slot;
    a64_dom_t *caller = (caller_slot < ST_ND) ? &g_doms[caller_slot] : NULL;
    uint64_t caller_gen = 0ULL;
    uint32_t caller_dom_id = 0U;
    switch (nr) {
      case SYS_IPC_SEND_MOVE:
        ret = ((a3 & ~(A64_IPC_F_MOVE_PAGE | A64_IPC_F_REPLY)) != 0ULL)
                ? AOS_EINVAL : a64_ipc_send(cpu, caller_slot, a0, a1, a2, a3);
        break;
      case SYS_IPC_RECV:
        ret = a64_ipc_recv_msg(cpu, caller_slot, a0, a1, 0, &out_x1, &out_x2);
        break;
      case SYS_IPC_WAIT:
        ret = a64_ipc_recv_msg(cpu, caller_slot, a0, a1, 1, &out_x1, &out_x2);
        break;
      case SYS_BLK_IO:
        ret = a64_caller_auth_valid(cpu, caller_slot, &caller_gen, &caller_dom_id)
                ? a64_virtio_sys_blk_io(caller_slot, caller_dom_id, caller_gen, a1, a2, a3)
                : AOS_EPERM;
        break;
      case SYS_CAP32_OP:
        /* Only SpaceEpoch subops (0..2) for live generation-matched files(3); others return AOS_ENOSYS. */
        ret = (a1 <= 2ULL && a64_caller_auth_valid(cpu, caller_slot, &caller_gen, &caller_dom_id) &&
               caller_dom_id == A64_DOM_FILES) ? AOS_OK : AOS_ENOSYS;
        break;
      case SYS_FLOOR_OP:
        /* H1: Require live generation-matched init(2) AND explicit capability authorization. */
        if (a1 != A64_FLOOR_OP_READ && a1 != A64_FLOOR_OP_ADVANCE) {
          ret = AOS_EINVAL;
        } else if (!a64_caller_auth_valid(cpu, caller_slot, &caller_gen, &caller_dom_id) ||
                   caller_dom_id != A64_DOM_INIT ||
                   !a64_cap_permit_for_gen(caller, caller_gen, a0, A64_OBJ_FLOOR,
                                           (a1 == A64_FLOOR_OP_READ) ? A64_PERM_READ : A64_PERM_ADVANCE)) {
          ret = AOS_EPERM;
        } else if (a1 == A64_FLOOR_OP_READ) {
          a64_spin_lock(&g_permit_lock);
          a64_spin_lock(&g_sched_lock);
          ret = g_floor_state.valid ? (int64_t)g_floor_state.floor_ver : AOS_EPERM;
          a64_spin_unlock(&g_sched_lock);
          a64_spin_unlock(&g_permit_lock);
          out_x1 = A64_OUTCOME_CLEAN_NONE;
        } else {
          ret = a64_floor_advance_commit(&out_x1);
        }
        break;
      case SYS_DOMAIN_SPAWN_CERT:
        /* H1: Require live generation-matched init(2), SPAWN capability, and un-truncated dom_id. */
        if (!a64_caller_auth_valid(cpu, caller_slot, &caller_gen, &caller_dom_id) ||
            caller_dom_id != A64_DOM_INIT ||
            !a64_cap_permit_for_gen(caller, caller_gen, a0, A64_OBJ_SPAWN, A64_PERM_SPAWN) ||
            a1 > 0xffffffffULL || aos_a64_dom_id_allowed((int64_t)a1) != 1LL) {
          ret = AOS_EPERM;
        } else {
          ret = a64_spawn_certified_domain((uint32_t)a1);
        }
        break;
      case SYS_DOM_IDENT:
        ret = a64_caller_auth_valid(cpu, caller_slot, &caller_gen, &caller_dom_id)
                ? (int64_t)caller_dom_id : AOS_EPERM;
        break;
      case SYS_SVC_READY:
        if (caller_slot < ST_ND) {
          a64_spin_lock(&g_sched_lock);
          ret = aos_a64_svc_ready_bump((uint8_t *)&g_doms[caller_slot],
                                       sizeof(g_doms[caller_slot]), (int64_t)g_percpu[cpu].loaded_gen);
          a64_spin_unlock(&g_sched_lock);
        } else {
          ret = AOS_EPERM;
        }
        break;
      default:
        ret = AOS_ENOSYS;
        break;
    }
  }
  tf->x[0] = (uint64_t)ret;
  tf->x[1] = out_x1;
  tf->x[2] = out_x2;
  tf->x[3] = 0ULL;
  tf->x[4] = 0ULL;
}

void a64_handle_irq(a64_trap_frame_t *tf) {
  (void)tf;
  uint32_t intid = a64_gicv3_ack();
  if (intid >= 1020U && intid <= 1023U) {
    return;
  }
  a64_gicv3_eoi(intid);
}

int a64_boot_or_halt(void) {
  if (a64_gicv3_init() != 0) {
    __atomic_store_n(&g_health_state, HEALTH_DEGRADED, __ATOMIC_RELEASE);
    return -1;
  }
  /* H3 / M-R2-1: Probe VirtIO-MMIO and bind signed AOSH1-A64 block roles BEFORE any Stage-1 or
   * floor I/O. On any probe or topology/slot/INTID mismatch, fail closed immediately. */
  if (a64_virtio_probe_all() != 0 || a64_virtio_bind_all_roles() != 0) {
    __atomic_store_n(&g_health_state, HEALTH_DEGRADED, __ATOMIC_RELEASE);
    return -2;
  }
  if (a64_capstone_stage1_verify() != 0) {
    __atomic_store_n(&g_health_state, HEALTH_DEGRADED, __ATOMIC_RELEASE);
    return -3;
  }
  return 0;
}

void a64_kernel_main(uint64_t dtb_pa) {
  (void)dtb_pa;
  a64_el1_init_cpu_id();
  a64_mmu_init_el1();
  (void)a64_boot_or_halt();
  a64_idle_el1();
}
