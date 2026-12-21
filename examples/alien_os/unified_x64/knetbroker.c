/* AlienOS Capstone Wave-3 Event-Driven Ring-0 NetBroker & G_DMA_NET_POOL Per-Slot State Machine.
 * Lock hierarchy (strict outer-to-inner):
 *   net_slot_lock (rank 2) -> prov_lock (rank 3) -> frame_lock (rank 5, IRQ-save) ->
 *   permit_lock / sched_lock (rank 6, leaf IRQ-save).
 * Hard-IRQ handlers (netbroker_on_irq, netbroker_timer_tick) acquire ONLY frame_lock (IRQ-save)
 * and wake the deferred event loop (netbroker_step) via g_nb_ctl + kick_cpu(0). */
#include "capstone_policy_tables.h"
#include "kcapstone.h"

#define RXQ ((u8 *)(uintptr_t)G_DMA_NETRX)
#define TXQ ((u8 *)(uintptr_t)G_DMA_NETTX)

_Static_assert(
    sizeof(struct dom) == 1256 && offsetof(struct dom, pages) == 152 &&
        offsetof(struct dom, dom_id) == 368 && offsetof(struct dom, untrusted) == 376 &&
        offsetof(struct dom, ipc_closed) == 380 && offsetof(struct dom, ring_reserved) == 388 &&
        offsetof(struct dom, dom_gen) == 400 && offsetof(struct dom, dom_hwm) == 424 &&
        offsetof(struct dom, dom_fhwm) == 428 && offsetof(struct dom, dom_sinks_ceil) == 432 &&
        offsetof(struct dom, ring32) == 456 && offsetof(struct dom, move_pa) == 984 &&
        offsetof(struct dom, move_slot_state) == 1112 &&
        offsetof(struct dom, move_slot_owner_gen) == 1128 &&
        sizeof(struct cap_net_grant_row) == 52 && CAP_NET_GRANTS_LEN == 1u &&
        offsetof(struct cap_net_grant_row, max_conns) == 14 &&
        offsetof(struct cap_net_grant_row, cap_zones) == 16 && sizeof(struct reply_ticket) == 208 &&
        G_POOL == 16777216ull && G_POOL_FRAMES == 4096u && G_DMA_NET_POOL == 36982784ull &&
        G_DMA_NET_POOL_FRAMES == 64 && G_VDEV_MMIO_SIZE == 512u && VQ_N == 8 && VQ_USED == 256 &&
        VIRTIO_NET_HDR_SIZE == 12 && CAP_ERR_OK == 0u && CAP_ERR_ARG == 1u && CAP_ERR_STALE == 5u &&
        CAP_ERR_PERM == 9u && CAP_ERR_SIZE == 17u && CAP_ERR_NET_RESET == 26u &&
        OUTCOME_CLEAN_NONE == 0u && OUTCOME_COMMITTED == 1u && OUTCOME_SPENT_INDETERMINATE == 2u,
    "NetBroker struct/constant ABI mismatch with capstone_nb{,2,3,4,5,_test}_leaves.aln");

static volatile u32 net_slot_lock;
/* Contiguous leaf-owned NetBroker state: nb_state[17752]@0, ab[2432]@17752, bsp[2048]@20184,
 * ctl[16]@22232, test_xdom@22248, test_max_conns@22252, net_idx_calls@22256. */
static u8 g_nb[22264] __attribute__((aligned(8)));
static u8 g_nb_sha_scratch[512];

/* ---- Freestanding Typed Alien-S NetBroker Leaf Prototypes (capstone_nb{,2,3,4,5}_leaves.aln) ----
 */
extern i64 knb5_op(u8 *a, i64 alen, u8 *b, i64 blen, u8 *c, i64 clen);
extern i64 knb5_fsm_step(u8 *st, i64 slen, u8 *kcs_p, i64 klen, u8 *vm, i64 vmlen);
#ifdef CAPSTONE_W1_TESTS
extern i64 knb_test_ctx_prep(u8 *tc, i64 tclen, const u8 *doms_p, i64 dlen, i64 s0_s1, i64 q_p);
extern i64 knb_test_leaf_ctrl(u8 *st, i64 slen, i64 op, i64 a0, i64 a1);
extern i64 knb_test_leaf_run_step(u8 *tc, i64 tclen, u8 *st, i64 slen, u8 *tickets, i64 tklen);
extern i64 knb_test_aux_op(u8 *tc, i64 tclen, u8 *a, i64 alen, u8 *b, i64 blen);
#endif

