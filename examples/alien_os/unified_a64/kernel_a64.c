/* examples/alien_os/unified_a64/kernel_a64.c -- Tier-2 freestanding EL1 microkernel boundary:
 * delegates AOSFLR1 dual-mirror floor 4-state atomic CAS, Stage-1 AOSC/AOSSLOT1/SIG-HYBRID-1/AOSU1/
 * AOSA1/ELF64 orchestration, atomic spinlocks, capabilities, IPC, Cut-1/Cut-2 reap, and EL1 fatal
 * fault recording to MIR-verified --strict-unpriv Typed Alien-S leaves (0 FP/SIMD, 0 C atomics). */
#include "unified_a64.h"

#ifdef A64_HOST_TEST
#include <string.h>
#define A64_HOST_VIS
#else
#define A64_HOST_VIS static
#endif

extern int64_t aos_a64_s1_orch_step(uint8_t *s1, uint64_t sl, uint8_t *ks, uint64_t kl, uint8_t *d,
                                    uint64_t dl);
extern int64_t aos_a64_kern_step(uint8_t *kio, uint64_t il, uint8_t *ks, uint64_t kl, uint8_t *d,
                                 uint64_t dl);
extern int64_t aos_a64_floor_select_dual(const uint8_t *s0, uint64_t l0, const uint8_t *s8,
                                         uint64_t l8, uint8_t *o, uint64_t ol);
extern int64_t aos_a64_s1_check_op(uint8_t *a, uint64_t al, const uint8_t *b, uint64_t bl,
                                   uint8_t *io, uint64_t il);
extern int64_t aos_a64_aosu1_check_and_pack(const uint8_t *u, uint64_t ul, const uint8_t *k,
                                            uint64_t kl, uint8_t *ba, uint64_t bl);
extern int64_t aos_a64_s1_slot_io_step(uint8_t *d, uint64_t dl, const uint8_t *c, uint64_t cl,
                                       uint8_t *st, uint64_t sl);
extern int64_t aos_a64_s1_merkle_step(const uint8_t *b, uint64_t bl, uint8_t *c, uint64_t cl,
                                      uint8_t *st, uint64_t sl);
extern int64_t aos_a64_s1_slot_frame_step(const uint8_t *s, uint64_t sl, uint8_t *d, uint64_t dl,
                                          uint8_t *st, uint64_t stl);
extern int64_t aos_a64_s1_bundle_step(const uint8_t *u, uint64_t ul, const uint8_t *v, uint64_t vl,
                                      uint8_t *st, uint64_t sl);
extern int64_t aos_a64_sigblk_step(const uint8_t *s, uint64_t sl, const uint8_t *k, uint64_t kl,
                                   uint8_t *io, uint64_t il);
extern int64_t aos_a64_snap_store(uint8_t *sn, uint64_t sl, int64_t did, const uint8_t *im,
                                  uint64_t il);
extern int64_t aos_a64_cap_permit_locked(uint8_t *ks, uint64_t kl, const uint8_t *d, uint64_t dl,
                                         int64_t ch, int64_t rq);
extern int64_t aos_a64_el1_fatal_record(uint8_t *ks, uint64_t kl, uint8_t *fi, uint64_t fl,
                                        const uint8_t *a, uint64_t al);
extern int64_t aos_a64_spawn_plan(const uint8_t *d, uint64_t dl, const uint8_t *sn, uint64_t sl,
                                  uint8_t *io, uint64_t il);
extern int64_t aos_a64_spawn_prep_pages(const uint8_t *e, uint64_t el, uint8_t *p, uint64_t pl,
                                        uint8_t *pn, uint64_t pnl);
extern int64_t aos_a64_dom_init_record(uint8_t *d, uint64_t dl, const uint8_t *a, uint64_t al);
extern int64_t aos_a64_reap_begin(const uint8_t *d, uint64_t dl, uint8_t *sc, uint64_t sl,
                                  uint8_t *m, uint64_t ml);
extern int64_t aos_a64_reap_scan_l3_heap(const uint8_t *l3, uint64_t ll, int64_t lo, int64_t hi,
                                         uint8_t *o, uint64_t ol);
extern int64_t aos_a64_reap_purge_all_peers(uint8_t *d, uint64_t dl, uint8_t *sc, uint64_t sl,
                                            const uint8_t *a, uint64_t al);
extern int64_t aos_a64_reap_finish_locked(uint8_t *ks, uint64_t kl, uint8_t *d, uint64_t dl);
extern int64_t aos_a64_sched_pick_runnable(uint8_t *d, uint64_t dl, uint8_t *pc, uint64_t pl,
                                           int64_t cpu);
extern int64_t aos_a64_svc_dispatch(uint8_t *d, uint64_t dl, const uint8_t *pc, uint64_t pl,
                                    uint8_t *io, uint64_t il);
