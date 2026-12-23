/* AlienOS Capstone Wave-2 live 4-vCPU KVM adversarial test runner (included by kcapstone.c
 * ONLY under #ifdef CAPSTONE_W1_TESTS so release unified.elf has ZERO test symbols).
 * Test logic, struct packing/mutation, overlay/FB scans, and per-mode FSMs live in freestanding
 * MIR-verified Typed Alien-S (capstone_kt_w2_s.aln). */

extern i64 kt_w2_pack_rpc_env(u8 *pg, i64 pglen, i64 op, i64 src_dom_id, i64 src_dom_gen, i64 op_id,
                              const u8 *pl, i64 pllen, i64 plen);
extern i64 kt_w2_fill_u32(u8 *buf, i64 blen, i64 val);
extern i64 kt_w2_check_u32(const u8 *buf, i64 blen, i64 val);
extern i64 kt_w2_set_cticket_owner(u8 *tickets, i64 tlen, i64 tid, i64 owner_dom_id);
extern i64 kt_w2_expire_all_ctickets(u8 *tickets, i64 tlen);
extern i64 kt_w2_expire_all_cbind(u8 *binds, i64 blen);
extern i64 kt_w2_step(u8 *ctx, i64 clen);

struct kt_w2_ctx {
  u64 pc, mode;
  i64 rc;
  u64 out1, out2, out3;
  u64 a0, a1, a2, a3, a4, a5;
  u64 r[24];
  u8 str_buf[192];
  u8 pl[32];
  u8 rx[256];
  u8 eg[32];
  u8 treq[120];
  u8 mreq[96];
  u8 cid[32];
  u8 tbl[1024];
};

_Static_assert(
    sizeof(struct kt_w2_ctx) == 2072 && offsetof(struct kt_w2_ctx, rc) == 16 &&
        offsetof(struct kt_w2_ctx, a0) == 48 && offsetof(struct kt_w2_ctx, r) == 96 &&
        offsetof(struct kt_w2_ctx, str_buf) == 288 && offsetof(struct kt_w2_ctx, pl) == 480 &&
        offsetof(struct kt_w2_ctx, rx) == 512 && offsetof(struct kt_w2_ctx, eg) == 768 &&
        offsetof(struct kt_w2_ctx, treq) == 800 && offsetof(struct kt_w2_ctx, mreq) == 920 &&
        offsetof(struct kt_w2_ctx, cid) == 1016 && offsetof(struct kt_w2_ctx, tbl) == 1048 &&
        sizeof(struct cap_ipc_env) == 72 && offsetof(struct cap_ipc_env, arg3) == 64 &&
        sizeof(struct egress_snapshot) == 32 && offsetof(struct egress_snapshot, ev_m_gen) == 28 &&
        sizeof(struct consent_ticket_req) == 120 &&
        offsetof(struct consent_ticket_req, picker_space_epoch) == 80 &&
        offsetof(struct consent_ticket_req, photo_cid) == 88 &&
        sizeof(struct cap32_mint_req) == 96 && offsetof(struct cap32_mint_req, photo_cid) == 64 &&
        VGPU_W == 320u && VGPU_CLIENT_H == 168u && VGPU_OVL_H == 32u && CAP32_LEN == 1024,
    "kt_w2_ctx/egress/consent/cap32 ABI mismatch with capstone_kt_w2_s.aln");

