/* AlienOS Capstone Wave-3 live 4-vCPU KVM adversarial test hooks (included by kcapstone.c
 * ONLY under #ifdef CAPSTONE_W1_TESTS so release unified.elf has ZERO test symbols).
 * Packet/ticket/banner builders, consent minting, polling/reap/B3/B4 loops, and FSM drivers for
 * Modes 154/161/162/177/178/179/184/191/192/2107 live in dual-arch MIR-verified Typed Alien-S
 * modules capstone_kt_w3_s.als and capstone_kt_w3b_s.als, and the pure decoding and result
 * packing this executor needs lives in kcapstone_w3fs_leaves.aln. What's left here is effects:
 * spawns, IPC, spinlocks, atomics and hardware. */
#define KT_SL(x) ((u8 *)&(x)), (i64)sizeof(x)

/* BEGIN w3fs layout lock: kabi stays self-consistent when a field moves, so KT_F
 * (offset + member size) binds every leaf field to it; KT_SZ locks plain buffers. */
#define KT_F(t, f, o, n) \
  _Static_assert(offsetof(struct t, f) == o && sizeof(((struct t *)0)->f) == n, "kt_w3fs drift")
#define KT_SZ(x, n) _Static_assert(sizeof(x) == n, "kt_w3fs drift")
KT_F(w3_ctx, r, 0, 256); KT_F(w3_ctx, a, 256, 64); KT_F(w3_ctx, res, 320, 48);
_Static_assert(sizeof(u64) == 8 && U_HEAP == 1074790400ull &&
                   sizeof(struct w3_ctx) == 1352 && sizeof st == 8192 && ST_LEN == 8192 &&
                   ST_DOM(1) == 256 && D_CTX + F_RDI * 8 == 152 && D_CTX + F_RIP * 8 == 216 &&
                   D_CTX + F_RSP * 8 == 240,
               "kt_w3fs drift");
/* END w3fs layout lock */

/* Ring-3 CAP-B4 SYSCALL stub (x64_entry_emit.aln, x64_r3_bench.o). */
extern const u8 r3_ks_bench_start[];
extern const u8 r3_ks_bench_end[];

/* o takes the reply page, error, outcome and stage; both callers want the page. */
static i64 w3_rpc_env(unsigned src_s, u64 ep_cap, u32 expect_src, u16 op, u64 cap32_h, const u8 *pl,
                      u16 plen, u64 op_id, u64 o[4], u64 timeout_ms) {
  u64 tok = 0, out[3], tx_va;
  KT_SZ(out, 24);
  tx_va = (u64)kt_w3fs_rpc_init(o, 32, KT_SL(out));
  (void)sys_mem_cap(src_s, SYS_MEM_UNMAP, tx_va, 1);
  if (sys_mem_cap(src_s, SYS_MEM_ALLOC_PAGES, tx_va, 1) != 1)
    return -1;
  static u8 pg[4096];
  i64 msg = kt_w3_pack_env(pg, sizeof pg, (const u8 *)doms, sizeof doms, (i64)src_s, (i64)op,
                           (i64)cap32_h, pl, pl ? (i64)plen : 0, (i64)plen, (i64)op_id);
  int ok = msg >= 0 && dom_copy_to_user(src_s, tx_va, pg, sizeof pg);
  i64 sr = ok ? w1_call_send(src_s, ep_cap, (u64)msg, tx_va, 0, &tok) : -2;
  (void)sys_mem_cap(src_s, SYS_MEM_UNMAP, tx_va, 1);
  if (sr != 0)
    return sr;
  u64 t0 = rdtsc(), lim = timeout_ms * tsc_khz;
  while (rdtsc() - t0 < lim) {
    while (capstone_reaper_step() || (g_wave3_mode && netbroker_step())) {
    }
    u64 rdx = 0, pva = 0, rtok = 0;
    i64 rep = w1_call_recv(src_s, &rdx, &pva, &rtok);
    if (rep == AOS_EAGAIN) {
      __asm__ volatile("sti; pause; cli" ::: "memory");
      continue;
    }
    if (rep < 0)
      return rep;
    u8 renv[72];
    int cok = pva && dom_copy_from_user(src_s, renv, pva, sizeof renv);
    if (kt_w3_rpc_reply((u8 *)out, sizeof out, renv, sizeof renv, rep, (i64)rdx, (i64)rtok,
                        (i64)tok, expect_src, pva ? 1 : 0, cok)) {
      kt_w3fs_rpc_reply_pack(o, 32, KT_SL(out), (i64)pva);
      return rep;
    }
    if (pva)
      (void)sys_mem_cap(src_s, SYS_MEM_UNMAP, pva, 1);
  }
  return AOS_EAGAIN;
}

