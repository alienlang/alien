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
extern int64_t aos_a64_s1_leaf3(uint8_t *a, uint64_t al, uint8_t *b, uint64_t bl, uint8_t *c,
                                uint64_t cl);
extern int64_t aos_a64_kern_step(uint8_t *kio, uint64_t il, uint8_t *ks, uint64_t kl, uint8_t *d,
                                 uint64_t dl);
extern int64_t aos_a64_k_leaf3(uint8_t *a, uint64_t al, uint8_t *b, uint64_t bl, uint8_t *c,
                               uint64_t cl);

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
A64_HOST_VIS a64_snapshot_t g_snaps[A64_MAX_SNAPS];
A64_HOST_VIS uint8_t g_dom_ram_pool[A64_MAX_SNAPS][A64_DOM_MAX_PAGES * A64_PG_SZ]
    __attribute__((aligned(4096)));
uint8_t a64_pq_scratch[A64_MLDSA65_SCRATCH_BYTES] __attribute__((aligned(4096)));
A64_HOST_VIS a64_s1_t g_s1;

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

#ifndef A64_HOST_TEST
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
#endif

/* Executes Stage-1 / AOSFLR1 Floor / C-PQ1 Hybrid-PQ boundary actions emitted by
 * aos_a64_s1_orch_step (op: 1=floor_read, 2=floor_adv, 3=hybrid_pq, 4=stage1_verify), routing
 * every verification step directly into the authoritative hardened a64_os_stage1_leaves. */
int64_t a64_s1_run(uint64_t op, uint64_t aux0, uint64_t *aux_out) {
  a64_flr_ctx_t fbuf;
  a64_flr_ctx_t *ctx = (op <= 2ULL) ? &fbuf : &g_s1.base;
  if (op == A64_S1_OP_STAGE1) {
#ifdef A64_HOST_TEST
    const a64_boot_info_t *bi = a64_host_event(0U);
#else
    const a64_boot_info_t *bi =
        (const a64_boot_info_t *)(uintptr_t)A64_PA_TO_KVA(A64_BOOT_INFO_GPA);
#endif
    if (bi == NULL) {
      return -1LL;
    }
    g_s1.bi = *bi;
  }
  uint8_t *base = (uint8_t *)ctx;
  uint64_t *cmd = ctx->cmd;
  a64_s1_t *s1 = &g_s1;
  memset(cmd, 0, sizeof(ctx->cmd));
  cmd[0] = op;
  cmd[19] = aux0;
  for (;;) {
    int64_t act =
        aos_a64_s1_orch_step(base, (op <= 2ULL) ? sizeof(fbuf) : sizeof(g_s1), (uint8_t *)&g_kstate,
                             sizeof(g_kstate), (uint8_t *)g_doms, sizeof(g_doms));
    if (act == 0LL) {
      if (aux_out != NULL) {
        if (op == A64_S1_OP_FLOOR_READ && (int64_t)cmd[1] == 0LL) {
          memcpy(aux_out, &ctx->flr, sizeof(ctx->flr));
        } else {
          *aux_out = cmd[2];
        }
      }
      return (int64_t)cmd[1];
    }
    int64_t r = 0LL;
    switch (act) {
    case 1LL:
      r = a64_vio_run(cmd[23] >> 32, cmd[2], (uint32_t)cmd[23], cmd[3], cmd[5], 0ULL, 0ULL,
                      (cmd[4] == ~0ULL) ? NULL : (base + cmd[4]));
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
      /* Pass s1->chk_io (offset 1408, where aos_a64_s1_phase_ab wrote did=0) to scrub g_snaps. */
      r = aos_a64_s1_leaf3((uint8_t *)g_snaps, sizeof(g_snaps), base, 0ULL, (uint8_t *)s1->chk_io,
                           8ULL);
      break;
    case 17LL:
      r = a64_kern_run(A64_KOP_SPAWN, cmd[2], 0ULL, 0ULL, 0ULL, 0ULL, 0ULL, NULL);
      break;
    case 18LL:
#ifdef A64_HOST_TEST
      (void)a64_host_event(1U);
#endif
      break;
    case 24LL:
      r = aos_a64_s1_leaf3(s1->sig_buf, cmd[2], (uint8_t *)(uintptr_t)CAP_A64_AOST1_KEYS_SLICE,
                           96ULL, (uint8_t *)s1->sig_io, 4224ULL);
      break;
    case 19LL: {
      uint8_t *p0 = (cmd[2] == ~0ULL)   ? (uint8_t *)&g_kstate
                    : (cmd[2] == ~2ULL) ? (uint8_t *)g_snaps
                                        : (base + cmd[2]);
      uint8_t *p1 = (cmd[4] == ~0ULL)   ? (uint8_t *)&g_kstate
                    : (cmd[4] == ~1ULL) ? (uint8_t *)(uintptr_t)CAP_A64_AOST1_KEYS_SLICE
                                        : (base + cmd[4]);
      r = aos_a64_s1_leaf3(p0, cmd[3], p1, cmd[5], base + (uint32_t)cmd[23], cmd[23] >> 32);
      break;
    }
    }
    cmd[1] = (uint64_t)r;
  }
}