static inline u8 *nb_pa_ptr(u64 pa) { return (u8 *)(uintptr_t)pa; }
static i64 nb_op(i64 op, i64 a0, i64 a1, i64 a2) {
  u64 c[5] = {(u64)op, (u64)a0, (u64)a1, (u64)a2, 0};
  return knb5_op(g_nb, 17752, 0, 0, (u8 *)c, sizeof c);
}
static i64 nb_gate(i64 op) {
  u64 c[2] = {(u64)op, 1};
  return knb5_op(g_nb + 22232, 16, 0, 0, (u8 *)c, sizeof c);
}
static void nb_wake(void) {
  (void)nb_gate(2);
  kick_cpu(0);
}
static void nb_scrub_slot_mask(u64 mask) {
  for (; mask; mask &= mask - 1ull)
    memset(nb_pa_ptr(G_DMA_NET_POOL + (u64)__builtin_ctzll(mask) * PG), 0, PG);
}
static inline u8 *nb_bp(u64 *vm, u64 b, u64 off) {
  static u8 *const base[12] = {g_nb,
                               (u8 *)doms,
                               (u8 *)g_tickets,
                               (u8 *)g_ticket_slot_ep,
                               frame_owner,
                               (u8 *)g_consent_bind,
                               g_cap32_tbl,
                               caps_all,
                               objs,
                               0,
                               0,
                               (u8 *)CAP_NET_GRANTS};
  return b == 10 ? nb_pa_ptr(off) : b == 9 ? ((u8 *)vm + off) : (base[b] + off);
}