extern int64_t aos_a64_el0_fault_detach(uint8_t *d, uint64_t dl, uint8_t *pc, uint64_t pl,
                                        int64_t cpu, int64_t cs);
extern int64_t aos_a64_ipc_send_pre(uint8_t *d, uint64_t dl, const uint8_t *l3, uint64_t ll,
                                    uint8_t *a, uint64_t al);
extern int64_t aos_a64_ipc_pick_rx_va(const uint8_t *l3, uint64_t ll, int64_t h, int64_t o);
extern int64_t aos_a64_ipc_recv_locked(uint8_t *ks, uint64_t kl, uint8_t *c, uint64_t cl,
                                       uint8_t *io, uint64_t il);

#define A64_DOM_MAX_PAGES 67U

typedef struct {
  uint32_t valid, dom_id;
  uint64_t len;
  uint8_t elf[A64_MAX_ELF_BYTES];
} a64_snapshot_t;

typedef struct {
  uint8_t sec0[512];
  uint64_t flr_meta[5], cmd[24];
  uint8_t sec8[512];
  a64_floor_state_t flr;
  uint64_t _pad0;
} a64_flr_ctx_t;

typedef struct {
  a64_flr_ctx_t base;
  a64_boot_info_t bi;
  uint8_t aosu1_hash[32], got_cid[32];
  uint64_t chk_io[2], ba_pack[22], fst[16], bst[32], io_st[8], mk_st[6], sig_io[528];
  uint8_t chunk[4096], cids[64][32], scratch[8192], aosc_buf[8192], aosu1_buf[65544];
  uint8_t sig_buf[55296], verify_buf[A64_MAX_ELF_BYTES + 4104U];
} a64_s1_t;

typedef struct {
  uint64_t sub_io[10], hdr[8], ctl[5], scrub[256], sv[41];
} a64_kio_t;

enum {
  S1_OP_FLOOR_RD = 1,
  S1_OP_FLOOR_ADV = 2,
  S1_OP_HYBRID_PQ = 3,
  S1_OP_VERIFY = 4,
  KOP_SPAWN = 1,
  KOP_REAP = 2,
  KOP_DISPATCH = 3,
  KOP_EL0_SYNC = 4,
  KOP_SVC = 5,
  KOP_BOOT = 8
};

a64_el1_fault_info_t g_el1_fatal_fault = {0U, 0U, 0ULL, 0ULL, 0ULL};
A64_HOST_VIS a64_snapshot_t g_snaps[A64_MAX_SNAPS];
A64_HOST_VIS uint8_t g_dom_ram_pool[A64_MAX_SNAPS][A64_DOM_MAX_PAGES * A64_PG_SZ]
    __attribute__((aligned(4096)));
uint8_t a64_pq_scratch[A64_MLDSA65_SCRATCH_BYTES] __attribute__((aligned(4096)));
static a64_s1_t g_s1;

_Static_assert((A64_BOOT_INFO_GPA & (A64_PG_SZ - 1ULL)) == 0ULL &&
                   A64_BOOT_INFO_GPA >= A64_RAM_PA_BASE + 0x01000000ULL &&
                   A64_BOOT_INFO_GPA + A64_PG_SZ <= A64_DMA_PA_BASE && A64_U_LO < A64_U_ELF_HI &&
                   A64_U_ELF_HI <= A64_U_HEAP_LO && A64_U_HEAP_LO < A64_U_HEAP_HI &&
                   A64_U_HEAP_HI <= A64_U_STACK_PG_VA &&
                   A64_U_STACK_PG_VA + A64_PG_SZ == A64_U_HI &&
                   A64_DOM_NIC <= A64_IPC_SRC_DOM_MASK &&
                   A64_MAX_DOM_GEN == ((1ULL << (64U - A64_IPC_SRC_GEN_SHIFT)) - 1ULL),
               "Address map and IPC identity packing invariants violated");
_Static_assert(sizeof(a64_dom_t) == 1304U && sizeof(a64_ipc_entry_t) == 24U &&
                   sizeof(a64_cap_entry_t) == 24U && sizeof(a64_floor_state_t) == 24U &&
                   sizeof(a64_boot_info_t) == 56U && sizeof(a64_percpu_t) == 24U &&
                   offsetof(a64_dom_t, d_state) == 4U && offsetof(a64_dom_t, dom_id) == 8U &&
                   offsetof(a64_dom_t, critical) == 12U && offsetof(a64_dom_t, ipc_closed) == 16U &&
                   offsetof(a64_dom_t, move_inflight_cnt) == 24U &&
                   offsetof(a64_dom_t, ready_ver) == 32U && offsetof(a64_dom_t, dom_gen) == 48U &&
                   offsetof(a64_dom_t, loaded_cpu_mask) == 56U &&
                   offsetof(a64_dom_t, l3_pt) == 88U &&
                   offsetof(a64_dom_t, move_slot_state) == 96U &&
                   offsetof(a64_dom_t, move_slot_pa) == 192U &&
                   offsetof(a64_dom_t, move_slot_va) == 256U &&
                   offsetof(a64_dom_t, ipc_q_head) == 320U && offsetof(a64_dom_t, ipc_q) == 328U &&
                   offsetof(a64_dom_t, ipc_rep_valid) == 520U &&
                   offsetof(a64_dom_t, ipc_rep_slot) == 536U && offsetof(a64_dom_t, caps) == 920U,
               "Kernel struct layouts must match a64_os_{stage1,ipc}_leaves.aln");