/* Dispatches validated sub-ops (0..14) to aos_a64_k_leaf3; rejects unknown sub-ops fail-closed. */
static int64_t a64_k_leaf3_exec(uint64_t sub, uint32_t sl, a64_kio_t *kio) {
  static uint8_t dummy[1] = {0U};
  uint8_t *p0 = (uint8_t *)g_doms, *p1 = dummy, *p2 = (uint8_t *)kio;
  uint64_t l0 = sizeof(g_doms), l1 = 0ULL, l2 = sizeof(*kio);
  if (sub == 0ULL || sub == 3ULL || sub == 7ULL) {
    if (sl >= ST_ND) {
      return -22LL;
    }
    p0 = (uint8_t *)&g_kstate;
    l0 = sizeof(g_kstate);
    p1 = (uint8_t *)&g_doms[sl];
    l1 = sizeof(g_doms[sl]);
  } else if (sub == 1ULL || sub == 2ULL) {
    if (sub == 1ULL && sl >= ST_ND) {
      return -22LL;
    }
    p0 = (sub == 1ULL) ? (uint8_t *)&g_doms[sl] : (uint8_t *)g_doms;
    l0 = (sub == 1ULL) ? sizeof(g_doms[sl]) : sizeof(g_doms);
    p1 = (uint8_t *)kio->scrub;
    l1 = sizeof(kio->scrub);
    l2 = 184ULL;
  } else if (sub == 4ULL || sub == 5ULL || sub == 6ULL) {
    p1 = (uint8_t *)g_percpu;
    l1 = sizeof(g_percpu);
  } else if (sub == 8ULL) {
    p1 = (uint8_t *)g_snaps;
    l1 = sizeof(g_snaps);
    l2 = 184ULL;
  } else if (sub == 9ULL || sub == 10ULL || sub == 11ULL) {
    uint64_t *l3p = (sl < ST_ND) ? g_doms[sl].l3_pt : NULL;
    p1 = (l3p != NULL) ? (uint8_t *)l3p : dummy;
    l1 = (l3p != NULL) ? A64_PG_SZ : 0ULL;
    if (sub == 9ULL) {
      p0 = (uint8_t *)kio->scrub;
      l0 = sizeof(kio->scrub);
      l2 = 184ULL;
    }
  } else if (sub == 12ULL) {
    if (sl >= A64_MAX_SNAPS) {
      return -22LL;
    }
    p0 = g_snaps[sl].elf;
    l0 = g_snaps[sl].len;
    p1 = g_dom_ram_pool[sl];
    l1 = sizeof(g_dom_ram_pool[sl]);
    p2 = (uint8_t *)kio->scrub;
    l2 = sizeof(kio->scrub);
  } else if (sub == 13ULL || sub == 14ULL) {
    if (sub == 14ULL && sl >= A64_MAX_SNAPS) {
      return -22LL;
    }
    p0 = (sub == 13ULL) ? (uint8_t *)(uintptr_t)A64_PA_TO_KVA(kio->hdr[2]) : g_dom_ram_pool[sl];
    l0 = (sub == 13ULL) ? A64_PG_SZ : sizeof(g_dom_ram_pool[sl]);
    p2 = dummy;
    l2 = 0ULL;
  } else {
    return -22LL;
  }
  return aos_a64_k_leaf3(p0, l0, p1, l1, p2, l2);
}