/* ---- Unified Ring-0 NetBroker FSM Trampoline (driven by knb5_fsm_step) ---- */
static i64 nb_run_fsm(u64 fid, const u64 args[7], const u8 *ext_buf, u64 *out23) {
  static volatile u32 *const locks[5] = {&frame_lock, &permit_lock, &sched_lock, &prov_lock,
                                         &net_slot_lock};
  static u64 g_nb_vm[MAX_CPUS][4][280];
  static volatile u32 g_nb_sp[MAX_CPUS];
  unsigned me = cpu_id();
  u32 sp = __atomic_fetch_add(&g_nb_sp[me], 1, __ATOMIC_ACQ_REL);
  u64 *vm = g_nb_vm[me][sp & 3u];
  memset(vm, 0, 280 * 8);
  vm[0] = fid;
  if (args)
    memcpy(vm + 10, args, 7 * 8);
  u64 lrf[9] = {0};
  for (i64 act;
       (act = knb5_fsm_step(g_nb, sizeof g_nb, (u8 *)&kcs, sizeof kcs, (u8 *)vm, 280 * 8)) != 0;) {
    if (act == 99)
      continue;
    u64 a0 = vm[4], a1 = vm[5], a2 = vm[6], a3 = vm[7], a4 = vm[8];
    const u8 *eb = vm[211] ? nb_pa_ptr(vm[211]) : ext_buf;
    if (act == 1 || act == 2) {
      if (a0 >= 3)
        act == 1 ? spin_lock(locks[a0]) : spin_unlock(locks[a0]);
      else if (act == 1)
        lrf[a1 * 3 + a0] = spin_lock_irqsave(locks[a0]);
      else
        spin_unlock_irqrestore(locks[a0], lrf[a1 * 3 + a0]);
    } else if (act == 3)
      vm[2] = (u64)knb5_op(nb_bp(vm, vm[264], vm[265]), (i64)vm[266], nb_bp(vm, vm[267], vm[268]),
                           (i64)vm[269], nb_bp(vm, vm[270], vm[271]), (i64)vm[272]);
    else if (act == 8)
      vm[2] = (u64)kdev_dir(a0, a1, a2, a3, 0, 0, 0);
    else if (act == 4) {
      vm[2] = clock_ns();
      vm[6] = capstone_dma_quarantined() ? 1ull : 0ull;
    } else if (act == 5) {
      if (a0 == 0) {
        int ds = cap_find_live_slot_by_dom_id((u32)a1);
        vm[2] = (u64)(i64)ds;
        vm[6] = ds >= 0 ? 1ull : 0ull;
        vm[7] = capstone_afs_store_open() ? 1ull : 0ull;
        vm[8] = ds >= 0 ? doms[ds].dom_gen : 0ull;
      } else if (a0 == 1)
        cap_wake_slot_under_framelock((unsigned)a1);
      else if (a0 == 2)
        vm[2] = (u64)(a2 < CAP_SLOTS && cap_check(caps_all + a1 * CAPS_DOM, CAPS_DOM, objs,
                                                  OBJS_LEN, (i64)a2, AOS_R_SEND) == 1);
      else if (a0 == 3) {
        i64 pa = upt_lookup(dom_pt((unsigned)a1), PG, (i64)a2, 1);
        if (pa < 0 || pa < (i64)G_POOL || pa >= (i64)(G_POOL + G_POOL_FRAMES * PG) ||
            frame_owner[((u64)pa - G_POOL) / PG] != a1 + 1)
          vm[2] = (u64)(pa == -2 ? AOS_ERR_MOVED : AOS_EFAULT);
        else if (upt_tomb(dom_pt((unsigned)a1), PG, (i64)a2) != pa)
          vm[2] = (u64)AOS_ERR_MOVED;
        else {
          invlpg(a2);
          vm[2] = (u64)pa;
          vm[6] = (u64)cap_tlb_shoot_dom((unsigned)a1, a2);
        }
      } else if (a0 == 4)
        nb_scrub_slot_mask(a1);
      else if (a0 == 5 || a0 == 6)
        vm[2] =
            kpool_op(0, a0 == 5, a0 == 6 ? KERNEL_TRANSIT : 0, a0 == 5 ? a1 : 0, a0 == 5 ? 1 : 2);
      else if (a0 == 7) {
        if (a2 & PROV_PEND_OBJ)
          cap_merge_prov_locked((unsigned)a1, (u32)a3, (u32)(a3 >> 32) ? (u32)a3 : 0u, (u32)a4);
        if (a2 & PROV_PEND_PEER)
          cap_merge_prov_locked((unsigned)a1, 1u, 1u, 23u);
      } else if (a0 == 8)
        kick_cpu(0);
      else if (a0 == 9) {
        u64 oid = a2 < 32 ? g64(g_cap32_tbl, a2 * 32ull) : 64ull;
        vm[2] = a1 == 0   ? (u64)capstone_afs_writer_reserved_locked((unsigned)a2)
                : a1 == 1 ? (u64)capstone_afs_halted_schedlocked()
                          : (((u64)(oid < 64 ? obj_get_epoch(objs, OBJS_LEN, (i64)oid) : -1) << 1) |
                             (capstone_afs_halt_serialized() ? 1ull : 0ull));
      } else if (a0 == 10)
        vm[2] = (u64)capstone_net_reset_sync(500);
      else if (a0 == 11) {
#ifdef CAPSTONE_W1_TESTS
        afs_test_cut1_pause_wait();
#endif
      } else if (a0 == 16)
        memcpy(g_nb + 18736, eb, a1);
    } else if (act == 6) {
      u8 *ab = g_nb + 17752;
      if (a0 == 0)
        vm[2] = (u64)cap_egress_allowed((u8 *)vm + a1, 152);
      else if (a0 == 1) {
        u8 *tx = g_nb + 2560 + (a1 & 7u) * 1880u, cid[32];
        vm[2] = cap_sha256(eb, (i64)a3, tx + 248, 32, g_nb_sha_scratch, 512) != 0 ? (u64)(i64)-1
                : (a2 && (cap_aosb1_leaf(eb, (i64)a3, cid, 32, g_nb_sha_scratch, 512) != 0 ||
                          !cap_mem_eq(cid, tx + 216, 32)))
                    ? (u64)(i64)-2
                    : 0ull;
      } else if (a0 == 2) {
        i64 i = (i64)a2, z = os_net_zone_v4((u8)(a1 >> 24), (u8)(a1 >> 16), (u8)(a1 >> 8), (u8)a1);
        vm[2] = (u64)z;
        vm[6] = (u64)(os_net_zone_ok(z, i >= 0 ? CAP_NET_GRANTS[i].cap_zones : 2,
                                     doms[a3].untrusted, 0) == 1);
      } else if (a0 == 3)
        vm[2] =
            (u64)(os_net_prov_ok(doms[a1].dom_hwm, doms[a1].dom_fhwm, doms[a1].dom_sinks_ceil,
                                 (i64)a2) == 1 &&
                  os_net_dial_allowed_core(ab, 288) == 1 && os_net_tx_chunk_ok(ab + 288, 216) == 1);
      else if (a0 == 4)
        vm[2] = capstone_afs_halted_schedlocked() ? 1ull
                : capstone_export_admit(g_cap32_tbl, CAP32_LEN, objs, OBJS_LEN, ab, 688) != 1
                    ? 2ull
                    : 0ull;
      else if (a0 == 5)
        vm[2] = (u64)os_net_rx_chunk_ok(g_nb + 20184, 200);
    }
  }
  i64 res = (i64)vm[3];
  if (out23)
    *out23 = vm[23];
  __atomic_fetch_sub(&g_nb_sp[me], 1, __ATOMIC_ACQ_REL);
  return res;
}