_Static_assert(sizeof(a64_snapshot_t) == 262160U && offsetof(a64_snapshot_t, valid) == 0U &&
                   offsetof(a64_snapshot_t, dom_id) == 4U && offsetof(a64_snapshot_t, len) == 8U &&
                   offsetof(a64_snapshot_t, elf) == 16U && sizeof(g_snaps) == 1048640U &&
                   sizeof(g_dom_ram_pool[0]) == 274432U && sizeof(g_dom_ram_pool) == 1097728U &&
                   sizeof(a64_pq_scratch) == A64_MLDSA65_SCRATCH_BYTES &&
                   A64_MLDSA65_SCRATCH_BYTES >= A64_MLDSA65_SCRATCH_MIN,
               "Snapshot, 274432 B domain RAM-pool, and PQ-scratch layouts must match ABI");
_Static_assert(sizeof(a64_flr_ctx_t) == 1288U && offsetof(a64_flr_ctx_t, flr_meta) == 512U &&
                   offsetof(a64_flr_ctx_t, cmd) == 552U && offsetof(a64_flr_ctx_t, sec8) == 744U &&
                   offsetof(a64_flr_ctx_t, flr) == 1256U && sizeof(a64_s1_t) == 415936U &&
                   offsetof(a64_s1_t, bi) == 1288U && offsetof(a64_s1_t, aosu1_hash) == 1344U &&
                   offsetof(a64_s1_t, got_cid) == 1376U && offsetof(a64_s1_t, chk_io) == 1408U &&
                   offsetof(a64_s1_t, ba_pack) == 1424U && offsetof(a64_s1_t, fst) == 1600U &&
                   offsetof(a64_s1_t, bst) == 1728U && offsetof(a64_s1_t, io_st) == 1984U &&
                   offsetof(a64_s1_t, mk_st) == 2048U && offsetof(a64_s1_t, sig_io) == 2096U &&
                   offsetof(a64_s1_t, chunk) == 6320U && offsetof(a64_s1_t, cids) == 10416U &&
                   offsetof(a64_s1_t, aosc_buf) == 20656U &&
                   offsetof(a64_s1_t, aosu1_buf) == 28848U &&
                   offsetof(a64_s1_t, sig_buf) == 94392U &&
                   offsetof(a64_s1_t, verify_buf) == 149688U && sizeof(a64_kio_t) == 2560U &&
                   offsetof(a64_kio_t, hdr) == 80U && offsetof(a64_kio_t, ctl) == 144U &&
                   offsetof(a64_kio_t, scrub) == 184U && offsetof(a64_kio_t, sv) == 2232U,
               "a64_s1_t and a64_kio_t layouts must match a64_os_{s1_orch,kernel2}_leaves.aln");

#ifdef A64_HOST_TEST
static const a64_boot_info_t *g_host_boot_info = NULL;
static a64_host_hook_fn_t g_host_floor_pre_write_hook = NULL;
void a64_host_set_boot_info(const a64_boot_info_t *bi) { g_host_boot_info = bi; }
void a64_host_set_floor_pre_write_hook(a64_host_hook_fn_t hook) {
  g_host_floor_pre_write_hook = hook;
}
static const a64_boot_info_t *a64_get_boot_info(void) { return g_host_boot_info; }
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
  for (size_t i = 0U; i < n; i++) {
    d[i] = (uint8_t)c;
  }
  return dst;
}
static const a64_boot_info_t *a64_get_boot_info(void) {
  return (const a64_boot_info_t *)(uintptr_t)A64_PA_TO_KVA(A64_BOOT_INFO_GPA);
}
#endif

/* Generation-pinned capability check under PermitLock delegating to aos_a64_cap_permit_locked. */
int a64_cap_permit(const a64_dom_t *caller, uint64_t cap_handle, uint32_t req_obj,
                   uint32_t req_perm) {
  if (caller == NULL) {
    return 0;
  }
  int64_t req = (int64_t)((uint64_t)req_obj | ((uint64_t)req_perm << 32));
  return (int)aos_a64_cap_permit_locked((uint8_t *)&g_kstate, sizeof(g_kstate),
                                        (const uint8_t *)caller, sizeof(*caller),
                                        (int64_t)cap_handle, req);
}