/* Executes EL1 domain spawn (1), H2 Cut-2 reap (2), scheduler dispatch (3), EL0 sync/SVC/fault (4),
 * and boot_or_halt (8) actions emitted by aos_a64_kern_step via authoritative ipc leaves. */
int64_t a64_kern_run(uint64_t op, uint64_t a0, uint64_t a1, uint64_t a2, uint64_t a3, uint64_t a4,
                     uint64_t esr, uint64_t *out3) {
  uint32_t cpu = a64_cpu_id();
  a64_kio_t kio = {
      .hdr = {op},
      .ctl = {cpu, 0ULL, 0ULL, g_percpu[cpu].loaded_slot, g_percpu[cpu].loaded_gen},
      .sv = {a0, a1, a2, a3, a4, [15] = esr},
  };
#ifdef A64_HOST_TEST
  kio.ctl[1] = 1ULL;
#endif
  for (;;) {
    int64_t act = aos_a64_kern_step((uint8_t *)&kio, sizeof(kio), (uint8_t *)&g_kstate,
                                    sizeof(g_kstate), (uint8_t *)g_doms, sizeof(g_doms));
    if (act == 0LL) {
      if (out3 != NULL) {
        out3[0] = kio.hdr[2];
        out3[1] = kio.hdr[3];
        out3[2] = kio.sv[15];
      }
      return (int64_t)kio.hdr[1];
    }
    uint64_t sub = kio.hdr[7];
    uint32_t sl = (uint32_t)kio.hdr[2];
    int64_t r = 0LL;
    switch (act) {
    case 1LL:
      r = a64_k_leaf3_exec(sub, sl, &kio);
      break;
    case 2LL:
      if (sub == 0ULL) {
        if (sl >= A64_MAX_SNAPS) {
          return -22LL;
        }
        r = elf_hdr_check_a64(g_snaps[sl].elf, g_snaps[sl].len);
      } else if (sub == 8ULL) {
        r = a64_k_leaf3_exec(sub, sl, &kio);
      } else {
        return -22LL;
      }
      break;
    case 3LL:
      if (sub == 0ULL) {
        uint64_t *l3p = NULL;
        r = (int64_t)a64_mmu_init_dom_tables(sl, &kio.hdr[2], &l3p);
        kio.hdr[3] = (uint64_t)(uintptr_t)l3p;
      } else if (sub == 1ULL) {
        a64_mmu_clear_dom_tables(sl, kio.hdr[3] != 0);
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
        r = a64_mmu_pte_op(g_doms[sl].l3_pt, (sub == 3ULL) ? A64_MMU_OP_TOMB : A64_MMU_OP_MAP,
                           kio.hdr[3], (uint16_t)kio.hdr[4], kio.hdr[5], (int64_t)kio.hdr[6]);
      } else if (sub == 4ULL) {
        a64_mmu_switch_ttbr0_idle();
      } else if (sub == 5ULL) {
        a64_ttbr0_activate(kio.hdr[2], (uint16_t)kio.hdr[3]);
        a64_enter_el0(kio.hdr[4], kio.hdr[5]);
      } else if (sub == 6ULL) {
        a64_tlbi_asid(sl);
      } else if (sub == 9ULL) {
        a64_el1_yield();
      } else if (sub == 10ULL) {
        a64_el1_sev();
      } else {
        return -22LL;
      }
      break;
    case 4LL:
      r = a64_vio_run(sub, kio.sub_io[0], kio.sub_io[1], kio.sub_io[2], kio.sub_io[3],
                      kio.sub_io[4], kio.sub_io[5], NULL);
      break;
    case 5LL:
      if (sub == 0ULL) {
        if (sl >= A64_MAX_SNAPS) {
          return -22LL;
        }
        r = (int64_t)a64_kva_to_pa(&g_dom_ram_pool[sl][0]);
      } else if (sub == 13ULL || sub == 14ULL) {
        r = a64_k_leaf3_exec(sub, sl, &kio);
      } else {
        return -22LL;
      }
      break;
    case 6LL:
      if (sub == 0ULL) {
        r = (int64_t)a64_gicv3_init();
      } else if (sub == 2ULL) {
        a64_gicv3_send_sgi0(kio.hdr[2]);
      } else if (sub == 9ULL) {
        r = a64_k_leaf3_exec(sub, sl, &kio);
      } else {
        return -22LL;
      }
      break;
    case 8LL:
      r = a64_s1_run(sub, 0ULL, (sub == A64_S1_OP_FLOOR_ADV) ? &kio.hdr[2] : NULL);
      break;
    case 9LL:
      r = a64_kern_run(A64_KOP_REAP, sl, 0ULL, 0ULL, 0ULL, 0ULL, 0ULL, NULL);
      break;
    default:
      return -22LL;
    }
    kio.hdr[1] = (uint64_t)r;
  }
}

