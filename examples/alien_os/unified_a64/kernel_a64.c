/* examples/alien_os/unified_a64/kernel_a64.c -- Tier-2 freestanding EL1 microkernel shell:
 * delegates AOSFLR1 dual-mirror floor 4-state atomic CAS, Stage-1 AOSC/AOSSLOT1/SIG-HYBRID-1/AOSU1/
 * AOSA1/ELF64 orchestration, atomic spinlocks, capabilities, IPC, Cut-1/Cut-2 reap, and EL1 fatal
 * fault recording to MIR-verified --strict-unpriv Typed Alien-S leaves (0 FP/SIMD, 0 C atomics). */
#include "unified_a64.h"

#ifdef A64_HOST_TEST
#include <string.h>
#endif

extern int64_t aos_a64_floor_select_dual(const uint8_t *s0, uint64_t l0, const uint8_t *s8,
                                         uint64_t l8, uint8_t *out, uint64_t olen);
extern int64_t aos_a64_floor_adv_step(uint8_t *ks, uint64_t klen, const uint8_t *doms,
                                      uint64_t dlen, uint8_t *sm, uint64_t smlen);
extern int64_t aos_a64_s1_check_op(uint8_t *a, uint64_t alen, const uint8_t *b, uint64_t blen,
                                   uint8_t *io, uint64_t ilen);
extern int64_t aos_a64_aosu1_check_and_pack(const uint8_t *u, uint64_t ulen, const uint8_t *ctx,
                                            uint64_t clen, uint8_t *ba, uint64_t blen);
extern int64_t aos_a64_s1_slot_io_step(uint8_t *dst, uint64_t dlen, const uint8_t *chunk,
                                       uint64_t clen, uint8_t *st, uint64_t stlen);
extern int64_t aos_a64_s1_merkle_step(const uint8_t *buf, uint64_t blen, uint8_t *cids,
                                      uint64_t clen, uint8_t *st, uint64_t stlen);
extern int64_t aos_a64_s1_slot_frame_step(const uint8_t *src, uint64_t slen, uint8_t *dst,
                                          uint64_t dlen, uint8_t *st, uint64_t stlen);
extern int64_t aos_a64_s1_bundle_step(const uint8_t *u, uint64_t ulen, const uint8_t *vbuf,
                                      uint64_t vlen, uint8_t *st, uint64_t slen);
extern int64_t aos_a64_sigblk_step(const uint8_t *sig, uint64_t slen, const uint8_t *keys,
                                   uint64_t klen, uint8_t *io, uint64_t ilen);
extern int64_t aos_a64_sigblk_finalize_rc(int64_t admit, int64_t saw_pq, int64_t saw_ed);
extern int64_t aos_a64_snap_store(uint8_t *snaps, uint64_t slen, int64_t dom_id,
                                  const uint8_t *img, uint64_t ilen);
extern int64_t aos_a64_cap_permit_locked(uint8_t *ks, uint64_t klen, const uint8_t *dom,
                                         uint64_t dlen, int64_t ch, int64_t req);
extern int64_t aos_a64_el1_fatal_record(uint8_t *ks, uint64_t klen, uint8_t *fi, uint64_t flen,
                                        const uint8_t *args, uint64_t alen);
extern int64_t aos_a64_spawn_plan(const uint8_t *doms, uint64_t dlen, const uint8_t *snaps,
                                  uint64_t slen, uint8_t *io, uint64_t ilen);
extern int64_t aos_a64_spawn_prep_pages(const uint8_t *elf, uint64_t elen, uint8_t *pool,
                                        uint64_t plen, uint8_t *plan, uint64_t plan_len);
extern int64_t aos_a64_dom_init_record(uint8_t *dom, uint64_t dlen, const uint8_t *args, uint64_t alen);
extern int64_t aos_a64_reap_find_dying(const uint8_t *doms, uint64_t dlen, int64_t start);
extern int64_t aos_a64_reap_begin(const uint8_t *dom, uint64_t dlen, uint8_t *scrub_out,
                                  uint64_t slen, uint8_t *meta, uint64_t mlen);
extern int64_t aos_a64_reap_scan_l3_heap(const uint8_t *l3, uint64_t llen, int64_t plo,
                                         int64_t phi, uint8_t *out, uint64_t olen);
extern int64_t aos_a64_reap_purge_all_peers(uint8_t *doms, uint64_t dlen, uint8_t *scrub,
                                            uint64_t slen, const uint8_t *args, uint64_t alen);
extern int64_t aos_a64_reap_finish_locked(uint8_t *ks, uint64_t klen, uint8_t *dom, uint64_t dlen);
extern int64_t aos_a64_sched_pick_runnable(uint8_t *doms, uint64_t dlen, uint8_t *pc,
                                           uint64_t plen, int64_t cpu);
extern int64_t aos_a64_svc_dispatch(uint8_t *doms, uint64_t dlen, const uint8_t *pc,
                                    uint64_t plen, uint8_t *io, uint64_t ilen);
extern int64_t aos_a64_el0_fault_detach(uint8_t *doms, uint64_t dlen, uint8_t *pc,
                                        uint64_t plen, int64_t cpu, int64_t cslot);
extern int64_t aos_a64_ipc_send_pre(uint8_t *doms, uint64_t dlen, const uint8_t *l3,
                                    uint64_t llen, uint8_t *args, uint64_t alen);
extern int64_t aos_a64_ipc_send_post(uint8_t *doms, uint64_t dlen, const uint8_t *meta, uint64_t mlen);
extern int64_t aos_a64_ipc_check_recv_args(int64_t caller_slot, int64_t want_reply_dom, int64_t rx_va_hint);
extern int64_t aos_a64_ipc_pick_rx_va(const uint8_t *l3, uint64_t llen, int64_t hint_va, int64_t orig_va);
extern int64_t aos_a64_ipc_recv_locked(uint8_t *ks, uint64_t klen, uint8_t *caller,
                                       uint64_t clen, uint8_t *io, uint64_t ilen);