static void a64_scrub_pa_list(const uint64_t *pas, int64_t cnt) {
  for (int64_t i = 0LL; i < cnt; i++) {
    if (pas[i] != 0ULL) {
      (void)aos_a64_memzero_u64((uint8_t *)(uintptr_t)A64_PA_TO_KVA(pas[i]), A64_PG_SZ);
    }
  }
}

/* Executes Stage-1 / AOSFLR1 Floor / C-PQ1 Hybrid-PQ boundary actions emitted by
 * aos_a64_s1_orch_step, routing every verification step directly into the authoritative hardened
 * a64_os_stage1_leaves. */
static int64_t a64_s1_exec(a64_flr_ctx_t *ctx, uint64_t blen, uint64_t op, uint64_t aux0,
                           uint64_t *aux_out) {
  uint8_t *base = (uint8_t *)ctx;
  uint64_t *cmd = ctx->cmd;
  a64_s1_t *s1 = &g_s1;
  memset(cmd, 0, sizeof(ctx->cmd));
  cmd[0] = op;
  cmd[19] = aux0;
  for (;;) {
    int64_t act = aos_a64_s1_orch_step(base, blen, (uint8_t *)&g_kstate, sizeof(g_kstate),
                                       (uint8_t *)g_doms, sizeof(g_doms));
    if (act == 0LL) {
      if (aux_out != NULL) {
        *aux_out = cmd[2];
      }
      return (int64_t)cmd[1];
    }
    int64_t r = 0LL;
    switch (act) {
    case 1LL:
    case 2LL:
    case 3LL:
      r = a64_vio_run(A64_VIO_RUN_XFER, cmd[2],
                      (act == 1LL)   ? 0ULL
                      : (act == 2LL) ? 1ULL
                                     : 4ULL,
                      (act == 3LL) ? 0ULL : cmd[3], (act == 3LL) ? 0ULL : cmd[5], 0ULL, 0ULL,
                      (act == 3LL) ? NULL : (base + cmd[4]));
      break;
    case 4LL:
      r = cap_crc32c(base + cmd[2], cmd[3], (int64_t)cmd[3]);
      break;
    case 5LL:
      r = cap_aosc_valid(s1->aosc_buf + cmd[2], 128ULL);
      break;
    case 6LL:
      r = cap_aosc_check(s1->aosc_buf + cmd[2], 128ULL);
      break;
    case 7LL:
      r = cap_aosslot1_frame_check((const uint8_t *)s1->fst + 104U, 20ULL, (int64_t)cmd[2]);
      break;
    case 8LL:
      r = cap_sha256(base + cmd[2], cmd[3], base + cmd[4], 32ULL, s1->scratch, 512ULL);
      break;
    case 9LL:
      r = cap_aosb1_leaf(base + cmd[2], cmd[3], base + cmd[4], 32ULL, s1->scratch, 512ULL);
      break;
    case 10LL:
      r = cap_aosb1_node((const uint8_t *)s1->cids, cmd[2], base + cmd[3], 32ULL, s1->scratch,
                         512ULL);
      break;
    case 11LL:
      s1->sig_io[6] =
          (cap_ed25519_verify((uint8_t *)s1->sig_io + 104U, 96ULL, (uint8_t *)s1->sig_io + 64U,
                              A64_SIGBLK_STMT_BYTES, s1->scratch, sizeof(s1->scratch)) == 1LL);
      s1->sig_io[7] = (cap_mldsa65_verify(CAP_A64_AOST1_ML_PK, A64_MLDSA65_PK_BYTES,
                                          (uint8_t *)s1->sig_io + 200U, A64_SIGBLK_PQ_INPUT_BYTES,
                                          a64_pq_scratch, sizeof(a64_pq_scratch)) == 0LL);
      break;
    case 12LL:
      r = cap_hybrid_sig_count((uint8_t *)s1->sig_io + 3560U, s1->sig_io[0]);
      break;
    case 13LL:
      r = cap_ba_release_admit((const uint8_t *)s1->ba_pack, 144ULL);
      break;
    case 14LL:
      r = elf_hdr_check_a64(base + cmd[2], cmd[3]);
      break;
    case 15LL:
      r = (cmd[2] == 0ULL) ? aos_a64_memzero_u64((uint8_t *)g_snaps, sizeof(g_snaps))
                           : aos_a64_snap_store((uint8_t *)g_snaps, sizeof(g_snaps),
                                                (int64_t)cmd[3], base + cmd[4], cmd[5]);
      break;
    case 16LL:
      r = a64_vio_run(A64_VIO_RUN_HANDOFF, 0ULL, 0ULL, 0ULL, 0ULL, 0ULL, 0ULL, NULL);
      break;
    case 17LL:
      r = a64_spawn_certified_domain((uint32_t)cmd[2]);
      break;
    case 18LL:
#ifdef A64_HOST_TEST
      if (g_host_floor_pre_write_hook != NULL) {
        g_host_floor_pre_write_hook();
      }
#endif
      break;
    case 19LL:
      r = aos_a64_floor_select_dual(ctx->sec0, sizeof(ctx->sec0), ctx->sec8, sizeof(ctx->sec8),
                                    (uint8_t *)&ctx->flr, sizeof(ctx->flr));
      break;
    case 20LL:
      r = aos_a64_s1_check_op((cmd[2] == 0ULL) ? (uint8_t *)&g_kstate : (base + cmd[2]), cmd[3],
                              base + cmd[4], cmd[5], (uint8_t *)s1->chk_io, sizeof(s1->chk_io));
      break;
    case 21LL:
      r = aos_a64_s1_slot_frame_step(base + cmd[2], cmd[3], s1->aosu1_buf, sizeof(s1->aosu1_buf),
                                     (uint8_t *)s1->fst, sizeof(s1->fst));
      break;
    case 22LL:
      r = aos_a64_s1_slot_io_step(base + cmd[2], cmd[3], s1->chunk, sizeof(s1->chunk),
                                  (uint8_t *)s1->io_st, sizeof(s1->io_st));
      break;
    case 23LL:
      r = aos_a64_s1_merkle_step(base + cmd[2], cmd[3], (uint8_t *)s1->cids, sizeof(s1->cids),
                                 (uint8_t *)s1->mk_st, sizeof(s1->mk_st));
      break;
    case 24LL:
      r = aos_a64_sigblk_step(s1->sig_buf, cmd[2], CAP_A64_AOST1_KEYS_SLICE, 96ULL,
                              (uint8_t *)s1->sig_io, sizeof(s1->sig_io));
      break;
    case 25LL:
      r = aos_a64_aosu1_check_and_pack(s1->aosu1_buf, cmd[2], (const uint8_t *)&g_kstate,
                                       sizeof(g_kstate), (uint8_t *)s1->ba_pack,
                                       sizeof(s1->ba_pack));
      break;
    case 26LL:
      r = aos_a64_s1_bundle_step(s1->aosu1_buf, cmd[2], s1->verify_buf, sizeof(s1->verify_buf),
                                 (uint8_t *)s1->bst, sizeof(s1->bst));
      break;
    }
    cmd[1] = (uint64_t)r;
  }
}

