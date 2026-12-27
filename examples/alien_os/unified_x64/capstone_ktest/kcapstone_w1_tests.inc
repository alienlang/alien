/* AlienOS Capstone Wave-1 and Wave-2 live 4-vCPU KVM test effects (included by kcapstone.c only
 * under CAPSTONE_W1_TESTS, so release kernels have zero test symbols). The scripts in
 * capstone_kt_w1.aln and capstone_kt_w2.aln state every assertion. MIR-verified Typed Alien-S runs
 * them (capstone_kt_run_s.als) and plans each action (kcapstone_w1w2_leaves.aln, which documents the
 * effect codes and descriptors below). What remains here is only what Alien-S cannot name: locks
 * taken with interrupts saved, a few privileged instructions, serial output, and one call per
 * kernel entry point. The helpers also serve the Wave-3 and AlienFS test files. */

_Static_assert(offsetof(struct kt_w1_ctx, rc) == offsetof(struct kt_w2_ctx, rc) &&
                   offsetof(struct kt_w1_ctx, str_buf) == offsetof(struct kt_w2_ctx, str_buf),
               "Wave-1 and Wave-2 contexts share a header");

static u64 test_count_free_locked(i64 kind) {
  u64 rf = spin_lock_irqsave(&frame_lock);
  u64 n = (u64)(kind == 0 ? kt_w1_mem_op(0, frame_owner, sizeof frame_owner, G_POOL_FRAMES)
                          : kt_w1_mem_op(1, (u8 *)g_tickets, (i64)sizeof g_tickets, 0));
  spin_unlock_irqrestore(&frame_lock, rf);
  return n;
}

static void w1_start_timer(int start_aps) {
  u32 aps = (u32)kt_w1w2_timer_state(st, ST_LEN, percpu, sizeof percpu, 0, (i64)ncpu, start_aps);
  if (aps)
    sched_start_aps(aps, lapic_khz); /* 1 ms quantum */
  lapic_timer(LAPIC, LAPIC_LEN, 0x20000u | VEC_TIMER, (i64)lapic_khz);
  (void)kt_w1w2_timer_state(st, ST_LEN, percpu, sizeof percpu, 1, (i64)ncpu, 0);
}

static void test_start_smp_timer(void) { w1_start_timer(1); }

static void test_stop_smp_timer(void) {
  u32 aps = (u32)kt_w1w2_timer_state(st, ST_LEN, percpu, sizeof percpu, 2, (i64)ncpu, 0);
  if (aps)
    (void)sched_stop_aps(aps);
  while (capstone_reaper_step()) {
  }
}

static _Noreturn void test_fail(const char *tag, i64 detail) {
  print("CAPSTONE_TEST_FAIL ");
  print(tag);
  kv("detail", (u64)detail);
  print("\n");
  test_stop_smp_timer();
  poweroff(1);
}

static int test_wait_svc_ready(u32 dom_id, u64 timeout_ms) {
  u64 t0 = rdtsc(), lim = (u64)kt_w1w2_ms_cycles((i64)timeout_ms, (i64)tsc_khz);
  while (rdtsc() - t0 < lim) {
    while (capstone_reaper_step()) {
    }
    int s = find_live_slot_by_dom_id(dom_id);
    if (s >= 0 && kt_w1w2_svc_ready(doms, sizeof doms, s) == 1)
      return s;
    __asm__ volatile("sti; hlt; cli" ::: "memory");
  }
  return -1;
}

static unsigned w1_spawn_parked(u32 dom_id, int parent_slot) {
  g_test_spawn_parked = 1;
  i64 h = spawn_from_snapshot(dom_id, parent_slot);
  g_test_spawn_parked = 0;
  i64 s = kt_w1w2_spawn_slot(h);
  if (s < 0)
    test_fail("neg7d_spawn", h);
  return (unsigned)s;
}