_Static_assert((A64_BOOT_INFO_GPA & (A64_PG_SZ - 1ULL)) == 0ULL &&
                 A64_BOOT_INFO_GPA >= A64_RAM_PA_BASE + 0x01000000ULL &&
                 A64_BOOT_INFO_GPA + A64_PG_SZ <= A64_DMA_PA_BASE &&
                 A64_U_LO < A64_U_ELF_HI && A64_U_ELF_HI <= A64_U_HEAP_LO &&
                 A64_U_HEAP_LO < A64_U_HEAP_HI && A64_U_HEAP_HI <= A64_U_STACK_PG_VA &&
                 A64_U_STACK_PG_VA + A64_PG_SZ == A64_U_HI &&
                 A64_DOM_NIC <= A64_IPC_SRC_DOM_MASK &&
                 A64_MAX_DOM_GEN == ((1ULL << (64U - A64_IPC_SRC_GEN_SHIFT)) - 1ULL),
               "Address map and IPC identity packing invariants violated");
_Static_assert(sizeof(a64_dom_t) == 1304U && sizeof(a64_ipc_entry_t) == 24U &&
                 sizeof(a64_cap_entry_t) == 24U && sizeof(a64_floor_state_t) == 24U &&
                 sizeof(a64_boot_info_t) == 56U && sizeof(a64_percpu_t) == 24U &&
                 offsetof(a64_dom_t, d_state) == 4U && offsetof(a64_dom_t, dom_id) == 8U &&
                 offsetof(a64_dom_t, critical) == 12U && offsetof(a64_dom_t, ipc_closed) == 16U &&
                 offsetof(a64_dom_t, move_inflight_cnt) == 24U && offsetof(a64_dom_t, ready_ver) == 32U &&
                 offsetof(a64_dom_t, dom_gen) == 48U && offsetof(a64_dom_t, loaded_cpu_mask) == 56U &&
                 offsetof(a64_dom_t, l3_pt) == 88U && offsetof(a64_dom_t, move_slot_state) == 96U &&
                 offsetof(a64_dom_t, move_slot_pa) == 192U && offsetof(a64_dom_t, move_slot_va) == 256U &&
                 offsetof(a64_dom_t, ipc_q_head) == 320U && offsetof(a64_dom_t, ipc_q) == 328U &&
                 offsetof(a64_dom_t, ipc_rep_valid) == 520U && offsetof(a64_dom_t, ipc_rep_slot) == 536U &&
                 offsetof(a64_dom_t, caps) == 920U,
               "Kernel struct layouts must match a64_os_{stage1,ipc}_leaves.aln");

a64_el1_fault_info_t g_el1_fatal_fault = {0U, 0U, 0ULL, 0ULL, 0ULL};
#ifdef A64_HOST_TEST
#define A64_HOST_VIS
#else
#define A64_HOST_VIS static
#endif

typedef struct {
  uint32_t valid;
  uint32_t dom_id;
  uint64_t len;
  uint8_t  elf[A64_MAX_ELF_BYTES];
} a64_snapshot_t;

#define A64_DOM_MAX_PAGES 67U
A64_HOST_VIS a64_snapshot_t g_snaps[A64_MAX_SNAPS];
A64_HOST_VIS uint8_t g_dom_ram_pool[A64_MAX_SNAPS][A64_DOM_MAX_PAGES * A64_PG_SZ] __attribute__((aligned(4096)));
uint8_t a64_pq_scratch[A64_MLDSA65_SCRATCH_BYTES] __attribute__((aligned(4096)));
static uint8_t g_stage1_verify_buf[A64_MAX_ELF_BYTES + 4100U];
static uint8_t g_stage1_aosu1_buf[65540U];
static uint8_t g_stage1_sig_buf[55296U];
static uint64_t g_stage1_sig_io[528];
static uint8_t g_stage1_scratch[8192U];
static uint8_t g_stage1_aosc_buf[8192U];
static uint8_t g_stage1_cids[64][32];

_Static_assert(sizeof(a64_snapshot_t) == 262160U &&
                 offsetof(a64_snapshot_t, valid) == 0U &&
                 offsetof(a64_snapshot_t, dom_id) == 4U &&
                 offsetof(a64_snapshot_t, len) == 8U &&
                 offsetof(a64_snapshot_t, elf) == 16U &&
                 sizeof(g_snaps) == 1048640U &&
                 sizeof(g_dom_ram_pool) == 1097728U &&
                 sizeof(a64_pq_scratch) == A64_MLDSA65_SCRATCH_BYTES &&
                 A64_MLDSA65_SCRATCH_BYTES >= A64_MLDSA65_SCRATCH_MIN,
               "Snapshot, RAM-pool, and PQ-scratch layouts must match ABI");

#ifdef A64_HOST_TEST
static const a64_boot_info_t *g_host_boot_info = NULL;
static a64_host_hook_fn_t g_host_floor_pre_write_hook = NULL;

void a64_host_set_boot_info(const a64_boot_info_t *bi) {
  g_host_boot_info = bi;
}

void a64_host_set_floor_pre_write_hook(a64_host_hook_fn_t hook) {
  g_host_floor_pre_write_hook = hook;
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

/* Generation-pinned capability check under PermitLock delegating to aos_a64_cap_permit_check. */
int a64_cap_permit(const a64_dom_t *caller, uint64_t cap_handle, uint32_t req_obj, uint32_t req_perm) {
  if (caller == NULL) {
    return 0;
  }
  int64_t req = (int64_t)((uint64_t)req_obj | ((uint64_t)req_perm << 32));
  return (int)aos_a64_cap_permit_locked((uint8_t *)&g_kstate, sizeof(g_kstate),
                                        (const uint8_t *)caller, sizeof(*caller), (int64_t)cap_handle, req);
}

/* Reads byte range [rel_off, rel_off + len) from active release slot via virtio_mmio_a64.c
 * with strict slot_cap bounds enforcement (zero out-of-slot reads). */
static int a64_slot_read_bytes(uint64_t slot_base_sector, uint64_t slot_cap,
                               uint64_t rel_off, uint64_t len, uint8_t *dst) {
  uint8_t chunk[4096];
  uint64_t st[8] = { 0ULL, slot_cap, rel_off, len, 0ULL, 0ULL, 0ULL, 0ULL };
  for (;;) {
    int64_t act = aos_a64_s1_slot_io_step(dst, len, chunk, sizeof(chunk), (uint8_t *)st, sizeof(st));
    if (act <= 0LL) {
      return (act == 0LL) ? 1 : 0;
    }
    if (a64_virtio_blk_read(A64_VSLOT_RELEASE, slot_base_sector + st[4], chunk, (uint32_t)(st[7] * 512ULL)) != 0) {
      return 0;
    }
  }
}

/* ---- Real AOSFLR1 dual-mirror floor read, CRC32C verification, and atomic commit via virtio_mmio_a64.c ---- */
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
  int rc = (int)aos_a64_floor_select_dual(sec0, 512ULL, sec8, 512ULL, (uint8_t *)crc_in, sizeof(crc_in));
  if (rc == 0) {
    memcpy(out, crc_in, sizeof(*out));
  }
  return rc;
}