static void w3_req(int ok, const char *tag) {
  if (!ok)
    test_fail(tag, -1);
}

/* b takes init, block, NIC, Files and display, with -1 for a service this mode lacks. */
static void w3_boot_core_svcs(i64 b[5]) {
  unsigned init_s = w1_spawn_parked(DOM_INIT, -1);
  w3_req(spawn_from_snapshot(DOM_BLK_DRV, (int)init_s) >= 0, "w3_blk_spawn");
  w3_req(!g_wave3_mode || spawn_from_snapshot(DOM_NIC_DRV, (int)init_s) >= 0, "w3_nic_spawn");
  test_start_smp_timer();
  int blk_s = test_wait_svc_ready(DOM_BLK_DRV, 3000), nic_s = -1;
  w3_req(blk_s >= 0, "w3_blk_rdy");
  if (g_wave3_mode)
    w3_req((nic_s = test_wait_svc_ready(DOM_NIC_DRV, 3000)) >= 0, "w3_nic_rdy");
  w3_req(spawn_from_snapshot(DOM_FILES, (int)init_s) >= 0, "w3_files_spawn");
  int files_s = test_wait_svc_ready(DOM_FILES, 3000);
  w3_req(files_s >= 0, "w3_files_rdy");
  unsigned disp_s = w1_spawn_parked(DOM_DISPLAY, (int)init_s);
  __atomic_store_n(&doms[disp_s].svc_ready, 1u, __ATOMIC_SEQ_CST);
  __atomic_store_n(&doms[disp_s].ready_ver, 1ull, __ATOMIC_SEQ_CST);
  kt_w3fs_boot_set(b, 40, init_s, blk_s, nic_s, files_s, disp_s);
}