static i64 w1_fr_call(int kind, unsigned d, u64 a, u64 b, u64 x, u64 y, u64 *out_rdx) {
  u64 fr[22];
  (void)kt_w1w2_frame_pack(fr, sizeof fr, 0, (i64)a, (i64)b, (i64)x, (i64)y);
  i64 r = kind == 0   ? (sys_ipc_send_cap(d, fr), kt_w1w2_frame_get(fr, sizeof fr, 0))
          : kind == 1 ? (sys_floor_op(d, fr), kt_w1w2_frame_get(fr, sizeof fr, 0))
                      : sys_blk_io_cap(d, fr);
  if (out_rdx)
    *out_rdx = (u64)kt_w1w2_frame_get(fr, sizeof fr, 1);
  return r;
}

static i64 w1_call_send(unsigned d, u64 cap, u64 msg, u64 va, u64 rtok, u64 *out_tok) {
  return w1_fr_call(0, d, cap, msg, va, rtok, out_tok);
}

/* Always non-blocking (wait=0) so we never call resched_locked on a synthetic BSP kernel stack frame. */
static i64 w1_call_recv(unsigned d, u64 *out_rdx, u64 *out_r8, u64 *out_r10) {
  u64 fr[22];
  (void)kt_w1w2_frame_pack(fr, sizeof fr, 1, 0, 0, 0, 0);
  (void)sys_ipc_recv_cap(d, 0, fr, 0);
  u64 *out[3] = {out_rdx, out_r8, out_r10};
  for (i64 i = 0; i < 3; ++i)
    if (out[i])
      *out[i] = (u64)kt_w1w2_frame_get(fr, sizeof fr, i + 1);
  return kt_w1w2_frame_get(fr, sizeof fr, 0);
}

/* Performs one planned effect. `w` is the context header both waves share (w[2] = rc, w[3..5] =
 * out1..out3), `d` the descriptor kt_w1w2_plan filled, and `pg` the Wave-2 RPC page when there is one. */