/* Executes EL1 domain spawn, H2 Cut-2 reap, scheduler dispatch, EL0 sync/fault, closed-world IPC,
 * SVC dispatch, and boot_or_halt actions emitted by aos_a64_kern_step via authoritative ipc leaves.
 */
static int64_t a64_kern_run(uint64_t op, uint64_t a0, uint64_t a1, uint64_t a2, uint64_t a3,
                            uint64_t a4, uint64_t *ox1, uint64_t *ox2) {
  a64_kio_t kio;
  memset(&kio, 0, sizeof(kio));
  uint32_t cpu = a64_cpu_id();
  kio.hdr[0] = op;
  kio.ctl[0] = cpu;
#ifdef A64_HOST_TEST
  kio.ctl[1] = 1ULL;
#endif
  kio.ctl[3] = g_percpu[cpu].loaded_slot;
  kio.ctl[4] = g_percpu[cpu].loaded_gen;
  kio.sv[0] = a0;
  kio.sv[1] = a1;
  kio.sv[2] = a2;
  kio.sv[3] = a3;
  kio.sv[4] = a4;
  static const uint8_t dummy_l3[1] = {0U};
  for (;;) {
    int64_t act = aos_a64_kern_step((uint8_t *)&kio, sizeof(kio), (uint8_t *)&g_kstate,
                                    sizeof(g_kstate), (uint8_t *)g_doms, sizeof(g_doms));
    if (act == 0LL) {
      if (ox1 != NULL) {
        *ox1 = kio.hdr[2];
      }
      if (ox2 != NULL) {
        *ox2 = kio.hdr[3];
      }
      return (int64_t)kio.hdr[1];
    }
    uint64_t sub = kio.hdr[7];
    uint32_t sl = (uint32_t)kio.hdr[2];
    int64_t r = 0LL;
    switch (act) {
    case 1LL:
      if ((sub == 0ULL || sub == 1ULL || sub == 3ULL || sub > 6ULL) && sl >= ST_ND) {
        return -22LL;
      }
      if (sub == 0ULL) {
        r = aos_a64_dom_init_record((uint8_t *)&g_doms[sl], sizeof(g_doms[sl]),
                                    (const uint8_t *)kio.sub_io, 80ULL);
      } else if (sub == 1ULL) {
        r = aos_a64_reap_begin((const uint8_t *)&g_doms[sl], sizeof(g_doms[sl]),
                               (uint8_t *)kio.scrub, sizeof(kio.scrub), (uint8_t *)kio.sub_io,
                               32ULL);
      } else if (sub == 2ULL) {
        r = aos_a64_reap_purge_all_peers((uint8_t *)g_doms, sizeof(g_doms), (uint8_t *)kio.scrub,
                                         sizeof(kio.scrub), (const uint8_t *)kio.sub_io, 32ULL);
      } else if (sub == 3ULL) {
        r = aos_a64_reap_finish_locked((uint8_t *)&g_kstate, sizeof(g_kstate),
                                       (uint8_t *)&g_doms[sl], sizeof(g_doms[sl]));
      } else if (sub == 4ULL) {
        r = aos_a64_sched_pick_runnable((uint8_t *)g_doms, sizeof(g_doms), (uint8_t *)g_percpu,
                                        sizeof(g_percpu), (int64_t)cpu);
      } else if (sub == 5ULL) {
        r = aos_a64_el0_fault_detach((uint8_t *)g_doms, sizeof(g_doms), (uint8_t *)g_percpu,
                                     sizeof(g_percpu), (int64_t)cpu, (int64_t)kio.hdr[2]);
      } else if (sub == 6ULL) {
        r = aos_a64_svc_dispatch((uint8_t *)g_doms, sizeof(g_doms), (const uint8_t *)g_percpu,
                                 sizeof(g_percpu), (uint8_t *)kio.sub_io, 64ULL);
      } else {
        r = aos_a64_ipc_recv_locked((uint8_t *)&g_kstate, sizeof(g_kstate), (uint8_t *)&g_doms[sl],
                                    sizeof(g_doms[sl]), (uint8_t *)kio.sub_io, 56ULL);
      }
      break;
    case 2LL:
      if (sub == 0ULL) {
        r = aos_a64_spawn_plan((const uint8_t *)g_doms, sizeof(g_doms), (const uint8_t *)g_snaps,
                               sizeof(g_snaps), (uint8_t *)kio.sub_io, 32ULL);
      } else if (sub == 1ULL) {
        if (sl >= A64_MAX_SNAPS) {
          return -22LL;
        }
        r = elf_hdr_check_a64(g_snaps[sl].elf, g_snaps[sl].len);
      } else {
        if (sl >= A64_MAX_SNAPS || sl >= ST_ND) {
          return -22LL;
        }
        r = aos_a64_spawn_prep_pages(g_snaps[sl].elf, g_snaps[sl].len, g_dom_ram_pool[sl],
                                     sizeof(g_dom_ram_pool[sl]), (uint8_t *)kio.scrub, 1672ULL);
      }
      break;
    case 3LL:
      if (sub == 0ULL) {
        uint64_t l0 = 0ULL;
        uint64_t *l3 = NULL;
        r = a64_mmu_init_dom_tables(sl, &l0, &l3);
        kio.hdr[2] = l0;
        kio.hdr[3] = (uint64_t)(uintptr_t)l3;
      } else if (sub == 1ULL) {
        (void)a64_mmu_init_dom_tables(sl, NULL, NULL);
        if (kio.hdr[3] != 0ULL) {
          a64_tlbi_asid(sl);
        }
      } else if (sub == 2ULL) {
        uint32_t psl = (uint32_t)(kio.hdr[5] >> 32);
        uint32_t poff = (uint32_t)kio.hdr[5];
        if (psl >= A64_MAX_SNAPS || (poff & (A64_PG_SZ - 1u)) != 0u ||
            poff > sizeof(g_dom_ram_pool[0]) - A64_PG_SZ) {
          return -22LL;
        }
        r = a64_mmu_pte_op((uint64_t *)(uintptr_t)kio.hdr[2], A64_MMU_OP_MAP, kio.hdr[3],
                           (uint16_t)kio.hdr[4], a64_kva_to_pa(&g_dom_ram_pool[psl][poff]),
                           (int64_t)kio.hdr[6]);
      } else if (sub == 3ULL || sub == 7ULL) {
        if (sl >= ST_ND) {
          return -22LL;
        }
        r = a64_mmu_pte_op(g_doms[sl].l3_pt, (sub == 3ULL) ? A64_MMU_OP_TOMBSTONE : A64_MMU_OP_MAP,
                           kio.hdr[3], (uint16_t)kio.hdr[4], kio.hdr[5], (int64_t)kio.hdr[6]);
      } else if (sub == 4ULL) {
        a64_mmu_switch_ttbr0_idle();
      } else if (sub == 5ULL) {
        a64_ttbr0_activate(kio.hdr[2], (uint16_t)kio.hdr[3]);
        a64_enter_el0(kio.hdr[4], kio.hdr[5]);
      } else {
        a64_tlbi_asid(sl);
      }
      break;
    case 4LL:
      (void)a64_vio_run(A64_VIO_RUN_OWNER, kio.hdr[2], kio.hdr[3], kio.hdr[4], 0ULL, 0ULL, 0ULL,
                        NULL);
      break;
    case 5LL:
      if (sub == 0ULL) {
        a64_scrub_pa_list(kio.scrub, (int64_t)kio.hdr[2]);
      } else if (sub == 1ULL) {
        (void)aos_a64_memzero_u64((uint8_t *)(uintptr_t)A64_PA_TO_KVA(kio.hdr[2]), A64_PG_SZ);
      } else if (sub == 2ULL) {
        if (sl >= A64_MAX_SNAPS) {
          return -22LL;
        }
        r = (int64_t)a64_kva_to_pa(&g_dom_ram_pool[sl][0]);
      } else {
        if (sl >= A64_MAX_SNAPS) {
          return -22LL;
        }
        (void)aos_a64_memzero_u64(g_dom_ram_pool[sl], sizeof(g_dom_ram_pool[sl]));
      }
      break;
    case 6LL: {
      uint64_t *l3ptr = (sl < ST_ND) ? g_doms[sl].l3_pt : NULL;
      const uint8_t *l3p = (l3ptr != NULL) ? (const uint8_t *)l3ptr : dummy_l3;
      uint64_t l3l = (l3ptr != NULL) ? A64_PG_SZ : 0ULL;
      if (sub == 0ULL && l3l != 0ULL) {
        r = aos_a64_reap_scan_l3_heap(l3p, l3l, (int64_t)kio.hdr[3], (int64_t)kio.hdr[4],
                                      (uint8_t *)kio.scrub, sizeof(kio.scrub));
        if (kio.hdr[3] == 0ULL && kio.hdr[4] == 0ULL) {
          a64_scrub_pa_list(kio.scrub, r);
        } else {
          for (int64_t k = 0LL; k < r; k++) {
            (void)a64_mmu_pte_op(l3ptr, A64_MMU_OP_TOMBSTONE, kio.scrub[k], g_doms[sl].asid, 0ULL,
                                 0LL);
          }
        }
      } else if (sub == 1ULL) {
        r = aos_a64_ipc_send_pre((uint8_t *)g_doms, sizeof(g_doms), l3p, l3l, (uint8_t *)kio.sub_io,
                                 72ULL);
      } else if (sub == 2ULL) {
        r = (l3l != 0ULL)
                ? aos_a64_ipc_pick_rx_va(l3p, l3l, (int64_t)kio.hdr[3], (int64_t)kio.hdr[4])
                : 0LL;
      }
      break;
    }
    case 7LL:
      if (sub == 0ULL) {
        a64_gicv3_send_sgi0(kio.hdr[2]);
      } else if (sub == 1ULL) {
        a64_cpu_sev();
      } else {
        a64_cpu_yield();
      }
      break;
    case 8LL:
      r = (sub == 0ULL)
              ? a64_vio_run(A64_VIO_RUN_SYS_BLK, kio.sub_io[0], kio.sub_io[1], kio.sub_io[2],
                            kio.sub_io[3], kio.sub_io[4], kio.sub_io[5], NULL)
              : a64_floor_advance_commit(&kio.hdr[2]);
      break;
    case 9LL:
      r = (sub == 0ULL)   ? a64_gicv3_init()
          : (sub == 1ULL) ? a64_vio_run(A64_VIO_RUN_PROBE, 0ULL, 0ULL, 0ULL, 0ULL, 0ULL, 0ULL, NULL)
          : (sub == 2ULL) ? a64_vio_run(A64_VIO_RUN_BIND, 0ULL, 0ULL, 0ULL, 0ULL, 0ULL, 0ULL, NULL)
                          : a64_capstone_stage1_verify();
      break;
    case 10LL:
      r = a64_domain_reap_cut2(sl);
      break;
    }
    kio.hdr[1] = (uint64_t)r;
  }
}