/* Executes ACT_CAP_LOCK_OP (act == 8) primitive spinlock/syscall/hardware trap ops. */
static void w3_exec_cap_lock_op(struct w3_ctx *c) {
  u64 op = c->a[0];
  if (op == 0) {
    i64 z = os_net_zone_v4(10, 42, 0, 1);
    c->res[0] = z;
    c->res[1] = os_net_zone_ok(z, 2, 1, 0);
    c->res[2] = os_net_zone_ok(z, 2, 0, 0);
  } else if (op == 2) {
    u64 prf = spin_lock_irqsave(&permit_lock), s = c->a[1];
    u8 *cp = (s >= 2 && s <= 4) ? caps_of((unsigned)c->a[2]) : 0;
    if (s == 1)
      obj_revoke_all(objs, OBJS_LEN, (i64)c->a[2]);
    else if (s >= 2 && s <= 4)
      c->res[0] =
          (u64)(s == 2   ? cap_mint(cp, CAPS_DOM, objs, OBJS_LEN, (i64)c->a[3], (i64)c->a[4])
                : s == 3 ? cap_check(cp, CAPS_DOM, objs, OBJS_LEN, (i64)c->a[3], (i64)c->a[4])
                         : cap_grant(cp, CAPS_DOM, objs, OBJS_LEN, (i64)c->a[3], (i64)c->a[4]));
    else if (s == 7) {
      u8 *ci = caps_of((unsigned)c->r[2]);
      (void)cap_mint(ci, CAPS_DOM, objs, OBJS_LEN, (i64)(CAP_SPAWN | ((u64)OBJ_SPAWN << 32)),
                     AOS_R_USE);
      obj_revoke_all(objs, OBJS_LEN, OBJ_NETBROKER);
      c->res[0] = (u64)cap_check(ci, CAPS_DOM, objs, OBJS_LEN, CAP_SPAWN, AOS_R_USE);
      (void)cap_mint(caps_of((unsigned)c->r[7]), CAPS_DOM, objs, OBJS_LEN,
                     (i64)(CAP_EP_NETBROKER | ((u64)OBJ_NETBROKER << 32)), AOS_R_SEND);
    } else
      c->res[0] = (u64)kt_w3_permit_op((u8 *)c, sizeof *c, (u8 *)g_consent_tickets,
                                       sizeof g_consent_tickets, (u8 *)g_consent_bind,
                                       sizeof g_consent_bind, (const u8 *)doms, sizeof doms,
                                       (u8 *)&kcs, sizeof kcs, (i64)(clock_ns() / 1000000ull));
    spin_unlock_irqrestore(&permit_lock, prf);
  } else if (op == 6) {
    if (c->a[4] == 3)
      c->res[0] = (u64)capstone_reaper_step();
    else {
      u64 srf = spin_lock_irqsave(&sched_lock);
      if (c->a[5] == 1)
        for (int i = 1; i <= 3; ++i)
          cut1_end_locked((unsigned)c->a[i], i == 1 ? END_FAULT : END_KILLED, -1);
      else
        cut1_end_locked((unsigned)c->a[1], (int)c->a[2], (int)c->a[3]);
      spin_unlock_irqrestore(&sched_lock, srf);
    }
  } else if (op == 7) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    if (ipc_ring_push32(doms[c->a[1]].ring32, 528, c->buf, 32) == 0)
      cap_wake_slot_under_framelock((unsigned)c->a[1]);
    spin_unlock_irqrestore(&frame_lock, rf);
  } else if (op <= 12) {
    c->res[0] = op == 1   ? sys_cap32_op((unsigned)c->a[1], c->a[2], c->a[3], c->a[4])
                : op == 8 ? (spawn_from_snapshot((u32)c->a[1], (int)c->a[2]) < 0
                                 ? -99
                                 : test_wait_svc_ready((u32)c->a[1], 3000))
                : op == 9 ? sys_dma_cap((unsigned)c->a[1], CAP_DMA, U_DMA)
                : op == 10
                    ? (c->a[3] < 2 ? netbroker_sys_net_idx((unsigned)c->a[1], c->a[2],
                                                           c->a[3] ? NET_OP_RX_IDX : NET_OP_TX_IDX,
                                                           1ull << 8)
                                   : capstone_net_irq_gate((unsigned)c->a[1], c->a[2], 0))
                : op == 11 ? (i64)test_count_free_locked(0)
                           : dom_is_live_slot((unsigned)c->a[1]);
    if (op >= 11)
      c->res[1] = op == 11 ? (i64)test_count_free_locked(2) : dom_is_live_slot((unsigned)c->a[2]);
  } else if (op == 14) {
    if (c->a[1] == 0 || c->a[1] == 3) {
      unsigned slot = (unsigned)c->a[2];
      if (c->a[1] == 0) {
        __atomic_store_n(&g_b3_pf_start_ns, 0ull, __ATOMIC_RELEASE);
        __atomic_store_n(&g_b3_pf_watch_slot, (int)slot, __ATOMIC_RELEASE);
      }
      u64 srf = spin_lock_irqsave(&sched_lock);
      kt_w3fs_w3_trap_ctx(KT_SL(st), KT_SL(*c));
      __atomic_store_n((u32 *)(st + ST_DOM(slot) + D_STATE), DS_RUNNABLE, __ATOMIC_SEQ_CST);
      spin_unlock_irqrestore(&sched_lock, srf);
      for (unsigned k = 1; k < ncpu; ++k)
        kick_cpu(k);
      c->res[0] = rdtsc();
      c->res[1] = tsc_khz;
    } else if (c->a[1] == 1) {
      (void)capstone_reaper_step();
      c->res[0] = __atomic_load_n(&g_b3_pf_start_ns, __ATOMIC_ACQUIRE);
    } else if (c->a[1] == 4) {
      c->res[0] =
          __atomic_load_n((u32 *)(st + ST_DOM((unsigned)c->a[2]) + D_STATE), __ATOMIC_ACQUIRE);
    } else
      __atomic_store_n(&g_b3_pf_watch_slot, -1, __ATOMIC_RELEASE);
  } else if (op == 15) {
    if (c->a[1] == 0) {
      const struct boot_info_cap *bi = (const struct boot_info_cap *)(uintptr_t)G_BOOT_INFO;
      c->res[0] = (bi->flags & G_BOOT_INFO_FLAG_TPM) ? (test_start_smp_timer(), g_tpm_effective_svn)
                                                     : (u64)-1;
    } else if (c->a[1] == 1)
      c->res[0] = (u64)kkeystore_syscall(ST_ND, (u32)c->a[2], doms[c->a[3]].dom_gen, c->a[4],
                                         c->a[5], 0, 0, (u64)c->buf, c->a[6], &c->res[1]);
    else {
      __atomic_store_n(&doms[c->a[2]].svc_ready, 1u, __ATOMIC_SEQ_CST);
      __atomic_store_n(&doms[c->a[2]].ready_ver, 1ull, __ATOMIC_SEQ_CST);
    }
  }
}