int64_t a64_floor_advance_commit(uint64_t *outcome_out) {
  if (outcome_out != NULL) {
    *outcome_out = A64_OUTCOME_NOT_ISSUED;
  }
  uint64_t sm[69];
  uint8_t *sec = (uint8_t *)sm;
  sm[64] = A64_FLR_PH_BEGIN;
  int64_t br = aos_a64_floor_adv_step((uint8_t *)&g_kstate, sizeof(g_kstate),
                                      (const uint8_t *)g_doms, sizeof(g_doms), sec, sizeof(sm));
  if (br < 0LL || br == 2LL) {
    return (br == 2LL) ? (int64_t)sm[0] : br;
  }
  int64_t crc = cap_crc32c(sec, 24ULL, 24LL);
  memcpy(sec + 24U, &crc, 8U);
#ifdef A64_HOST_TEST
  if (g_host_floor_pre_write_hook != NULL) {
    g_host_floor_pre_write_hook();
  }
#endif
  sm[64] = A64_FLR_PH_GATE;
  int64_t gr = aos_a64_floor_adv_step((uint8_t *)&g_kstate, sizeof(g_kstate),
                                      (const uint8_t *)g_doms, sizeof(g_doms), sec, sizeof(sm));
  if (gr != 0LL) {
    return gr;
  }
  uint64_t target_sec = br ? A64_FLOOR_MIRROR1_SEC : A64_FLOOR_MIRROR0_SEC;
  int wrc = a64_virtio_blk_write(A64_VSLOT_FLOOR, target_sec, sec, 512U);
  int frc = (wrc == 0) ? a64_virtio_blk_flush(A64_VSLOT_FLOOR) : wrc;
  sm[64] = A64_FLR_PH_FINISH;
  sm[65] = (uint64_t)br;
  sm[66] = (uint64_t)(int64_t)wrc;
  sm[67] = (uint64_t)(int64_t)frc;
  int64_t rc = aos_a64_floor_adv_step((uint8_t *)&g_kstate, sizeof(g_kstate),
                                      (const uint8_t *)g_doms, sizeof(g_doms), sec, sizeof(sm));
  if (outcome_out != NULL) {
    *outcome_out = sm[65];
  }
  return rc;
}

/* ---- AOSB1 64-ary chunk Merkle CID using verified cap_aosb1_leaf / cap_aosb1_node leaves ---- */
static int a64_aosb1_merkle_cid(const uint8_t *buf, uint64_t len, uint8_t out[32]) {
  uint64_t st[6] = { 0ULL, 0ULL, 0ULL, 0ULL, 0ULL, len };
  for (;;) {
    int64_t act = aos_a64_s1_merkle_step(buf, len, (uint8_t *)g_stage1_cids,
                                         sizeof(g_stage1_cids), (uint8_t *)st, sizeof(st));
    if (act <= 0LL) {
      if (act == 0LL) {
        memcpy(out, g_stage1_cids[0], 32U);
        return 1;
      }
      return 0;
    }
    if (act == 1LL) {
      if (cap_aosb1_leaf(buf + st[3], st[4], g_stage1_cids[st[1]], 32ULL, g_stage1_scratch, 512ULL) != 0LL) {
        return 0;
      }
    } else if (cap_aosb1_node((const uint8_t *)g_stage1_cids, st[2] * 32ULL,
                              out, 32ULL, g_stage1_scratch, 512ULL) != 0LL) {
      return 0;
    } else {
      return 1;
    }
  }
}