/* ---- Public Ring-0 NetBroker Entrypoints ---- */
void netbroker_ipc_in(int isf, unsigned d, u64 *f, u64 cap, u64 msg, u64 va, u64 rtok, int ti) {
  u64 args[7] = {(u64)isf, d, cap, msg, va, rtok, (u64)(i64)ti}, v23 = 0;
  i64 err = nb_run_fsm(0, args, 0, &v23);
  f[F_RAX] = (u64)err;
  if (err == 0)
    f[F_RDX] = v23;
}
i64 netbroker_ctl(int op, u64 a0, u64 a1, u64 a2) {
  if (op == 0) {
    u64 k = 32;
    (void)knb5_op(g_nb, sizeof g_nb, (u8 *)CAP_PEER_MAC, 6, (u8 *)&k, 8);
    nb_scrub_slot_mask(~0ull);
    return kdev_dir(8, 0, 0, 0, 0, 0, 0);
  }
  if (op == 1 || op == 2 || op == 3 || op == 5) {
    i64 r = nb_op(op == 5 ? 6 : op, (i64)a0,
                  op == 2 ? (capstone_dma_quarantined() ? 1 : 0) : (i64)a1, 0);
    if (op == 3) {
      (void)kdev_dir(9, 1u << 8, 1, 0, 0, 0, 0);
      nb_wake();
    }
    return r;
  }
  if (op == 4 || op == 9) {
#ifdef CAPSTONE_W1_TESTS
    if (op == 9)
      __atomic_add_fetch((volatile u64 *)(g_nb + 22256), 1, __ATOMIC_RELAXED);
#endif
    u64 args[7] = {op == 4 ? 1ull : a0, op == 4 ? a0 : (a1 == NET_OP_TX_IDX ? 1ull : 0ull), a2};
    return nb_run_fsm(op == 4 ? 3 : 4, args, 0, 0);
  }
  if (op == 7 || op == 8) {
    u64 rf = spin_lock_irqsave(&frame_lock), tc[3] = {a0, (u64)(i64)-1, 2};
    i64 rc = op == 7 ? knb5_op(g_nb, 17752, RXQ, VQ_LEN, TXQ, VQ_LEN)
                     : knb5_op(g_nb, 17752, (u8 *)g_tickets, sizeof g_tickets, (u8 *)tc, sizeof tc);
    if (op == 7 && rc < 0)
      (void)kdev_dir(9, 10u, 0, 0, 0, 0, 0);
    spin_unlock_irqrestore(&frame_lock, rf);
    if (op == 7 ? rc != 0 : rc == 1)
      nb_wake();
    return 0;
  }
  i64 g = nb_gate(0);
  if (g != 1) {
    if (g == 2)
      kick_cpu(0);
    return 0;
  }
  i64 w = nb_run_fsm(6, 0, 0, 0);
  if (nb_gate(1))
    kick_cpu(0);
  return w;
}

#ifdef CAPSTONE_W1_TESTS
/* ---- Wave-3 NetBroker Test-Only Hooks (capstone_nb_test_leaves.aln; ZERO symbols in unified.elf)
 * ---- */