/* Real AOSFLR1 dual-mirror floor read, CRC32C verification, and atomic commit via
 * virtio_mmio_a64.c. */
int a64_floor_read_dual(a64_floor_state_t *out) {
  if (out == NULL) {
    return -1;
  }
  a64_flr_ctx_t fbuf;
  int rc = (int)a64_s1_exec(&fbuf, sizeof(fbuf), S1_OP_FLOOR_RD, 0ULL, NULL);
  if (rc == 0) {
    *out = fbuf.flr;
  }
  return rc;
}

int64_t a64_floor_advance_commit(uint64_t *outcome_out) {
  a64_flr_ctx_t fbuf;
  uint64_t oc = 0ULL;
  int64_t rc = a64_s1_exec(&fbuf, sizeof(fbuf), S1_OP_FLOOR_ADV, 0ULL, &oc);
  if (outcome_out != NULL) {
    *outcome_out = oc;
  }
  return rc;
}

/* Stage-1 C-PQ1 Hybrid Post-Quantum Verification (Ed25519 + FIPS 204 ML-DSA-65 +
 * cap_hybrid_sig_count). */
int64_t a64_stage1_verify_hybrid_pq(const uint8_t aosu1_hash[32], const uint8_t *sig_buf,
                                    uint64_t sig_buf_len, uint64_t *out_n_valid) {
  if (out_n_valid != NULL) {
    *out_n_valid = 0ULL;
  }
  if (aosu1_hash == NULL || sig_buf == NULL || sig_buf_len > sizeof(g_s1.sig_buf)) {
    return A64_SIGBLK_ERR_FRAME;
  }
  memcpy(g_s1.aosu1_hash, aosu1_hash, sizeof(g_s1.aosu1_hash));
  memcpy(g_s1.sig_buf, sig_buf, (size_t)sig_buf_len);
  return a64_s1_exec(&g_s1.base, sizeof(g_s1), S1_OP_HYBRID_PQ, sig_buf_len, out_n_valid);
}