/* ---- Certified EL0 domain bootstrap (init=2, files=3, blk_drv=40, nic_drv=46) & Cut-2 reap ---- */
int64_t a64_spawn_certified_domain(uint32_t dom_id) {
  uint64_t sp_io[4] = {
    (uint64_t)dom_id, (uint64_t)KS_OP(A64_KS_OP_LOAD_ACQ, KS_SNAP_VALID, 0LL), 0ULL, 0ULL
  };
  (void)KS_OP(A64_KS_OP_LOCK_PAIR, KS_SCHED_LOCK, -1LL);
  int64_t p_rc = aos_a64_spawn_plan((const uint8_t *)g_doms, sizeof(g_doms),
                                    (const uint8_t *)g_snaps, sizeof(g_snaps), (uint8_t *)sp_io, sizeof(sp_io));
  if (p_rc != AOS_OK) {
    (void)KS_OP(A64_KS_OP_UNLOCK_PAIR, KS_SCHED_LOCK, -1LL);
    return p_rc;
  }
  uint32_t snap_idx = (uint32_t)sp_io[0];
  uint32_t slot = (uint32_t)sp_io[1];
  uint16_t asid = (uint16_t)sp_io[2];
  const a64_snapshot_t *sn = &g_snaps[snap_idx];
  if (elf_hdr_check_a64(sn->elf, sn->len) < 1LL) {
    (void)KS_OP(A64_KS_OP_UNLOCK_PAIR, KS_SCHED_LOCK, -1LL);
    return AOS_EINVAL;
  }
  int64_t gen = a64_alloc_dom_gen();
  uint64_t l0_pa = 0ULL;
  uint64_t *l3_pt = NULL;
  if (gen < 0LL || a64_mmu_init_dom_tables(slot, &l0_pa, &l3_pt) != 0) {
    (void)KS_OP(A64_KS_OP_UNLOCK_PAIR, KS_SCHED_LOCK, -1LL);
    return (gen < 0LL) ? gen : AOS_ENOMEM;
  }
  uint64_t plan[8U + A64_DOM_MAX_PAGES * 3U];
  int64_t tot_pages = aos_a64_spawn_prep_pages(sn->elf, sn->len, g_dom_ram_pool[snap_idx],
                                               A64_DOM_MAX_PAGES * A64_PG_SZ, (uint8_t *)plan, sizeof(plan));
  if (tot_pages < 0LL) {
    a64_mmu_clear_dom_tables(slot);
    (void)KS_OP(A64_KS_OP_UNLOCK_PAIR, KS_SCHED_LOCK, -1LL);
    return tot_pages;
  }
  int64_t ok = 1LL;
  for (int64_t p = 0LL; p < tot_pages && ok; p++) {
    ok = (a64_mmu_map_page(l3_pt, plan[8LL + p * 3LL], asid,
            a64_kva_to_pa(&g_dom_ram_pool[snap_idx][plan[9LL + p * 3LL]]), (int64_t)plan[10LL + p * 3LL]) == AOS_OK);
  }
  uint64_t dargs[10] = { (uint64_t)dom_id, sp_io[3], (uint64_t)snap_idx, (uint64_t)asid, (uint64_t)tot_pages,
                         (uint64_t)gen, l0_pa, plan[0], A64_U_HI - 16ULL, (uint64_t)(uintptr_t)l3_pt };
  if (!ok || aos_a64_dom_init_record((uint8_t *)&g_doms[slot], sizeof(g_doms[slot]),
                                     (const uint8_t *)dargs, sizeof(dargs)) != 0LL) {
    a64_mmu_clear_dom_tables(slot);
    (void)KS_OP(A64_KS_OP_UNLOCK_PAIR, KS_SCHED_LOCK, -1LL);
    return AOS_EINVAL;
  }
  if (dom_id == A64_DOM_BLK) {
    a64_virtio_bind_owner(A64_VSLOT_RELEASE, (int32_t)slot, (uint64_t)gen);
  } else if (dom_id == A64_DOM_NIC) {
    a64_virtio_bind_owner(A64_VSLOT_NET, (int32_t)slot, (uint64_t)gen);
  }
  (void)KS_OP(A64_KS_OP_UNLOCK_PAIR, KS_SCHED_LOCK, -1LL);
  return (int64_t)(((uint64_t)slot << 52) | (uint64_t)gen);
}