static void kt_w1w2_effect(u8 *ctx, i64 clen, u8 *pg, i64 fx, u64 *d) {
  u64 *w = (u64 *)ctx;
  u8 *text = ctx + offsetof(struct kt_w1_ctx, str_buf);
  switch (fx) {
  case 1: test_fail((const char *)text, (i64)d[0]);
  case 2:
    if (d[1])
      (void)kt_w1_mem_op(8, text, (i64)d[3], (i64)d[2]);
    print((const char *)text);
    if (d[0])
      poweroff(0);
    break;
  case 3:
    if (d[0] == 1)
      __asm__ volatile("sti; hlt; cli" ::: "memory");
    else if (d[0] == 2)
      __asm__ volatile("sti; pause; cli" ::: "memory");
    w[2] = rdtsc();
    w[3] = tsc_khz;
    break;
  case 4: w[2] = clock_ns(); break;
  case 5:
    if (d[0] == 1)
      test_stop_smp_timer();
    else if (d[0] == 3)
      while (capstone_reaper_step()) {
      }
    else
      w1_start_timer(d[0] == 0);
    break;
  case 6:
    g_test_spawn_parked = (int)d[2];
    if (d[3]) {
      g_test_spawn_saw_dying_before_inval = 0;
      g_test_spawn_cut1_kill_slot = (int)d[4];
    }
    w[2] = (u64)spawn_from_snapshot((u32)d[0], (int)d[1]);
    g_test_spawn_parked = 0;
    if (d[5]) {
      g_test_spawn_cut1_kill_slot = -1;
      w[3] = (u64)g_test_spawn_saw_dying_before_inval;
    }
    break;
  case 7: w[2] = (u64)(i64)test_wait_svc_ready((u32)d[0], d[1]); break;
  case 8: {
    u64 rf = d[3] ? spin_lock_irqsave(&frame_lock) : 0, srf = spin_lock_irqsave(&sched_lock);
    if (d[0] == 0)
      sched_set(st, ST_LEN, (i64)d[1], (i64)d[2]);
    else if (d[0] == 1)
      cut1_end_locked((unsigned)d[1], (int)d[2], -1);
    else
      w[2] = (u64)(i64)ipc_wait_transition_sched_locked((unsigned)d[1]);
    spin_unlock_irqrestore(&sched_lock, srf);
    if (d[3])
      spin_unlock_irqrestore(&frame_lock, rf);
    break;
  }
  case 9: w[2] = (u64)sys_mem_cap((unsigned)d[0], d[1], d[2], d[3]); break;
  case 10: {
    u8 *p = d[5] ? pg : ctx + (i64)d[4];
    w[2] = (u64)(d[0] ? dom_copy_to_user((unsigned)d[1], d[2], p, d[3])
                      : dom_copy_from_user((unsigned)d[1], p, d[2], d[3]));
    break;
  }
  case 11: w[2] = (u64)upt_lookup(dom_pt((unsigned)d[0]), PG, (i64)d[1], (int)d[2]); break;
  case 12: w[2] = (u64)sys_dma_cap((unsigned)d[0], d[1], d[2]); break;
  case 13:
    if (d[7])
      g_test_revoke_before_step3 = (int)d[8];
    w[2] = (u64)w1_fr_call((int)d[0], (unsigned)d[1], d[2], d[3], d[4], d[5], d[6] ? &w[3] : 0);
    if (d[7])
      g_test_revoke_before_step3 = -1;
    break;
  case 14: w[2] = (u64)w1_call_recv((unsigned)d[0], &w[3], &w[4], &w[5]); break;
  case 15: {
    u8 *ring = ctx + offsetof(struct kt_w1_ctx, ring);
    w[2] = (u64)(d[0] == 0   ? ipc_ring_push32(ring, 528, ctx + offsetof(struct kt_w1_ctx, ent), 32)
                 : d[0] == 1 ? ipc_retire32(ring, 528, (i64)d[1], (i64)d[2])
                             : ipc_take32(ring, 528, ctx + offsetof(struct kt_w1_ctx, out_ent), 32));
    break;
  }
  case 16: {
    u64 rf = spin_lock_irqsave(&frame_lock);
    if (d[0])
      for (i64 i = 0; kt_w1w2_ring_entry(ctx, clen, i); ++i)
        (void)ipc_ring_push32(doms[d[1]].ring32, 528, ctx + offsetof(struct kt_w1_ctx, ent), 32);
    g_next_reply_tok =
        (u64)kt_w1_ticket_op(ctx, clen, (u8 *)g_tickets, (i64)sizeof g_tickets, frame_owner,
                             (i64)sizeof frame_owner, dma_owner, (i64)sizeof dma_owner,
                             (i64)clock_ns(), (i64)g_next_reply_tok);
    spin_unlock_irqrestore(&frame_lock, rf);
    break;
  }
  case 17: (void)kt_w1w2_atomic(ctx, clen, doms, sizeof doms, &kcs, sizeof kcs, d, 96); break;
  case 18:
    if (d[3])
      *(d[3] == 1 ? &g_test_svc_ready_kill_slot : &g_test_svc_ready_post_store_kill_slot) = (int)d[4];
    w[2] = (u64)sys_svc_ready((unsigned)d[0], d[1], d[2]);
    g_test_svc_ready_kill_slot = g_test_svc_ready_post_store_kill_slot = -1;
    break;
  case 19:
    if (d[0])
      floor_wr32(FLOOR_REG_ADVANCE, (u32)d[1]);
    w[3] = floor_rd32(FLOOR_REG_CUR_SVN);
    w[2] = d[0] ? floor_rd32(FLOOR_REG_STATUS) : w[3];
    break;
  case 20: {
    u64 prf = spin_lock_irqsave(&permit_lock);
    if (d[0] == 0)
      rebind_files_blk_cap_locked((unsigned)d[1]);
    else
      (void)cap_mint(caps_of((unsigned)d[1]), CAPS_DOM, objs, OBJS_LEN, (i64)d[2], (i64)d[3]);
    spin_unlock_irqrestore(&permit_lock, prf);
    break;
  }
  case 21: w[2] = (u64)sys_cap32_op((unsigned)d[0], d[1], d[2], d[3]); break;
  case 22:
    if (d[0] == 5) {
      w[2] = (u64)capstone_dma_quarantined();
      w[3] = (u64)capstone_blk_saw_needs_reset();
      w[4] = (u64)capstone_blk_saw_cfg_irq();
    } else
      w[2] = (u64)(d[0] == 0   ? capstone_blk_io((unsigned)d[1], d[2], d[3], d[4], d[5], 0)
                   : d[0] == 1 ? capstone_blk_init(d[1])
                   : d[0] == 2 ? capstone_blk_irq_gate(0, (unsigned)d[1], d[2], (int)d[3])
                   : d[0] == 3 ? capstone_blk_reset_sync(d[1])
                               : kt_w1_mem_op((i64)d[1], pa_ptr(d[2]), (i64)PG, (i64)d[3]));
    break;
  case 23: w[2] = (u64)(i64)find_live_slot_by_dom_id((u32)d[0]); break;
  case 24:
    w[2] = test_count_free_locked(0);
    w[5] |= (u64)g_afs_fence << 8;
    break;
  case 25:
    w[2] = (u64)(d[0] == 0   ? kt_w2_mem_op((i64)d[1], pa_ptr(d[2]), (i64)d[3], (i64)d[4], 0)
                 : d[0] == 1 ? (i64)g32(pa_ptr(d[1]), d[2])
                 : d[0] == 2 ? sys_gpu_commit((unsigned)d[1], d[2], d[3], d[4], d[5], d[6])
                 : d[0] == 3 ? capstone_display_quarantined()
                             : capstone_gpu_emergency_takeover(d[1]));
    break;
  case 26: {
    u64 prf = d[0] ? spin_lock_irqsave(&permit_lock) : 0;
    u8 *tbl = ctx + offsetof(struct kt_w2_ctx, tbl);
    if (d[1] == 5) {
      for (i64 s = -1; (s = kt_w1w2_consent_next(g_cap32_tbl, sizeof g_cap32_tbl, s + 1, d + 9, 16)) >= 0;)
        (void)cap32_mint(g_cap32_tbl, CAP32_LEN, objs, OBJS_LEN, (i64)d[9], (i64)d[10]);
      w[2] = (u64)kt_w2_mem_op(4, (u8 *)g_consent_bind, (i64)sizeof g_consent_bind, 0, 0);
    } else
      w[2] = (u64)(d[1] == 0   ? sys_cap32_op((unsigned)d[2], d[3], d[4], d[5])
                   : d[1] == 1 ? cap32_mint(d[2] ? g_cap32_tbl : tbl, CAP32_LEN, objs, OBJS_LEN, (i64)d[3],
                                            (i64)d[4])
                   : d[1] == 2 ? cap32_check_consume(tbl, CAP32_LEN, objs, OBJS_LEN, (i64)d[2], (i64)d[3])
                   : d[1] == 3 ? cap32_revoke_slot(g_cap32_tbl, CAP32_LEN, (i64)d[2])
                               : kt_w2_mem_op((i64)d[2], (u8 *)g_consent_tickets,
                                             (i64)sizeof g_consent_tickets, (i64)d[3], (i64)d[4]));
    if (d[0])
      spin_unlock_irqrestore(&permit_lock, prf);
    break;
  }
  case 27:
    if (d[0] == 0) {
      struct cap_inp_event ev;
      u64 arm_srf = 0;
      if (capstone_inp_arm_wait((unsigned)d[1], &ev, &arm_srf) == 0)
        spin_unlock_irqrestore(&sched_lock, arm_srf);
      (void)kt_w1w2_inp_arm_finish(doms, sizeof doms, (i64)d[1], (i64)clock_ns());
    } else if (d[0] == 1) {
      u64 fr[24];
      (void)kt_w1w2_frame_pack(fr, sizeof fr, 2, (i64)d[2], 0, 0, 0);
      w[2] = (u64)(i64)sys_inp_recv((unsigned)d[1], 0, fr);
      w[3] = (u64)kt_w1w2_frame_get(fr, sizeof fr, 0);
    } else
      capstone_inp_test_inject_overflow();
    break;
  default: break;
  }
}

_Noreturn void capstone_run_w1_test(u64 mode) {
  static struct kt_w1_ctx c;
  u64 d[12];
  (void)kt_w1w2_ctx_init(&c, sizeof c, (i64)mode);
  for (;;) {
    i64 act = kt_w1_step((u8 *)&c, (i64)sizeof c, (u8 *)doms, (i64)sizeof doms, st, ST_LEN,
                         &kcs, (i64)sizeof kcs);
    kt_w1w2_effect((u8 *)&c, sizeof c, 0, kt_w1w2_plan(1, act, &c, sizeof c, d, sizeof d), d);
  }
}