static inline u64 nb_lock_sf(void) {
  spin_lock(&net_slot_lock);
  return spin_lock_irqsave(&frame_lock);
}
static inline void nb_unlock_sf(u64 rf) {
  spin_unlock_irqrestore(&frame_lock, rf);
  spin_unlock(&net_slot_lock);
}
i64 nb_test_ctrl(i64 op, i64 a0, i64 a1) {
  if (op == 100)
    return (a0 & 255) < 8 ? knb_test_leaf_ctrl(g_nb, sizeof g_nb, 7, a0, a1) : 0;
  if (op == 101) {
    if (capstone_net_reset_sync(500) != 0)
      return -1;
    u64 rf = nb_lock_sf();
    nb_scrub_slot_mask((u64)nb_op(4, 0, 0, 0));
    nb_unlock_sf(rf);
    (void)kdev_dir(8, 0, 0, 0, 0, 0, 0);
    return 0;
  }
  u64 rf = nb_lock_sf();
  i64 v = knb_test_leaf_ctrl(g_nb, sizeof g_nb, op, a0, a1);
  nb_unlock_sf(rf);
  return v;
}
void nb_test_nic_state(int *live, int *term, u64 *closed_gen) {
  u64 lt = (u64)nb_test_ctrl(19, 0, 0), cg = (u64)nb_test_ctrl(20, 0, 0);
  if (live)
    *live = (int)(u32)lt;
  if (term)
    *term = (int)(u32)(lt >> 32);
  if (closed_gen)
    *closed_gen = cg;
}
void nb_test_tx_hold_state(u32 *draining_cnt, u32 *inflight_refs, u32 *grant_conns) {
  u64 st = (u64)nb_test_ctrl(11, 0, 0), gc = (u64)nb_test_ctrl(21, 0, 0);
  if (draining_cnt)
    *draining_cnt = (u32)(st >> 32);
  if (inflight_refs)
    *inflight_refs = (u32)st;
  if (grant_conns)
    *grant_conns = (u32)gc;
}
int nb_test_script(u64 mode, unsigned s0, unsigned s1, u64 p0, u64 p1, u64 p2, const u8 *pl,
                   const u8 *cid, u64 *out_tok) {
  static u8 tc[8192] __attribute__((aligned(8)));
  memset(tc, 0, sizeof tc);
  u64 init[10] = {mode, 0, 0, 0, p0, p1, p2, 0, 0, g_boot_id};
  memcpy(tc, init, sizeof init);
  if (cid)
    memcpy(tc + 560, cid, 32);
  memcpy(tc + 598, CAP_PEER_MAC, 6);
  for (;;) {
    p64(tc, 56, clock_ns());
    p64(tc, 64, g_next_reply_tok);
    (void)knb_test_ctx_prep(tc, sizeof tc, (const u8 *)doms, sizeof doms, (i64)((s1 << 8) | s0),
                            (capstone_dma_quarantined() ? 1 : 0) | (nb_gate(4) ? 2 : 0));
    i64 act = knb_test_leaf_run_step(tc, sizeof tc, g_nb, 17752, (u8 *)g_tickets, sizeof g_tickets);
    if (act == 11) {
      u64 rf = nb_lock_sf();
      p64(tc, 56, clock_ns());
      p64(tc, 64, g_next_reply_tok);
      act = knb_test_leaf_run_step(tc, sizeof tc, g_nb, 17752, (u8 *)g_tickets, sizeof g_tickets);
      g_next_reply_tok = g64(tc, 64);
      nb_unlock_sf(rf);
    }
    if (act == 0) {
      if (out_tok)
        *out_tok = g64(tc, 152);
      return (int)g64(tc, 24);
    }
    u64 a0 = g64(tc, 88), a1 = g64(tc, 96), a2 = g64(tc, 104);
    if (act == 101) {
      u64 args[7] = {g64(tc, 6808), g64(tc, 6816), g64(tc, 6824), g64(tc, 6832)};
      (void)nb_run_fsm(g64(tc, 6800), args, pl, 0);
    } else if (act == 102) {
      u64 lk = g64(tc, 6848);
      u64 rf = lk == 2 ? nb_lock_sf() : spin_lock_irqsave(lk == 1 ? &permit_lock : &frame_lock);
      i64 r =
          knb_test_aux_op(tc, sizeof tc, nb_bp(0, g64(tc, 6800), g64(tc, 6808)), (i64)g64(tc, 6816),
                          nb_bp(0, g64(tc, 6824), g64(tc, 6832)), (i64)g64(tc, 6840));
      if (g64(tc, 8184) == 10)
        g_next_reply_tok = g64(tc, 64);
      if (g64(tc, 8184) == 12)
        p64(tc, 352, (r >= 0 && r < 4) ? g_space_epoch[r] : 0ull);
      lk == 2 ? nb_unlock_sf(rf) : spin_unlock_irqrestore(lk == 1 ? &permit_lock : &frame_lock, rf);
    } else if (act == 2)
      p64(tc, 16, (u64)netbroker_sys_net_idx(0, a0, a1, a2));
    else if (act == 3) {
      nb_wake();
      (void)netbroker_step();
    } else if (act == 6)
      (void)netbroker_ctl(7, 0, 0, 0);
    else if (act == 7) {
      if (a1)
        (void)nb_gate(3);
      (void)netbroker_ctl(8, a0, 0, 0);
    } else if (act == 13) {
      u64 fake_f[20] = {0};
      i64 r = -5;
      if (dom_copy_to_user(s1, p1, tc + 2560, 4096)) {
        netbroker_ipc_in(1, s1, fake_f, 0,
                         cap_msg_rep_env(OP_FS_BROKER_FETCH, CAP_ERR_OK, (u16)g64(tc, 416), 0u), p1,
                         g64(tc, 424), REPLY_TICKET_SHARED);
        r = (fake_f[F_RAX] == 0) ? 1 : -6;
      }
      p64(tc, 16, (u64)r);
    }
  }
}
#endif