/* Full CAPSTONE-A64-V1 Stage-1 Boot Verification (zero duplicate crypto/parser/MMIO in C). */
int a64_capstone_stage1_verify(void) {
  const a64_boot_info_t *bi = a64_get_boot_info();
  if (bi == NULL) {
    return -1;
  }
  g_s1.bi = *bi;
  return (int)a64_s1_exec(&g_s1.base, sizeof(g_s1), S1_OP_VERIFY, 0ULL, NULL);
}

/* Certified EL0 domain bootstrap (init=2, files=3, blk_drv=40, nic_drv=46). */
int64_t a64_spawn_certified_domain(uint32_t dom_id) {
  return a64_kern_run(KOP_SPAWN, dom_id, 0ULL, 0ULL, 0ULL, 0ULL, NULL, NULL);
}

/* H2: Real Cut-2 slot reclamation: requires DS_DYING with zero loaded CPUs and zero inflight moves,
 * clears capabilities & 4-level TTBR0 tables, invalidates ASID, purges peers & scrubs backing RAM.
 */
int a64_domain_reap_cut2(uint32_t slot) {
  return (int)a64_kern_run(KOP_REAP, slot, 0ULL, 0ULL, 0ULL, 0ULL, NULL, NULL);
}

void a64_idle_el1(void) {
#ifdef A64_HOST_TEST
  (void)a64_kern_run(KOP_DISPATCH, 0ULL, 0ULL, 0ULL, 0ULL, 0ULL, NULL, NULL);
#else
  a64_el1_enable_irq_pan();
  for (;;) {
    if (a64_kern_run(KOP_DISPATCH, 0ULL, 0ULL, 0ULL, 0ULL, 0ULL, NULL, NULL) == 0LL) {
      a64_el1_wfi();
    }
  }
#endif
}

