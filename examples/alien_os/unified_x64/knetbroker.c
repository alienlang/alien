/* AlienOS Capstone Wave-3 Event-Driven Ring-0 NetBroker & G_DMA_NET_POOL Per-Slot State Machine.
 * Thin Ring-0 lock/hardware shell around MIR-verified Typed Alien-S leaves
 * (capstone_nb{,2,3,4,5,_test}_leaves.aln). */
#include "capstone_policy_tables.h"
#include "kcapstone.h"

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
        VIRTIO_NET_HDR_SIZE == 12 && NET_OP_TX_IDX == 7 && CAP_ERR_OK == 0u && CAP_ERR_ARG == 1u &&
        CAP_ERR_STALE == 5u && CAP_ERR_PERM == 9u && CAP_ERR_SIZE == 17u &&
        CAP_ERR_NET_RESET == 26u && OUTCOME_CLEAN_NONE == 0u && OUTCOME_COMMITTED == 1u &&
        OUTCOME_SPENT_INDETERMINATE == 2u,
    "NetBroker struct/constant ABI mismatch with capstone_nb{,2,3,4,5,_test}_leaves.aln");

volatile u32 net_slot_lock;
u8 g_nb[22264] __attribute__((aligned(8)));
static u8 g_nb_sha_scratch[512];

extern i64 knb5_op(u8 *, i64, u8 *, i64, u8 *, i64), knb5_fsm_step(u8 *, i64, u8 *, i64, u8 *, i64);
extern void nb_scrub_slot_mask(u64 mask);
#ifdef CAPSTONE_W1_TESTS
extern i64 knb_test_ctx_prep(u8 *, i64, const u8 *, i64, i64, i64),
    knb_test_leaf_run_step(u8 *, i64, u8 *, i64, u8 *, i64),
    knb_test_aux_op(u8 *, i64, u8 *, i64, u8 *, i64);
#endif

static inline u8 *nb_pa_ptr(u64 pa) { return (u8 *)(uintptr_t)pa; }
static inline u8 *nb_bp(u64 *vm, u64 b, u64 off) {
  static u8 *const base[13] = {g_nb,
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
                               (u8 *)CAP_NET_GRANTS,
                               (u8 *)CAP_PEER_MAC};
  return b == 10 ? nb_pa_ptr(off) : b == 9 ? ((u8 *)vm + off) : (base[b] + off);
}

/* ---- Unified Ring-0 NetBroker FSM Trampoline (driven by knb5_fsm_step) ---- */
i64 nb_run_fsm(u64 fid, const u64 args[7], const u8 *ext_buf, u64 *out23) {
  static volatile u32 *const locks[5] = {&frame_lock, &permit_lock, &sched_lock, &prov_lock,
                                         &net_slot_lock};
  static u64 g_nb_vm[MAX_CPUS][4][280];
  static volatile u32 g_nb_sp[MAX_CPUS];
  unsigned me = cpu_id();
  u32 sp = __atomic_fetch_add(&g_nb_sp[me], 1, __ATOMIC_ACQ_REL);
  if (sp >= 4u)
    panic("netbroker fsm ring overflow");
  u64 *vm = g_nb_vm[me][sp];
  u64 lrf[9] = {0};
  memset(vm, 0, 280 * 8);
  vm[0] = fid;
  if (args)
    memcpy(vm + 10, args, 7 * 8);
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
        vm[6] = ds >= 0;
        vm[7] = capstone_afs_store_open() != 0;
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

#ifdef CAPSTONE_W1_TESTS
static inline u64 nb_lock_sf(void) {
  spin_lock(&net_slot_lock);
  return spin_lock_irqsave(&frame_lock);
}
static inline void nb_unlock_sf(u64 rf) {
  spin_unlock_irqrestore(&frame_lock, rf);
  spin_unlock(&net_slot_lock);
}
int nb_test_script(u64 mode, unsigned s0, unsigned s1, u64 p0, u64 p1, u64 p2, const u8 *pl,
                   const u8 *cid, u64 *out_tok) {
  static u8 tc[8192] __attribute__((aligned(8)));
  memset(tc, 0, sizeof tc);
  p64(tc, 0, mode);
  p64(tc, 32, p0);
  p64(tc, 40, p1);
  p64(tc, 48, p2);
  p64(tc, 72, g_boot_id);
  if (cid)
    memcpy(tc + 560, cid, 32);
  memcpy(tc + 598, CAP_PEER_MAC, 6);
  for (;;) {
    p64(tc, 56, clock_ns());
    p64(tc, 64, g_next_reply_tok);
    (void)knb_test_ctx_prep(tc, sizeof tc, (const u8 *)doms, sizeof doms, (i64)((s1 << 8) | s0),
                            (capstone_dma_quarantined() ? 1 : 0) |
                                (nb_run_fsm(22, 0, 0, 0) ? 2 : 0));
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
    if (act == 101)
      (void)nb_run_fsm(g64(tc, 6800), (const u64 *)(tc + 6808), pl, 0);
    else if (act == 102) {
      u64 lk = g64(tc, 6848),
          rf = lk == 2 ? nb_lock_sf() : spin_lock_irqsave(lk == 1 ? &permit_lock : &frame_lock);
      i64 r =
          knb_test_aux_op(tc, sizeof tc, nb_bp(0, g64(tc, 6800), g64(tc, 6808)), (i64)g64(tc, 6816),
                          nb_bp(0, g64(tc, 6824), g64(tc, 6832)), (i64)g64(tc, 6840));
      if (g64(tc, 8184) == 10)
        g_next_reply_tok = g64(tc, 64);
      if (g64(tc, 8184) == 12)
        p64(tc, 352, (r >= 0 && r < 4) ? g_space_epoch[r] : 0ull);
      lk == 2 ? nb_unlock_sf(rf) : spin_unlock_irqrestore(lk == 1 ? &permit_lock : &frame_lock, rf);
    } else if (act == 2)
      p64(tc, 16, (u64)netbroker_ctl(9, a0, a1, a2));
    else if (act == 3)
      (void)nb_run_fsm(23, 0, 0, 0);
    else if (act == 6 || act == 7) {
      if (act == 7 && a1)
        (void)nb_run_fsm(21, 0, 0, 0);
      (void)netbroker_ctl((int)act + 1, act == 7 ? a0 : 0, 0, 0);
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