/* Executes ACT_NB_TEST_OP (act == 9) NetBroker test-hook sub-ops. */
static void w3_exec_nb_test_op(struct w3_ctx *c) {
  u64 sub = c->a[0];
  if (sub == 0) {
    c->res[0] = nb_test_grant_live_conns((unsigned)c->a[1]);
    c->res[1] = nb_test_in_flight();
    c->res[2] = nb_test_free_pool_slots();
  } else if (sub == 6 || sub == 7) {
    c->res[0] =
        (u64)(sub == 6 ? nb_test_forged_files_inject((unsigned)c->a[1], (unsigned)c->a[2], c->a[3],
                                                     c->a[4], (int)c->a[5], &c->res[1])
                       : nb_test_rx_forged_dst_inject((unsigned)c->a[1], (int)c->a[2], &c->res[1]));
  } else if (sub == 8) {
    c->res[0] = (u64)nb_test_teardown_vs_idx_race(c->a[1]);
    c->res[1] = (u64)nb_test_late_rx_reuse_check();
    c->res[2] = (u64)nb_test_kernel_ticket_handoff_check();
    c->res[3] = (u64)nb_test_deferred_reply_expired_check((unsigned)c->a[2]);
    c->res[4] = (u64)nb_test_kernel_reserve_drain_check((unsigned)c->a[2]);
  } else if (sub == 11) {
    u32 d = 0, ir = 0, gc = 0;
    nb_test_tx_hold_state(&d, &ir, &gc);
    c->res[0] = d;
    c->res[1] = ir;
    c->res[2] = gc;
    c->res[3] = (u64)nb_test_draining_timer_wake_check();
  } else if (sub == 16) {
    int nl = 1, nt = 0;
    nb_test_nic_state(&nl, &nt, &c->res[2]);
    c->res[0] = (u64)nl;
    c->res[1] = (u64)nt;
    c->res[3] = (u64)nb_test_gated_reset_closed_nic_check();
    c->res[4] = (u64)nb_test_rx_used_len_overflow_check();
  } else if (sub == 1)
    nb_test_saturate_inflight((int)c->a[1]);
  else if (sub == 4)
    nb_test_saturate_pool((int)c->a[1]);
  else if (sub == 14)
    nb_test_set_grant_concurrency((u32)c->a[1], (u32)c->a[2]);
  else
    c->res[0] =
        (u64)(sub == 2    ? nb_test_stale_tx_release_check()
              : sub == 3  ? (i64)nb_test_set_grant_conns((unsigned)c->a[1], (unsigned)c->a[2])
              : sub == 5  ? (i64)nb_test_set_wire_op_id(c->a[1])
              : sub == 9  ? nb_test_r14_fetch_expire_check((unsigned)c->a[1])
              : sub == 10 ? nb_test_delayed_respawn_check(c->a[1], (unsigned)c->a[2])
              : sub == 12 ? nb_test_force_vnet_reset_drain()
              : sub == 13 ? (i64)nb_test_net_idx_calls()
                          : nb_test_slot_state_machine_check(c->a[1]));
}