static i64 w2_rpc_to_live(unsigned src_s, u64 ep_cap, u32 dst_dom, u16 op, const u8 *pl, u16 plen,
                          u64 op_id, u64 *out_pva, u32 *out_err) {
  if (out_pva)
    *out_pva = 0;
  if (out_err)
    *out_err = 0xffffu;
  u64 tx_va = U_HEAP + 100ull * PG;
  if (sys_mem_cap(src_s, SYS_MEM_ALLOC_PAGES, tx_va, 1) != 1)
    return -1;
  static u8 pg[4096];
  u64 msg = (u64)kt_w2_pack_rpc_env(pg, sizeof pg, op, doms[src_s].dom_id, (i64)doms[src_s].dom_gen,
                                    (i64)op_id, pl, pl ? (i64)plen : 0, plen);
  if (!dom_copy_to_user(src_s, tx_va, pg, sizeof pg)) {
    (void)sys_mem_cap(src_s, SYS_MEM_UNMAP, tx_va, 1);
    return -2;
  }
  u64 tok = 0;
  i64 sr = w1_call_send(src_s, ep_cap, msg, tx_va, 0, &tok);
  (void)sys_mem_cap(src_s, SYS_MEM_UNMAP, tx_va, 1);
  if (sr != 0)
    return sr;
  u64 t0 = rdtsc(), lim = 2000ull * tsc_khz;
  while (rdtsc() - t0 < lim) {
    u64 rdx = 0, pva = 0, rtok = 0;
    i64 rep = w1_call_recv(src_s, &rdx, &pva, &rtok);
    if (rep == AOS_EAGAIN) {
      __asm__ volatile("sti; pause; cli" ::: "memory");
      continue;
    }
    if (rep < 0)
      return rep;
    if (rtok == tok && (u32)(rdx >> 32) == dst_dom) {
      if (out_err)
        *out_err = (u32)((rep >> 16) & 0xffffu);
      if (out_pva)
        *out_pva = pva;
      else if (pva)
        (void)sys_mem_cap(src_s, SYS_MEM_UNMAP, pva, 1);
      return rep;
    }
    if (pva)
      (void)sys_mem_cap(src_s, SYS_MEM_UNMAP, pva, 1);
  }
  return AOS_EAGAIN;
}

static u8 *w2_ctx_buf(struct kt_w2_ctx *c, u64 sel) {
  if (sel == 0)
    return c->eg;
  if (sel == 1)
    return c->treq;
  if (sel == 2)
    return c->mreq;
  return c->rx;
}

static void w2_exec_gpu_cap(struct kt_w2_ctx *c, i64 act) {
  if (act == 9) {
    if (c->a0 == 0)
      (void)kt_w2_fill_u32((u8 *)(uintptr_t)G_DMA_GPU_OVL, (i64)(VGPU_W * VGPU_OVL_H * 4u),
                           (i64)c->a1);
    else if (c->a0 == 1)
      c->rc =
          kt_w2_check_u32((const u8 *)(uintptr_t)(c->a1 ? G_DMA_GPU_FB : G_DMA_GPU_OVL),
                          (i64)(VGPU_W * (c->a1 ? VGPU_CLIENT_H : VGPU_OVL_H) * 4u), (i64)c->a2);
    else if (c->a0 == 2)
      c->rc = (i64)g32((const u8 *)(uintptr_t)G_DMA_GPU_OVL, c->a1);
    else if (c->a0 == 3)
      c->rc = sys_gpu_commit((unsigned)c->a1, CAP_GPU, c->a2, c->a3, c->a4, c->a5);
    else if (c->a0 == 4)
      c->rc = capstone_display_quarantined();
    else if (c->a0 == 5)
      c->rc = capstone_gpu_emergency_takeover(c->a1);
    return;
  }
  if (c->a0 == 0)
    c->rc = sys_cap32_op((unsigned)c->a1, c->a2, c->a3, c->a4);
  else if (c->a0 == 1)
    c->rc =
        cap32_mint(c->a4 ? g_cap32_tbl : c->tbl, CAP32_LEN, objs, OBJS_LEN, (i64)c->a1, (i64)c->a2);
  else if (c->a0 == 2)
    c->rc = cap32_check_consume(c->tbl, CAP32_LEN, objs, OBJS_LEN, (i64)c->a1, (i64)c->a2);
  else if (c->a0 == 3)
    c->rc = cap32_revoke_slot(g_cap32_tbl, CAP32_LEN, (i64)c->a1);
  else if (c->a0 == 5) {
    if (c->a1 == 0)
      memset(g_cap32_tbl, 0, sizeof g_cap32_tbl);
    else
      p32(g_cap32_tbl, c->a2, (u32)c->a3);
  } else if (c->a0 == 6)
    c->rc = kt_w2_set_cticket_owner((u8 *)g_consent_tickets, (i64)sizeof g_consent_tickets,
                                    (i64)c->a1, (i64)c->a2);
  else if (c->a0 == 7) {
    u64 prf = spin_lock_irqsave(&permit_lock);
    (void)kt_w2_expire_all_ctickets((u8 *)g_consent_tickets, (i64)sizeof g_consent_tickets);
    spin_unlock_irqrestore(&permit_lock, prf);
  } else if (c->a0 == 8) {
    u64 prf = spin_lock_irqsave(&permit_lock);
    for (unsigned s = 0; s < 32; ++s) {
      if ((rd_u16(g_cap32_tbl, (u64)s * 32ull + 26ull) & CAP32_FLAG_LIVE) == 0) {
        (void)cap32_mint(
            g_cap32_tbl, CAP32_LEN, objs, OBJS_LEN, (i64)((u64)s | ((u64)OBJ_CONSENT << 32)),
            (i64)((u64)AOS_R_USE | ((u64)(CAP32_FLAG_LIVE | CAP32_FLAG_ONESHOT) << 32)));
      }
    }
    (void)kt_w2_expire_all_cbind((u8 *)g_consent_bind, (i64)sizeof g_consent_bind);
    spin_unlock_irqrestore(&permit_lock, prf);
  }
}