static void a64_scrub_pa_list(const uint64_t *pas, int64_t cnt) {
  for (int64_t i = 0LL; i < cnt; i++) {
    if (pas[i] != 0ULL) {
      (void)aos_a64_memzero_u64((uint8_t *)(uintptr_t)A64_PA_TO_KVA(pas[i]), A64_PG_SZ);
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
  (void)KS_OP(A64_KS_OP_LOCK_ALL, 0LL, 0LL);
  a64_dom_t *d = &g_doms[slot];
  uint64_t scrub_buf[256];
  uint64_t rmeta[4] = {0ULL, 0ULL, 0ULL, 0ULL};
  int64_t ms_sc = aos_a64_reap_begin((const uint8_t *)d, sizeof(*d), (uint8_t *)scrub_buf, sizeof(scrub_buf),
                                     (uint8_t *)rmeta, sizeof(rmeta));
  if (ms_sc < 0LL) {
    (void)KS_OP(A64_KS_OP_UNLOCK_ALL, 0LL, 0LL);
    return (int)ms_sc;
  }
  uint32_t snap_idx = (uint32_t)rmeta[0];
  uint32_t old_dom_id = (uint32_t)rmeta[1];
  uint32_t cur_cpu = a64_cpu_id();
  uint64_t tlb_sgi_mask = 0ULL;
  if (old_dom_id == A64_DOM_BLK) {
    a64_virtio_bind_owner(A64_VSLOT_RELEASE, A64_OWNER_NONE, 0ULL);
  } else if (old_dom_id == A64_DOM_NIC) {
    a64_virtio_bind_owner(A64_VSLOT_NET, A64_OWNER_NONE, 0ULL);
  }
  a64_scrub_pa_list(scrub_buf, ms_sc);
  if (d->l3_pt != NULL) {
    a64_scrub_pa_list(scrub_buf, aos_a64_reap_scan_l3_heap((const uint8_t *)d->l3_pt, A64_PG_SZ, 0LL, 0LL,
                                                           (uint8_t *)scrub_buf, sizeof(scrub_buf)));
  }
  a64_mmu_clear_dom_tables(slot);
  a64_tlbi_asid(slot);

  uint64_t pool_lo = (snap_idx < A64_MAX_SNAPS) ? a64_kva_to_pa(&g_dom_ram_pool[snap_idx][0]) : 0ULL;
  uint64_t pool_hi = (snap_idx < A64_MAX_SNAPS) ? (pool_lo + (uint64_t)A64_DOM_MAX_PAGES * A64_PG_SZ) : 0ULL;
  uint64_t pargs[4] = { (uint64_t)slot, rmeta[3], pool_lo, pool_hi };
  a64_scrub_pa_list(scrub_buf, aos_a64_reap_purge_all_peers((uint8_t *)g_doms, sizeof(g_doms),
                                                            (uint8_t *)scrub_buf, sizeof(scrub_buf),
                                                            (const uint8_t *)pargs, sizeof(pargs)));
  if (snap_idx < A64_MAX_SNAPS) {
    for (uint32_t j = 0U; j < ST_ND; j++) {
      if (j != slot && g_doms[j].used && g_doms[j].l3_pt != NULL) {
        int64_t nva = aos_a64_reap_scan_l3_heap((const uint8_t *)g_doms[j].l3_pt, A64_PG_SZ,
                                                (int64_t)pool_lo, (int64_t)pool_hi,
                                                (uint8_t *)scrub_buf, sizeof(scrub_buf));
        for (int64_t k = 0LL; k < nva; k++) {
          (void)a64_mmu_tombstone_page(g_doms[j].l3_pt, scrub_buf[k], g_doms[j].asid);
        }
        if (nva > 0LL) {
          tlb_sgi_mask |= (g_doms[j].loaded_cpu_mask & ~(1ULL << cur_cpu));
        }
      }
    }
    (void)aos_a64_memzero_u64(g_dom_ram_pool[snap_idx], A64_DOM_MAX_PAGES * A64_PG_SZ);
  }
  int64_t rc = aos_a64_reap_finish_locked((uint8_t *)&g_kstate, sizeof(g_kstate), (uint8_t *)d, sizeof(*d));
  if (tlb_sgi_mask != 0ULL) {
    a64_gicv3_send_sgi0(tlb_sgi_mask);
  }
  return (int)rc;
}

/* ---- Stage-1 C-PQ1 Hybrid Post-Quantum Verification (Ed25519 + FIPS 204 ML-DSA-65 + cap_hybrid_sig_count) ---- */
int64_t a64_stage1_verify_hybrid_pq(const uint8_t aosu1_hash[32], const uint8_t *sig_buf,
                                    uint64_t sig_buf_len, uint64_t *out_n_valid) {
  if (out_n_valid != NULL) {
    *out_n_valid = 0ULL;
  }
  if (aosu1_hash == NULL || sig_buf == NULL) {
    return A64_SIGBLK_ERR_FRAME;
  }
  uint8_t *sio = (uint8_t *)g_stage1_sig_io;
  g_stage1_sig_io[0] = 0ULL;
  memcpy(sio + 64U, aosu1_hash, 32U);
  for (;;) {
    int64_t act = aos_a64_sigblk_step(sig_buf, sig_buf_len, CAP_A64_AOST1_KEYS_SLICE,
                                      96ULL, sio, sizeof(g_stage1_sig_io));
    if (act < 0LL) {
      return act;
    }
    if (act == 2LL) {
      break;
    }
    int64_t ed_ok = cap_ed25519_verify(sio + 104U, 96ULL, sio + 64U, A64_SIGBLK_STMT_BYTES,
                                       g_stage1_scratch, sizeof(g_stage1_scratch));
    int64_t pq_ok = cap_mldsa65_verify(CAP_A64_AOST1_ML_PK, A64_MLDSA65_PK_BYTES,
                                       sio + 200U, A64_SIGBLK_PQ_INPUT_BYTES,
                                       a64_pq_scratch, sizeof(a64_pq_scratch));
    g_stage1_sig_io[6] = (ed_ok == 1LL) ? 1ULL : 0ULL;
    g_stage1_sig_io[7] = (pq_ok == 0LL) ? 1ULL : 0ULL;
  }
  int64_t rc = aos_a64_sigblk_finalize_rc(cap_hybrid_sig_count(sio + 3560U, g_stage1_sig_io[0]),
                                          (int64_t)g_stage1_sig_io[5], (int64_t)g_stage1_sig_io[4]);
  if (rc == 0LL && out_n_valid != NULL) {
    *out_n_valid = g_stage1_sig_io[3];
  }
  return rc;
}

/* ---- Full CAPSTONE-A64-V1 Stage-1 Boot Verification (zero duplicate crypto/parser/MMIO in C) ---- */
int a64_capstone_stage1_verify(void) {
  const a64_boot_info_t *bi = a64_get_boot_info();
  uint64_t chk_io[2] = { A64_S1_OP_CHECK_ENTRY, 0ULL };
  if (bi == NULL ||
      aos_a64_s1_check_op((uint8_t *)&g_kstate, sizeof(g_kstate),
                          (const uint8_t *)bi, sizeof(*bi), (uint8_t *)chk_io, sizeof(chk_io)) != 1LL) {
    return -1;
  }

  a64_floor_state_t flr;
  if (a64_floor_read_dual(&flr) != 0) {
    return -2;
  }
  chk_io[0] = A64_S1_OP_FLOOR_LOAD;
  (void)aos_a64_s1_check_op((uint8_t *)&g_kstate, sizeof(g_kstate),
                            (const uint8_t *)&flr, sizeof(flr), (uint8_t *)chk_io, sizeof(chk_io));

  if (a64_virtio_blk_read(A64_VSLOT_RELEASE, 0ULL, g_stage1_aosc_buf, 8192U) != 0) {
    return -3;
  }
  uint8_t sec0[512];
  uint64_t fst[16] = {
    0ULL,
    (uint64_t)cap_aosc_valid(g_stage1_aosc_buf, 128ULL),
    (uint64_t)cap_aosc_valid(g_stage1_aosc_buf + 4096U, 128ULL)
  };
  for (;;) {
    const uint8_t *sptr = (fst[0] == 0ULL) ? g_stage1_aosc_buf
                        : (fst[0] == 2ULL || fst[0] == 3ULL) ? sec0
                        : (fst[0] == 4ULL) ? g_stage1_aosu1_buf : g_stage1_sig_buf;
    uint64_t slen = (fst[0] == 0ULL) ? sizeof(g_stage1_aosc_buf)
                  : (fst[0] == 2ULL || fst[0] == 3ULL) ? 512ULL
                  : (fst[0] == 4ULL) ? sizeof(g_stage1_aosu1_buf) : sizeof(g_stage1_sig_buf);
    int64_t act = aos_a64_s1_slot_frame_step(sptr, slen, g_stage1_aosu1_buf,
                                             sizeof(g_stage1_aosu1_buf), (uint8_t *)fst, sizeof(fst));
    if (act <= 0LL) {
      if (act < 0LL) {
        return (int)act;
      }
      break;
    }
    if (act == 1LL) {
      fst[3] = (uint64_t)cap_aosc_check(g_stage1_aosc_buf + fst[6], 128ULL);
    } else if (act == 2LL) {
      if (a64_virtio_blk_read(A64_VSLOT_RELEASE, fst[4], sec0, 512U) != 0) {
        return -7;
      }
    } else if (act == 3LL || act == 5LL || act == 7LL) {
      fst[9] = (uint64_t)cap_aosslot1_frame_check((const uint8_t *)fst + 104U, 20ULL, (int64_t)fst[5]);
    } else if (act == 4LL || act == 6LL) {
      uint8_t *dbuf = (act == 4LL) ? (g_stage1_aosu1_buf + fst[12]) : g_stage1_sig_buf;
      if (fst[11] > 0ULL && !a64_slot_read_bytes(fst[4], fst[5], fst[10], fst[11], dbuf)) {
        return (act == 4LL) ? -9 : -11;
      }
    }
  }
  uint64_t slot_base_sec = fst[4];
  uint64_t slot_cap = fst[5];
  uint64_t n1 = fst[7];
  uint64_t n2 = fst[8];
  uint64_t payload_base = fst[9];

  uint8_t aosu1_hash[32];
  uint8_t got_cid[32];
  uint64_t n_valid = 0ULL;
  uint64_t ba_pack[22];
  chk_io[0] = A64_S1_OP_MEMEQ32;
  if (cap_sha256(g_stage1_aosu1_buf, n1, aosu1_hash, 32ULL, g_stage1_scratch, 512ULL) != 0LL ||
      aos_a64_s1_check_op(aosu1_hash, 32ULL, g_stage1_aosc_buf + fst[6], 32ULL,
                          (uint8_t *)chk_io, sizeof(chk_io)) != 1LL) {
    return -13;
  }
  int64_t sig_rc = a64_stage1_verify_hybrid_pq(aosu1_hash, g_stage1_sig_buf, n2, &n_valid);
  if (sig_rc != 0LL) {
    return (int)sig_rc;
  }
  ba_pack[0] = n_valid;
  int64_t u_rc = aos_a64_aosu1_check_and_pack(g_stage1_aosu1_buf, n1, (const uint8_t *)&g_kstate,
                                              sizeof(g_kstate), (uint8_t *)ba_pack, sizeof(ba_pack));
  if (u_rc != 0LL) {
    return (int)u_rc;
  }
  if (cap_ba_release_admit((const uint8_t *)ba_pack, 144ULL) != 1LL) {
    return -21;
  }
  uint64_t region_len = slot_cap - payload_base;
  chk_io[0] = A64_S1_OP_DIGESTS_SIZES;
  chk_io[1] = region_len;
  int64_t ds_rc = aos_a64_s1_check_op(g_stage1_aosu1_buf, n1, bi->kernel_sha256, 32ULL,
                                      (uint8_t *)chk_io, sizeof(chk_io));
  if (ds_rc != 0LL) {
    return (int)ds_rc;
  }

  (void)aos_a64_memzero_u64((uint8_t *)g_snaps, sizeof(g_snaps));
  if (!a64_slot_read_bytes(slot_base_sec, slot_cap, payload_base + ba_pack[19], ba_pack[20],
                           g_stage1_verify_buf)) {
    return -25;
  }
  chk_io[0] = A64_S1_OP_INIT_CID;
  if (!a64_aosb1_merkle_cid(g_stage1_verify_buf, ba_pack[20], got_cid) ||
      aos_a64_s1_check_op(g_stage1_aosu1_buf, n1, got_cid, 32ULL, (uint8_t *)chk_io, sizeof(chk_io)) != 0LL) {
    return -26;
  }
  if (elf_hdr_check_a64(g_stage1_verify_buf, ba_pack[20]) < 1LL) {
    return -27;
  }
  if (!aos_a64_snap_store((uint8_t *)g_snaps, sizeof(g_snaps),
                          (int64_t)A64_DOM_INIT, g_stage1_verify_buf, ba_pack[20])) {
    return -28;
  }

  uint64_t bst[32] = {0};
  bst[8] = ba_pack[21];
  bst[9] = 389ULL;
  bst[10] = ba_pack[19] + ba_pack[20];
  bst[11] = region_len;
  bst[12] = sizeof(g_stage1_verify_buf);
  for (;;) {
    int64_t sact = aos_a64_s1_bundle_step(g_stage1_aosu1_buf, n1, g_stage1_verify_buf,
                                          sizeof(g_stage1_verify_buf), (uint8_t *)bst, sizeof(bst));
    if (sact <= 0LL) {
      if (sact < 0LL) {
        return (int)sact;
      }
      break;
    }
    const uint8_t *ent_elf = g_stage1_verify_buf + 4U + bst[14];
    if (sact == 1LL) {
      if (!a64_slot_read_bytes(slot_base_sec, slot_cap, payload_base + bst[3], bst[4],
                               g_stage1_verify_buf)) {
        return -32;
      }
    } else if (sact == 2LL) {
      if (cap_sha256(g_stage1_verify_buf + 4U, bst[14], (uint8_t *)bst + 136U, 32ULL,
                     g_stage1_scratch, 512ULL) != 0LL) {
        return -34;
      }
    } else if (sact == 3LL) {
      if (!a64_aosb1_merkle_cid(ent_elf, bst[16], (uint8_t *)bst + 136U) ||
          elf_hdr_check_a64(ent_elf, bst[16]) < 1LL) {
        return -37;
      }
    } else if (sact == 4LL) {
      if (!aos_a64_snap_store((uint8_t *)g_snaps, sizeof(g_snaps),
                              (int64_t)bst[15], ent_elf, bst[16])) {
        return -37;
      }
    }
  }
  if (a64_virtio_stage1_handoff_blk() != 0) {
    return -42;
  }
  g_kstate.aosu1_svn = (uint64_t)(uint32_t)ba_pack[18];
  (void)KS_OP(A64_KS_OP_STORE_REL, KS_SNAP_VALID, 1LL);
  return (a64_spawn_certified_domain(A64_DOM_INIT) >= 0LL) ? 0 : -41;
}

/* Scheduler dispatch helper: reaps quiescent DS_DYING slots, selects a DS_RUNNABLE domain,
 * binds loaded_slot/gen, activates its TTBR0_EL1, and enters EL0. */
static int a64_try_dispatch_next(uint32_t cpu) {
  for (int64_t next = 0LL; ; ) {
    int64_t ds = aos_a64_reap_find_dying((const uint8_t *)g_doms, sizeof(g_doms), next);
    if (ds < 0LL) {
      break;
    }
    (void)a64_domain_reap_cut2((uint32_t)ds);
    next = ds + 1LL;
  }
  (void)KS_OP(A64_KS_OP_LOCK_PAIR, KS_SCHED_LOCK, -1LL);
  int64_t s = aos_a64_sched_pick_runnable((uint8_t *)g_doms, sizeof(g_doms),
                                          (uint8_t *)g_percpu, sizeof(g_percpu), (int64_t)cpu);
  if (s >= 0LL) {
    uint64_t ttbr = g_doms[s].ttbr0_pa;
    uint64_t ent = g_doms[s].entry_va;
    uint64_t stk = g_doms[s].stack_va;
    (void)KS_OP(A64_KS_OP_UNLOCK_PAIR, KS_SCHED_LOCK, -1LL);
    a64_ttbr0_activate(ttbr, (uint16_t)(s + 1LL));
    a64_enter_el0(ent, stk);
    return 1;
  }
  (void)KS_OP(A64_KS_OP_UNLOCK_PAIR, KS_SCHED_LOCK, -1LL);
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

/* EL0 synchronous exception handler: routes SVC #0 to a64_handle_svc; on any other EL0 fault,
 * runs Cut-1 close under SchedLock, detaches the CPU, switches TTBR0 to idle, reaps Cut-2, and
 * redirects ERET to a64_idle_el1_trampoline with PAN=1. */
void a64_handle_el0_sync(a64_trap_frame_t *tf, uint64_t esr) {
  if (((esr >> 26) & 0x3fULL) == 0x15ULL && (esr & 0xffffULL) == 0ULL) {
    a64_handle_svc(tf, esr);
    return;
  }
  uint32_t cpu = a64_cpu_id();
  uint32_t cslot = g_percpu[cpu].loaded_slot;
  uint64_t cgen = g_percpu[cpu].loaded_gen;
  (void)KS_OP(A64_KS_OP_LOCK_PAIR, KS_SCHED_LOCK, -1LL);
  (void)cut1_end_locked(cslot, cgen);
  (void)aos_a64_el0_fault_detach((uint8_t *)g_doms, sizeof(g_doms), (uint8_t *)g_percpu,
                                 sizeof(g_percpu), (int64_t)cpu, (int64_t)cslot);
  (void)KS_OP(A64_KS_OP_UNLOCK_PAIR, KS_SCHED_LOCK, -1LL);
  a64_mmu_switch_ttbr0_idle();
  if (cslot < ST_ND) {
    a64_tlbi_asid(cslot);
    (void)a64_domain_reap_cut2(cslot);
  }
  tf->elr_el1 = (uint64_t)(uintptr_t)a64_idle_el1_trampoline;
  tf->spsr_el1 = A64_SPSR_EL1H_PAN;
}

/* Lock-free EL1 fatal fault handler: reads raw tpidr_el1 without hanging, latches HEALTH_DEGRADED
 * and records first-fault diagnostics via atomic CAS, then halts secondary cores or powers off via PSCI. */
void a64_el1_fatal_fault(uint64_t esr, uint64_t far, uint64_t elr) {
  uint64_t args[4] = { (uint64_t)a64_cpu_id_raw(), esr, far, elr };
  if (aos_a64_el1_fatal_record((uint8_t *)&g_kstate, sizeof(g_kstate),
                               (uint8_t *)&g_el1_fatal_fault, sizeof(g_el1_fatal_fault),
                               (const uint8_t *)args, sizeof(args)) != 0LL) {
    a64_el1_wfe_halt();
    return;
  }
  a64_mmu_switch_ttbr0_idle();
  a64_el1_psci_system_off();
}

/* Closed-world IPC send (optional EL0 heap page move).
 * Lock order: FrameLock(16) -> SchedLock(0) (must never invert against Cut-2 reap or SYS_BLK_IO). */
static int64_t a64_ipc_send(uint32_t cpu, uint32_t caller_slot, uint64_t dst_dom_id,
                            uint64_t msg, uint64_t page_va, uint64_t flags) {
  int is_move = ((flags & A64_IPC_F_MOVE_PAGE) != 0ULL) ? 1 : 0;
  static const uint8_t dummy_l3[1] = {0U};
  (void)KS_OP(A64_KS_OP_LOCK_PAIR, KS_FRAME_LOCK, KS_SCHED_LOCK);
  const uint8_t *l3p = (caller_slot < ST_ND && g_doms[caller_slot].l3_pt != NULL)
                         ? (const uint8_t *)g_doms[caller_slot].l3_pt : dummy_l3;
  uint64_t l3len = (caller_slot < ST_ND && g_doms[caller_slot].l3_pt != NULL) ? A64_PG_SZ : 0ULL;
  uint64_t args[9] = {
    (uint64_t)caller_slot, g_percpu[cpu].loaded_gen, dst_dom_id, msg, page_va, flags,
    (uint64_t)cpu, 0ULL, 0ULL
  };
  int64_t rc = aos_a64_ipc_send_pre((uint8_t *)g_doms, sizeof(g_doms), l3p, l3len,
                                    (uint8_t *)args, sizeof(args));
  if (rc != AOS_OK) {
    (void)KS_OP(A64_KS_OP_UNLOCK_PAIR, KS_SCHED_LOCK, KS_FRAME_LOCK);
    return rc;
  }
  int64_t trc = is_move
                  ? a64_mmu_tombstone_page(g_doms[caller_slot].l3_pt, page_va, g_doms[caller_slot].asid)
                  : AOS_OK;
  if (is_move && trc == AOS_OK && (args[1] >= ST_ND || args[2] >= 8ULL)) {
    (void)aos_a64_memzero_u64((uint8_t *)(uintptr_t)A64_PA_TO_KVA(args[5]), A64_PG_SZ);
  }
  if (trc != AOS_OK) {
    args[7] |= 4ULL;
  }
  rc = aos_a64_ipc_send_post((uint8_t *)g_doms, sizeof(g_doms), (const uint8_t *)args, 64ULL);
  if (trc != AOS_OK) {
    rc = trc;
  }
  (void)KS_OP(A64_KS_OP_UNLOCK_PAIR, KS_SCHED_LOCK, KS_FRAME_LOCK);
  if (args[8] != 0ULL && trc == AOS_OK) {
    a64_gicv3_send_sgi0(args[8]);
  }
  if (rc == AOS_OK) {
    a64_cpu_sev();
  }
  return rc;
}

/* Lock-protected IPC receive (blocking=0 for SYS_IPC_RECV, blocking=1 for SYS_IPC_WAIT):
 * want_reply_dom == 0 dequeues next request; != 0 dequeues matching reply and maps any moved page. */
static int64_t a64_ipc_recv_msg(uint32_t cpu, uint32_t caller_slot, uint64_t want_reply_dom,
                                uint64_t rx_va_hint, int blocking, uint64_t *out_x1, uint64_t *out_x2) {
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
  const uint64_t is_host = 1ULL;
#else
  const uint32_t max_spins = blocking ? 4096U : 1U;
  const uint64_t is_host = 0ULL;
#endif
  for (uint32_t spin = 0U; spin < max_spins; spin++) {
    a64_dom_t *caller = &g_doms[caller_slot];
    uint64_t rflags = (want_reply_dom & 0xffffffffULL) |
                      (blocking ? (1ULL << 32) : 0ULL) |
                      ((spin + 1U >= max_spins) ? (1ULL << 33) : 0ULL);
    uint64_t io[7] = { g_percpu[cpu].loaded_gen, rflags, is_host, 0ULL, 0ULL, 0ULL, 0ULL };
    int64_t st = aos_a64_ipc_recv_locked((uint8_t *)&g_kstate, sizeof(g_kstate),
                                         (uint8_t *)caller, sizeof(*caller),
                                         (uint8_t *)io, sizeof(io));
    if (st == 1LL) {
      uint64_t mapped_va = 0ULL;
      if (io[2] != 0ULL) {
        uint64_t dst_va = (caller->l3_pt != NULL)
                            ? (uint64_t)aos_a64_ipc_pick_rx_va((const uint8_t *)caller->l3_pt, A64_PG_SZ,
                                                               (int64_t)rx_va_hint, (int64_t)io[4])
                            : 0ULL;
        if (dst_va != 0ULL && a64_mmu_map_page(caller->l3_pt, dst_va, caller->asid, io[3],
                                               A64_PTE_F_USER | A64_PTE_F_W) == AOS_OK) {
          mapped_va = dst_va;
        } else {
          (void)aos_a64_memzero_u64((uint8_t *)(uintptr_t)A64_PA_TO_KVA(io[3]), A64_PG_SZ);
        }
      }
      (void)KS_OP(A64_KS_OP_UNLOCK_PAIR, KS_SCHED_LOCK, KS_FRAME_LOCK);
      if (out_x1 != NULL) {
        *out_x1 = io[1];
      }
      if (out_x2 != NULL) {
        *out_x2 = mapped_va;
      }
      return (int64_t)io[0];
    }
    if (st != 2LL) {
      return st;
    }
    a64_cpu_yield();
  }
  return AOS_EBUSY;
}

void a64_handle_svc(a64_trap_frame_t *tf, uint64_t esr) {
  (void)esr;
  uint32_t cpu = a64_cpu_id();
  uint64_t a0 = tf->x[0];
  uint64_t a1 = tf->x[1];
  uint64_t a2 = tf->x[2];
  uint64_t a3 = tf->x[3];
  uint64_t io[8] = { (uint64_t)cpu, tf->x[8], a0, a1, a2, a3, 0ULL, 0ULL };
  (void)KS_OP(A64_KS_OP_LOCK_PAIR, KS_PERMIT_LOCK, KS_SCHED_LOCK);
  io[6] = g_kstate.floor_valid ? g_kstate.floor_ver : (uint64_t)(-1LL);
  int64_t act = aos_a64_svc_dispatch((uint8_t *)g_doms, sizeof(g_doms), (const uint8_t *)g_percpu,
                                     sizeof(g_percpu), (uint8_t *)io, sizeof(io));
  (void)KS_OP(A64_KS_OP_UNLOCK_PAIR, KS_SCHED_LOCK, KS_PERMIT_LOCK);
  int64_t ret = (int64_t)io[0];
  uint64_t out_x1 = io[7];
  uint64_t out_x2 = 0ULL;
  if (act == 1LL) {
    ret = a64_ipc_send(cpu, (uint32_t)io[0], a0, a1, a2, a3);
  } else if (act == 2LL || act == 3LL) {
    ret = a64_ipc_recv_msg(cpu, (uint32_t)io[0], a0, a1, (act == 3LL) ? 1 : 0, &out_x1, &out_x2);
  } else if (act == 4LL) {
    ret = a64_virtio_sys_blk_io((uint32_t)io[0], (uint32_t)io[1], io[2], a1, a2, a3);
  } else if (act == 5LL) {
    ret = a64_floor_advance_commit(&out_x1);
  } else if (act == 6LL) {
    ret = a64_spawn_certified_domain((uint32_t)a1);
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
  if (intid < 1020U || intid > 1023U) {
    a64_gicv3_eoi(intid);
  }
}

int a64_boot_or_halt(void) {
  int rc = (a64_gicv3_init() != 0) ? -1
         : (a64_virtio_probe_all() != 0 || a64_virtio_bind_all_roles() != 0) ? -2
         : (a64_capstone_stage1_verify() != 0) ? -3 : 0;
  if (rc != 0) {
    (void)KS_OP(A64_KS_OP_STORE_REL, KS_HEALTH_STATE, (int64_t)HEALTH_DEGRADED);
  }
  return rc;
}

void a64_kernel_main(uint64_t dtb_pa) {
  (void)dtb_pa;
  a64_el1_init_cpu_id();
  a64_mmu_init_el1();
  (void)a64_boot_or_halt();
  a64_idle_el1();
}