/* Unified FSM runner for all 10 Wave-3 test & benchmark modes. */
_Noreturn void capstone_run_w3_test(u64 mode) {
  static struct w3_ctx c;
  static u8 pbuf[4096];
  int part_b = (int)kt_w3fs_w3_init(KT_SL(c), (i64)mode), mint = 0;
  for (;;) {
    i64 act =
        mint
            ? kt_w3_mint_step((u8 *)&c, sizeof c, (const u8 *)doms, sizeof doms, (const u8 *)&kcs,
                              sizeof kcs, pbuf, sizeof pbuf, 0)
            : (part_b ? kt_w3_step_b((u8 *)&c, sizeof c, (u8 *)doms, sizeof doms, g_cap32_tbl,
                                     sizeof g_cap32_tbl, (const u8 *)g_consent_bind,
                                     sizeof g_consent_bind, (const u8 *)g_tickets, sizeof g_tickets,
                                     (const u8 *)&kcs, sizeof kcs, pbuf, sizeof pbuf)
                      : kt_w3_step_a((u8 *)&c, sizeof c, (u8 *)doms, sizeof doms, g_cap32_tbl,
                                     sizeof g_cap32_tbl, (const u8 *)g_consent_bind,
                                     sizeof g_consent_bind, (const u8 *)kglob, sizeof kglob));
    if (act < 0) {
      mint = 0;
      continue;
    }
    if (act == 4) {
      mint = 1;
      act = kt_w3_mint_step((u8 *)&c, sizeof c, (const u8 *)doms, sizeof doms, (const u8 *)&kcs,
                            sizeof kcs, pbuf, sizeof pbuf, 1);
    }
    if (act <= 1) {
      if (act == 1)
        test_fail((const char *)c.tag, (i64)c.res[0]);
      test_stop_smp_timer();
      print((const char *)c.banner);
      poweroff(0);
    } else if (act == 2) {
      i64 b[5];
      KT_SZ(b, 40);
      w3_boot_core_svcs(b);
      kt_w3fs_w3_boot_pack(KT_SL(c), KT_SL(b));
    } else if (act == 3) {
      c.res[0] = w1_spawn_parked((u32)c.a[0], (int)c.a[1]);
    } else if (act == 5) {
      u64 o[4];
      KT_SZ(o, 32);
      u16 plen = (u16)kt_w3fs_w3_plen(KT_SL(c));
      i64 rep = w3_rpc_env((unsigned)c.a[0], c.a[1], (u32)c.a[2], (u16)c.a[3], c.a[4],
                           plen ? c.buf : 0, plen, c.a[6], o, c.a[7]);
      kt_w3fs_w3_rpc_pack(KT_SL(c), KT_SL(o), rep);
    } else if (act == 6) {
      u8 *p = c.a[6] == 4096 ? pbuf : ((u8 *)&c + c.a[6]);
      if (c.a[4] == 7) {
        if (kt_w3fs_w3_bench_admit(KT_SL(c), (i64)(r3_ks_bench_end - r3_ks_bench_start))) {
          memcpy(pa_ptr(c.a[2]), r3_ks_bench_start, (size_t)c.res[0]);
          memcpy(pa_ptr(c.a[3]), c.buf, 96);
        }
      } else if (c.a[4] == 8)
        memcpy(c.buf, pa_ptr(c.a[2]), 96);
      else
        c.res[0] =
            (u64)(c.a[4] == 2   ? upt_lookup(dom_pt((unsigned)c.a[0]), PG, (i64)c.a[2], (int)c.a[3])
                  : c.a[4] == 4 ? dom_copy_from_user((unsigned)c.a[0], p, c.a[2], c.a[5])
                  : c.a[4] == 5 ? dom_copy_to_user((unsigned)c.a[0], c.a[2], p, c.a[5])
                  : c.a[4] == 6 ? dom_map_fresh((unsigned)c.a[0], c.a[2], (int)c.a[3])
                                : sys_mem_cap((unsigned)c.a[0], c.a[1], c.a[2], c.a[3]));
    } else if (act == 7) {
      if (c.a[0] == 0)
        c.res[0] = (u64)w1_call_send((unsigned)c.a[1], c.a[2], c.a[3], c.a[4], c.a[5], &c.res[1]);
      else if (c.a[0] == 1)
        c.res[0] = (u64)w1_call_recv((unsigned)c.a[1], &c.res[3], &c.res[1], &c.res[2]);
      else if (c.a[0] == 3) {
        (void)netbroker_step();
        c.res[0] = nb_test_grant_live_conns(1);
      } else if (c.a[0] == 5)
        c.res[0] = clock_ns();
      else {
        if (c.a[0] == 4)
          __asm__ volatile("sti; pause; cli" ::: "memory");
        c.res[0] = rdtsc();
        c.res[1] = tsc_khz;
      }
    } else if (act == 8) {
      w3_exec_cap_lock_op(&c);
    } else if (act == 9) {
      w3_exec_nb_test_op(&c);
    }
  }
}