static void w2_exec_inp_op(struct kt_w2_ctx *c) {
  if (c->a0 == 0) {
    struct cap_inp_event dummy_ev;
    u64 arm_srf = 0;
    if (capstone_inp_arm_wait((unsigned)c->a1, &dummy_ev, &arm_srf) == 0)
      spin_unlock_irqrestore(&sched_lock, arm_srf);
    doms[c->a1].inp_restarted = 1;
    __atomic_store_n(&doms[c->a1].inp_deadline_ns, clock_ns() - 1000ull, __ATOMIC_RELEASE);
  } else if (c->a0 == 1) {
    u64 tw0 = rdtsc();
    c->rc = 0;
    while (rdtsc() - tw0 < 500ull * tsc_khz) {
      __asm__ volatile("sti; pause; cli" ::: "memory");
      u64 fake_f[24];
      memset(fake_f, 0, sizeof fake_f);
      fake_f[F_RDI] = CAP_INP;
      fake_f[F_RSI] = c->a2;
      fake_f[F_RDX] = 1ull;
      int sw = sys_inp_recv((unsigned)c->a1, 0, fake_f);
      if (sw == 0 && (i64)fake_f[F_RAX] == 0) {
        struct cap_inp_event got_ev;
        if (dom_copy_from_user((unsigned)c->a1, &got_ev, c->a2, sizeof got_ev) &&
            got_ev.type == 1u && got_ev.code == 18u) {
          c->rc = 1;
          break;
        }
      }
      if (sw == 0 && (i64)fake_f[F_RAX] == AOS_EIO) {
        c->rc = AOS_EIO;
        break;
      }
    }
  } else if (c->a0 == 2) {
    capstone_inp_test_inject_overflow();
  }
}