void a64_idle_el1(void) {
#ifdef A64_HOST_TEST
  (void)a64_kern_run(A64_KOP_DISPATCH, 0ULL, 0ULL, 0ULL, 0ULL, 0ULL, 0ULL, NULL);
#else
  a64_el1_enable_irq_pan();
  for (;;) {
    if (a64_kern_run(A64_KOP_DISPATCH, 0ULL, 0ULL, 0ULL, 0ULL, 0ULL, 0ULL, NULL) == 0LL) {
      a64_el1_wfi();
    }
  }
#endif
}

/* EL0 synchronous exception handler: routes SVC #0 inside aos_a64_kern_step; on any other EL0
 * fault, runs Cut-1 close under SchedLock, detaches CPU, switches TTBR0 to idle, reaps Cut-2, and
 * redirects ERET to a64_idle_el1_trampoline with PAN=1. */
void a64_handle_el0_sync(a64_trap_frame_t *tf, uint64_t esr) {
  uint64_t out3[3] = {0ULL, 0ULL, 0ULL};
  uint64_t ret = (uint64_t)a64_kern_run(A64_KOP_EL0_SYNC, tf->x[0], tf->x[1], tf->x[2], tf->x[3],
                                        tf->x[8], esr, out3);
  if (out3[2] != 0ULL) {
    tf->x[0] = ret;
    tf->x[1] = out3[0];
    tf->x[2] = out3[1];
    tf->x[3] = 0ULL;
    tf->x[4] = 0ULL;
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
  if (aos_a64_k_leaf3((uint8_t *)&g_kstate, sizeof(g_kstate), (uint8_t *)&g_el1_fatal_fault,
                      sizeof(g_el1_fatal_fault), (uint8_t *)args, sizeof(args)) != 0LL) {
    a64_el1_wfe_halt();
    return;
  }
  a64_mmu_switch_ttbr0_idle();
  a64_el1_psci_system_off();
}

void a64_handle_irq(a64_trap_frame_t *tf) {
  (void)tf;
  uint32_t intid = a64_gicv3_ack();
  if (intid < 1020U || intid > 1023U) {
    a64_gicv3_eoi(intid);
  }
}

void a64_kernel_main(uint64_t dtb_pa) {
  (void)dtb_pa;
  a64_el1_init_cpu_id();
  a64_mmu_init_el1();
  (void)a64_kern_run(A64_KOP_BOOT, 0ULL, 0ULL, 0ULL, 0ULL, 0ULL, 0ULL, NULL);
  a64_idle_el1();
}
