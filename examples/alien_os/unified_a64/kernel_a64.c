/* examples/alien_os/unified_a64/kernel_a64.c -- Tier-2 freestanding EL1 microkernel ABI locks,
 * BSS backing stores, and Stage-1 crypto/ELF leaf dispatch boundary (orchestration lives in
 * Pure-Alien a64_kcore_spec.aln + --strict-unpriv Typed Alien-S leaves; 0 FP/SIMD, 0 C atomics). */
#include "unified_a64.h"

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

a64_el1_fault_info_t g_el1_fatal_fault = {0U, 0U, 0ULL, 0ULL, 0ULL};
a64_snapshot_t g_snaps[A64_MAX_SNAPS];
uint8_t g_dom_ram_pool[A64_MAX_SNAPS][A64_DOM_MAX_PAGES * A64_PG_SZ] __attribute__((aligned(4096)));
uint8_t a64_pq_scratch[A64_MLDSA65_SCRATCH_BYTES] __attribute__((aligned(4096)));
a64_s1_t g_s1;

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

/* Dispatches Stage-1 crypto, AOSC/AOSSLOT1/AOSB1, hybrid-PQ, release-admit, and ELF64 leaves. */
int64_t a64_s1_cap_act(int64_t act, uint8_t *base, uint64_t *cmd) {
  a64_s1_t *s1 = &g_s1;
  if (act == 4LL)
    return cap_crc32c(base + cmd[2], cmd[3], (int64_t)cmd[3]);
  if (act == 5LL)
    return cap_aosc_valid(s1->aosc_buf + cmd[2], 128ULL);
  if (act == 6LL)
    return cap_aosc_check(s1->aosc_buf + cmd[2], 128ULL);
  if (act == 7LL)
    return cap_aosslot1_frame_check((const uint8_t *)s1->fst + 104U, 20ULL, (int64_t)cmd[2]);
  if (act == 8LL)
    return cap_sha256(base + cmd[2], cmd[3], base + cmd[4], 32ULL, s1->scratch, 512ULL);
  if (act == 9LL)
    return cap_aosb1_leaf(base + cmd[2], cmd[3], base + cmd[4], 32ULL, s1->scratch, 512ULL);
  if (act == 10LL)
    return cap_aosb1_node((const uint8_t *)s1->cids, cmd[2], base + cmd[3], 32ULL, s1->scratch,
                          512ULL);
  if (act == 11LL) {
    s1->sig_io[6] =
        (cap_ed25519_verify((uint8_t *)s1->sig_io + 104U, 96ULL, (uint8_t *)s1->sig_io + 64U,
                            A64_SIGBLK_STMT_BYTES, s1->scratch, sizeof(s1->scratch)) == 1LL);
    s1->sig_io[7] = (cap_mldsa65_verify(CAP_A64_AOST1_ML_PK, A64_MLDSA65_PK_BYTES,
                                        (uint8_t *)s1->sig_io + 200U, A64_SIGBLK_PQ_INPUT_BYTES,
                                        a64_pq_scratch, sizeof(a64_pq_scratch)) == 0LL);
    return 0LL;
  }
  if (act == 12LL)
    return cap_hybrid_sig_count((uint8_t *)s1->sig_io + 3560U, s1->sig_io[0]);
  if (act == 13LL)
    return cap_ba_release_admit((const uint8_t *)s1->ba_pack, 144ULL);
  return elf_hdr_check_a64(base + cmd[2], cmd[3]);
}