_Noreturn void capstone_run_w2_test(u64 mode) {
  static struct kt_w2_ctx c;
  memset(&c, 0, sizeof c);
  c.mode = mode;
  for (;;) {
    i64 act = kt_w2_step((u8 *)&c, (i64)sizeof c);
    if (act == 0) {
      print((const char *)c.str_buf);
      if (c.a0) {
        num(c.a1);
        print("\n");
      }
      poweroff(0);
    } else if (act == 1) {
      test_fail((const char *)c.str_buf, (i64)c.a0);
    } else if (act == 2) {
      test_spin_ms(c.a0);
    } else if (act == 3) {
      if (c.a0 == 0)
        test_start_smp_timer();
      else if (c.a0 == 1)
        test_stop_smp_timer();
      else if (c.a0 == 2) {
        while (capstone_reaper_step()) {
        }
      } else
        c.rc = (i64)clock_ns();
    } else if (act == 4) {
      if (c.a2 == 1)
        g_test_spawn_parked = 1;
      else if (c.a2 == 2) {
        g_test_spawn_saw_dying_before_inval = 0;
        g_test_spawn_cut1_kill_slot = (int)c.a3;
      }
      c.rc = spawn_from_snapshot((u32)c.a0, (int)c.a1);
      g_test_spawn_parked = 0;
      g_test_spawn_cut1_kill_slot = -1;
      c.out1 = (u64)g_test_spawn_saw_dying_before_inval;
    } else if (act == 5) {
      c.rc = test_wait_svc_ready((u32)c.a0, c.a1);
    } else if (act == 6) {
      if (c.a0 == 0) {
        u64 srf = spin_lock_irqsave(&sched_lock);
        cut1_end_locked((unsigned)c.a1, (int)c.a2, -1);
        spin_unlock_irqrestore(&sched_lock, srf);
      } else if (c.a0 == 1)
        c.rc = find_live_slot_by_dom_id((u32)c.a1);
      else if (c.a0 == 2) {
        c.rc = (i64)doms[c.a1].dom_gen;
        c.out1 = __atomic_load_n(&doms[c.a1].svc_ready, __ATOMIC_SEQ_CST);
        c.out2 = g64(caps_of((unsigned)c.a1), c.a2 * 32ull);
      } else if (c.a0 == 3)
        __atomic_store_n(&doms[c.a1].svc_ready, (u32)c.a2, __ATOMIC_SEQ_CST);
      else if (c.a0 == 4) {
        c.rc = (i64)test_count_free_pool();
        c.out1 = g_ev_m_gen;
        c.out2 = g_space_epoch[2];
        c.out3 = (u64)g_space_needs_reconcile[2] | ((u64)g_afs_fence << 8);
      } else if (c.a0 == 5) {
        g_live_egress_epoch++;
        c.rc = (i64)g_live_egress_epoch;
      } else
        c.rc = (doms[c.a1].inp_wait != 0 || doms[c.a1].inp_deadline_ns != 0 ||
                doms[c.a1].inp_restarted != 0)
                   ? 1
                   : 0;
    } else if (act == 7) {
      if (c.a0 == 0)
        c.rc = sys_mem_cap((unsigned)c.a1, c.a2, c.a3, c.a4);
      else if (c.a0 == 1)
        c.rc = dom_copy_from_user((unsigned)c.a1, w2_ctx_buf(&c, c.a2), c.a3, c.a4);
      else
        c.rc = dom_copy_to_user((unsigned)c.a1, c.a3, w2_ctx_buf(&c, c.a2), c.a4);
    } else if (act == 8) {
      u16 op = (u16)(c.a3 & 0xffffu), plen = (u16)((c.a3 >> 16) & 0xffffu),
          rxn = (u16)((c.a3 >> 32) & 0xffffu);
      u64 pva = 0;
      u32 err = 0;
      c.rc = w2_rpc_to_live((unsigned)c.a0, c.a1, (u32)c.a2, op, c.pl, plen, c.a4, rxn ? &pva : 0,
                            &err);
      c.out1 = err;
      c.out2 = pva ? 1 : 0;
      c.out3 = 0;
      if (rxn && pva) {
        c.out3 = (u64)dom_copy_from_user((unsigned)c.a0, c.rx, pva + 72ull, rxn);
        (void)sys_mem_cap((unsigned)c.a0, SYS_MEM_UNMAP, pva, 1);
      }
    } else if (act == 9 || act == 10) {
      w2_exec_gpu_cap(&c, act);
    } else if (act == 11) {
      w2_exec_inp_op(&c);
    }
  }
}