/* EL0 synchronous exception handler: routes SVC #0 to a64_handle_svc; on any other EL0 fault,
 * runs Cut-1 close under SchedLock, detaches the CPU, switches TTBR0 to idle, reaps Cut-2, and
 * redirects ERET to a64_idle_el1_trampoline with PAN=1. */
void a64_handle_el0_sync(a64_trap_frame_t *tf, uint64_t esr) {
  if (a64_kern_run(KOP_EL0_SYNC, esr, 0ULL, 0ULL, 0ULL, 0ULL, NULL, NULL) == 1LL) {
    a64_handle_svc(tf, esr);
    return;
  }
  tf->elr_el1 = (uint64_t)(uintptr_t)a64_idle_el1_trampoline;
  tf->spsr_el1 = A64_SPSR_EL1H_PAN;
}

/* Lock-free EL1 fatal fault handler: reads raw tpidr_el1 without hanging, latches HEALTH_DEGRADED
 * and records first-fault diagnostics via atomic CAS, then halts secondary cores or powers off via
 * PSCI. */
void a64_el1_fatal_fault(uint64_t esr, uint64_t far, uint64_t elr) {
  uint64_t args[4] = {(uint64_t)a64_cpu_id_raw(), esr, far, elr};
  if (aos_a64_el1_fatal_record((uint8_t *)&g_kstate, sizeof(g_kstate),
                               (uint8_t *)&g_el1_fatal_fault, sizeof(g_el1_fatal_fault),
                               (const uint8_t *)args, sizeof(args)) != 0LL) {
    a64_el1_wfe_halt();
    return;
  }
  a64_mmu_switch_ttbr0_idle();
  a64_el1_psci_system_off();
}

void a64_handle_svc(a64_trap_frame_t *tf, uint64_t esr) {
  (void)esr;
  uint64_t ox1 = 0ULL;
  uint64_t ox2 = 0ULL;
  tf->x[0] =
      (uint64_t)a64_kern_run(KOP_SVC, tf->x[0], tf->x[1], tf->x[2], tf->x[3], tf->x[8], &ox1, &ox2);
  tf->x[1] = ox1;
  tf->x[2] = ox2;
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
  return (int)a64_kern_run(KOP_BOOT, 0ULL, 0ULL, 0ULL, 0ULL, 0ULL, NULL, NULL);
}

void a64_kernel_main(uint64_t dtb_pa) {
  (void)dtb_pa;
  a64_el1_init_cpu_id();
  a64_mmu_init_el1();
  (void)a64_boot_or_halt();
  a64_idle_el1();
}
