/* AlienOS Capstone Wave-1 live 4-vCPU KVM adversarial test runner (included by kcapstone.c).
 * Test logic, ring/ticket scans, and per-mode FSMs live in freestanding MIR-verified Typed Alien-S
 * (capstone_kt_w1_s.aln); C retains only cross-file helpers, locks/atomics, and syscall dispatch.
 */

extern i64 kt_w1_count_zero_u8(const u8 *buf, i64 blen, i64 n);
extern i64 kt_w1_count_free_tickets(const u8 *tickets, i64 tlen);
extern i64 kt_w1_shorten_tickets(u8 *tickets, i64 tlen, i64 by_req, i64 key, i64 new_exp);
extern i64 kt_w1_dirty_free_ticket(u8 *tickets, i64 tlen);
extern i64 kt_w1_check_ticket_dirty(const u8 *tickets, i64 tlen, i64 idx);
extern i64 kt_w1_saturate_tickets(u8 *tickets, i64 tlen, i64 files_gen, i64 exp_ns, i64 tok_base);
extern i64 kt_w1_pack_desc32(u8 *out, i64 olen, i64 msg, i64 src_dom, i64 src_gen, i64 rtok);
extern i64 kt_w1_fill_u8(u8 *buf, i64 blen, i64 val);
extern i64 kt_w1_check_u8(const u8 *buf, i64 blen, i64 val);
extern i64 kt_w1_step(u8 *ctx, i64 clen);

struct kt_w1_ctx {
  u64 pc, mode;
  i64 rc;
  u64 out1, out2, out3;
  u64 a0, a1, a2, a3, a4, a5;
  u64 r[24];
  u8 str_buf[160];
  u8 ring[528];
  u8 ent[32];
  u8 out_ent[32];
  u8 buf[128];
};

_Static_assert(
    sizeof(struct kt_w1_ctx) == 1168 && offsetof(struct kt_w1_ctx, rc) == 16 &&
        offsetof(struct kt_w1_ctx, a0) == 48 && offsetof(struct kt_w1_ctx, r) == 96 &&
        offsetof(struct kt_w1_ctx, str_buf) == 288 && offsetof(struct kt_w1_ctx, ring) == 448 &&
        offsetof(struct kt_w1_ctx, ent) == 976 && offsetof(struct kt_w1_ctx, out_ent) == 1008 &&
        offsetof(struct kt_w1_ctx, buf) == 1040 && sizeof(struct cap_ipc_env) == 72 &&
        sizeof(struct svc_ready_obs) == 104 && offsetof(struct svc_ready_obs, deps) == 8 &&
        sizeof(struct reply_ticket) == 208 &&
        offsetof(struct reply_ticket, req_prov_pending) == 72 &&
        offsetof(struct reply_ticket, pending_obj_cls) == 73 && REPLY_TICKET_SHARED == 56u &&
        REPLY_TICKET_QUOTA == 8u && G_POOL_FRAMES == 4096u && G_DMA_USER_FRAMES == 768u &&
        U_MOVE == 0x40180000ull && U_DMA == 0x40190000ull,
    "kt_w1_ctx/reply_ticket/svc_ready_obs ABI mismatch with capstone_kt_w1_s.aln");

static u64 test_count_free_pool(void) {
  u64 rf = spin_lock_irqsave(&frame_lock);
  u64 n = (u64)kt_w1_count_zero_u8(frame_owner, sizeof frame_owner, G_POOL_FRAMES);
  spin_unlock_irqrestore(&frame_lock, rf);
  return n;
}

static u64 test_count_free_dma(void) {
  u64 rf = spin_lock_irqsave(&frame_lock);
  u64 n = (u64)kt_w1_count_zero_u8(dma_owner, sizeof dma_owner, G_DMA_USER_FRAMES);
  spin_unlock_irqrestore(&frame_lock, rf);
  return n;
}

static u64 test_count_free_shared_tickets(void) {
  u64 rf = spin_lock_irqsave(&frame_lock);
  u64 n = (u64)kt_w1_count_free_tickets((const u8 *)g_tickets, (i64)sizeof g_tickets);
  spin_unlock_irqrestore(&frame_lock, rf);
  return n;
}

static void test_spin_ms(u64 ms) {
  u64 t0 = rdtsc(), lim = ms * tsc_khz;
  while (rdtsc() - t0 < lim)
    __asm__ volatile("sti; pause; cli" ::: "memory");
}

static void test_start_smp_timer(void) {
  u32 all = (1u << ncpu) - 1;
  u64 count = lapic_khz * 1000 / 1000; /* 1 ms quantum */
  p64(st, ST_STOP, 0);
  if (ncpu > 1)
    sched_start_aps(all & ~1u, count);
  lapic_timer(LAPIC, LAPIC_LEN, 0x20000u | VEC_TIMER, (i64)count);
  __atomic_store_n(&percpu[0].stopped, 0, __ATOMIC_RELEASE);
  __atomic_store_n(&percpu[0].timer_on, 1, __ATOMIC_RELEASE);
}

static void test_stop_smp_timer(void) {
  u32 all = (1u << ncpu) - 1;
  __atomic_store_n((u64 *)(st + ST_STOP), 1, __ATOMIC_RELEASE);
  if (ncpu > 1)
    (void)sched_stop_aps(all & ~1u);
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
  u64 t0 = rdtsc(), lim = timeout_ms * tsc_khz;
  while (rdtsc() - t0 < lim) {
    while (capstone_reaper_step()) {
    }
    int s = find_live_slot_by_dom_id(dom_id);
    if (s >= 0 && __atomic_load_n(&doms[s].svc_ready, __ATOMIC_SEQ_CST) == 1)
      return s;
    __asm__ volatile("sti; hlt; cli" ::: "memory");
  }
  return -1;
}

static unsigned w1_spawn_parked(u32 dom_id, int parent_slot) {
  g_test_spawn_parked = 1;
  i64 h = spawn_from_snapshot(dom_id, parent_slot);
  g_test_spawn_parked = 0;
  if (h < 0)
    test_fail("neg7d_spawn", h);
  return (unsigned)((u64)h >> 52);
}

static i64 w1_call_send(unsigned d, u64 cap, u64 msg, u64 va, u64 rtok, u64 *out_tok) {
  u64 fr[22];
  memset(fr, 0, sizeof fr);
  fr[F_RDI] = cap;
  fr[F_RSI] = msg;
  fr[F_RDX] = va;
  fr[F_R10] = rtok;
  sys_ipc_send_cap(d, fr);
  if (out_tok)
    *out_tok = fr[F_RDX];
  return (i64)fr[F_RAX];
}

/* Always non-blocking (wait=0) so we never call resched_locked on a synthetic BSP kernel stack
 * frame. */
static i64 w1_call_recv(unsigned d, u64 *out_rdx, u64 *out_r8, u64 *out_r10) {
  u64 fr[22];
  memset(fr, 0, sizeof fr);
  fr[F_RDI] = CAP_SELF;
  fr[F_RIP] = 0x400002ull;
  (void)sys_ipc_recv_cap(d, 0, fr, 0);
  if (out_rdx)
    *out_rdx = fr[F_RDX];
  if (out_r8)
    *out_r8 = fr[F_R8];
  if (out_r10)
    *out_r10 = fr[F_R10];
  return (i64)fr[F_RAX];
}

static int w1_enter_wait(unsigned d) {
  if (w1_call_recv(d, 0, 0, 0) != AOS_EAGAIN)
    return -1;
  u64 rf = spin_lock_irqsave(&frame_lock);
  u64 srf = spin_lock_irqsave(&sched_lock);
  int entered = ipc_wait_transition_sched_locked(d);
  spin_unlock_irqrestore(&sched_lock, srf);
  spin_unlock_irqrestore(&frame_lock, rf);
  return entered;
}

static i64 w1_call_blk_io(unsigned d, u64 cap, u64 op, u64 sector, u64 va) {
  u64 fr[22];
  memset(fr, 0, sizeof fr);
  fr[F_RDI] = cap;
  fr[F_RSI] = op;
  fr[F_RDX] = sector;
  fr[F_R10] = va;
  return sys_blk_io_cap(d, fr);
}

static void w1_drain_ring(unsigned d) {
  for (unsigned i = 0; i < 32; ++i) {
    u64 r8 = 0;
    i64 r = w1_call_recv(d, 0, &r8, 0);
    if (r == AOS_EAGAIN)
      break;
    if (r8)
      (void)sys_mem_cap(d, SYS_MEM_UNMAP, r8, 1);
  }
}

static void w1_exec_ticket_op(struct kt_w1_ctx *c) {
  if (c->a0 == 0) {
    c->rc = (i64)test_count_free_pool();
    c->out1 = test_count_free_dma();
    c->out2 = test_count_free_shared_tickets();
    return;
  }
  u64 rf = spin_lock_irqsave(&frame_lock);
  if (c->a0 == 1 || c->a0 == 2)
    c->rc = kt_w1_shorten_tickets((u8 *)g_tickets, (i64)sizeof g_tickets, (i64)(c->a0 == 2),
                                  (i64)c->a1, (i64)(clock_ns() + c->a2));
  else if (c->a0 == 3)
    c->rc = kt_w1_dirty_free_ticket((u8 *)g_tickets, (i64)sizeof g_tickets);
  else if (c->a0 == 4)
    c->rc = kt_w1_check_ticket_dirty((const u8 *)g_tickets, (i64)sizeof g_tickets, (i64)c->a1);
  else if (c->a0 == 5)
    g_next_reply_tok = (u64)kt_w1_saturate_tickets(
        (u8 *)g_tickets, (i64)sizeof g_tickets, (i64)doms[c->a1].dom_gen,
        (i64)(clock_ns() + 5000000000ull), (i64)g_next_reply_tok);
  spin_unlock_irqrestore(&frame_lock, rf);
}

static void w1_exec_dom_svc(struct kt_w1_ctx *c, i64 act) {
  if (act == 12) {
    if (c->a0 == 0) {
      c->rc = (i64)doms[c->a1].dom_gen;
      c->out1 = doms[c->a1].ready_ver;
      c->out2 = __atomic_load_n(&doms[c->a1].svc_ready, __ATOMIC_SEQ_CST);
      c->out3 = doms[c->a1].quarantined;
    } else if (c->a0 == 1) {
      __atomic_store_n(&doms[c->a1].svc_ready, (u32)c->a2, __ATOMIC_SEQ_CST);
      __atomic_store_n(&doms[c->a1].ready_ver, c->a3, __ATOMIC_SEQ_CST);
    } else if (c->a0 == 2) {
      c->rc = (i64)__atomic_load_n(&g_health_state, __ATOMIC_SEQ_CST);
      c->out1 = g_multi_caller;
      c->out2 = g_aosu1_svn;
    } else if (c->a0 == 3) {
      c->rc = (i64)doms[c->a1].dom_sinks_ceil;
      if (c->a2)
        doms[c->a1].dom_sinks_ceil = (u32)c->a3;
    } else if (c->a0 == 4) {
      __atomic_add_fetch(&doms[c->a1].active_syscalls, 1, __ATOMIC_SEQ_CST);
    } else if (c->a0 == 5) {
      u64 t0 = rdtsc(), lim = c->a2 * tsc_khz;
      c->rc = 0;
      while (rdtsc() - t0 < lim) {
        while (capstone_reaper_step()) {
        }
        if (!doms[c->a1].used) {
          c->rc = (doms[c->a1].end == END_EXIT && doms[c->a1].exit_code == 0) ? 1 : 0;
          break;
        }
        __asm__ volatile("sti; hlt; cli" ::: "memory");
      }
      c->out1 = (u64)(i64)doms[c->a1].exit_code;
    }
    return;
  }
  if (c->a0 == 0) {
    if (c->a4 == 1)
      g_test_svc_ready_kill_slot = (int)c->a5;
    else if (c->a4 == 2)
      g_test_svc_ready_post_store_kill_slot = (int)c->a5;
    c->rc = sys_svc_ready((unsigned)c->a1, c->a2, c->a3);
    g_test_svc_ready_kill_slot = -1;
    g_test_svc_ready_post_store_kill_slot = -1;
  } else if (c->a0 == 1) {
    floor_wr32(FLOOR_REG_ADVANCE, (u32)c->a1);
    c->rc = (i64)floor_rd32(FLOOR_REG_STATUS);
    c->out1 = floor_rd32(FLOOR_REG_CUR_SVN);
  } else if (c->a0 == 2) {
    c->rc = (i64)floor_rd32(FLOOR_REG_CUR_SVN);
  } else if (c->a0 == 3) {
    u64 fr[22];
    memset(fr, 0, sizeof fr);
    fr[F_RDI] = CAP_FLOOR;
    fr[F_RSI] = FLOOR_OP_ADVANCE;
    sys_floor_op((unsigned)c->a1, fr);
    c->rc = (i64)fr[F_RAX];
    c->out1 = fr[F_RDX];
  } else if (c->a0 == 4) {
    u64 prf = spin_lock_irqsave(&permit_lock);
    if (c->a1 == 0)
      rebind_files_blk_cap_locked((unsigned)c->a2);
    else
      (void)cap_mint(caps_of((unsigned)c->a2), CAPS_DOM, objs, OBJS_LEN,
                     (i64)(c->a3 | ((u64)OBJ_DOM(c->a4) << 32)), (i64)c->a5);
    spin_unlock_irqrestore(&permit_lock, prf);
  } else if (c->a0 == 5) {
    g_test_revoke_before_step3 = (int)OBJ_DOM(c->a1);
    c->rc = w1_call_send((unsigned)c->a2, c->a3, c->a4, c->a5, 0, 0);
    g_test_revoke_before_step3 = -1;
  } else if (c->a0 == 6) {
    c->rc = sys_cap32_op((unsigned)c->a1, c->a2, c->a3, c->a4);
  }
}

static void w1_exec_blk_op(struct kt_w1_ctx *c) {
  if (c->a0 == 0)
    c->rc = w1_call_blk_io((unsigned)c->a1, c->a2, c->a3, c->a4, c->a5);
  else if (c->a0 == 1) {
    u64 t0 = rdtsc(), lim = c->a2 * tsc_khz;
    for (;;) {
      i64 st_io = w1_call_blk_io((unsigned)c->a1, CAP_BLK, BLK_OP_STATUS, 0, 0);
      if (st_io != AOS_EAGAIN || rdtsc() - t0 > lim) {
        c->rc = st_io;
        break;
      }
      __asm__ volatile("sti; pause; cli" ::: "memory");
    }
  } else if (c->a0 == 2)
    c->rc = capstone_blk_io((unsigned)c->a1, c->a2, c->a3, c->a4, c->a5, 0);
  else if (c->a0 == 3)
    c->rc = capstone_blk_init(c->a1);
  else if (c->a0 == 4)
    c->rc = capstone_blk_irq_gate(0, (unsigned)c->a1, c->a2, (int)c->a3);
  else if (c->a0 == 5)
    c->rc = capstone_blk_reset_sync(c->a1);
  else if (c->a0 == 6) {
    c->rc = capstone_dma_quarantined();
    c->out1 = (u64)capstone_blk_saw_needs_reset();
    c->out2 = (u64)capstone_blk_saw_cfg_irq();
  } else if (c->a0 == 7)
    (void)kt_w1_fill_u8(pa_ptr(c->a1), (i64)PG, (i64)c->a2);
  else if (c->a0 == 8)
    c->rc = kt_w1_check_u8(pa_ptr(c->a1), (i64)PG, (i64)c->a2);
}

_Noreturn void capstone_run_w1_test(u64 mode) {
  static struct kt_w1_ctx c;
  memset(&c, 0, sizeof c);
  c.mode = mode;
  for (;;) {
    i64 act = kt_w1_step((u8 *)&c, (i64)sizeof c);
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
      print((const char *)c.str_buf);
    } else if (act == 3) {
      test_spin_ms(c.a0);
    } else if (act == 4) {
      if (c.a0 == 0)
        test_start_smp_timer();
      else if (c.a0 == 1)
        test_stop_smp_timer();
      else if (c.a0 == 2) {
        p64(st, ST_STOP, 0);
        lapic_timer(LAPIC, LAPIC_LEN, 0x20000u | VEC_TIMER, (i64)lapic_khz);
        __atomic_store_n(&percpu[0].stopped, 0, __ATOMIC_RELEASE);
        __atomic_store_n(&percpu[0].timer_on, 1, __ATOMIC_RELEASE);
      } else {
        while (capstone_reaper_step()) {
        }
      }
    } else if (act == 5) {
      if (c.a2)
        g_test_spawn_parked = 1;
      c.rc = spawn_from_snapshot((u32)c.a0, (int)c.a1);
      g_test_spawn_parked = 0;
    } else if (act == 6) {
      c.rc = test_wait_svc_ready((u32)c.a0, c.a1);
    } else if (act == 7) {
      if (c.a0 <= 1) {
        u64 srf = spin_lock_irqsave(&sched_lock);
        if (c.a0 == 0)
          sched_set(st, ST_LEN, (i64)c.a1, (i64)c.a2);
        else
          cut1_end_locked((unsigned)c.a1, (int)c.a2, -1);
        spin_unlock_irqrestore(&sched_lock, srf);
      } else if (c.a0 == 2)
        c.rc = (i64)g32(st, ST_DOM(c.a1) + D_STATE);
      else
        c.rc = w1_enter_wait((unsigned)c.a1);
    } else if (act == 8) {
      if (c.a0 == 0)
        c.rc = sys_mem_cap((unsigned)c.a1, c.a2, c.a3, c.a4);
      else if (c.a0 == 1)
        c.rc = dom_copy_to_user((unsigned)c.a1, c.a2, c.buf, c.a3);
      else if (c.a0 == 2)
        c.rc = dom_copy_from_user((unsigned)c.a1, c.buf, c.a2, c.a3);
      else if (c.a0 == 3)
        c.rc = upt_lookup(dom_pt((unsigned)c.a1), PG, (i64)c.a2, (int)c.a3);
      else
        c.rc = sys_dma_cap((unsigned)c.a1, c.a2, c.a3);
    } else if (act == 9) {
      if (c.a0 == 0)
        c.rc = w1_call_send((unsigned)c.a1, c.a2, c.a3, c.a4, c.a5, &c.out1);
      else if (c.a0 == 1)
        c.rc = w1_call_recv((unsigned)c.a1, &c.out1, &c.out2, &c.out3);
      else if (c.a0 == 2)
        w1_drain_ring((unsigned)c.a1);
      else {
        u64 t0 = rdtsc(), lim = c.a2 * tsc_khz;
        c.rc = AOS_EAGAIN;
        c.out1 = c.out2 = c.out3 = 0;
        while (rdtsc() - t0 < lim) {
          c.rc = w1_call_recv((unsigned)c.a1, &c.out1, &c.out2, &c.out3);
          if (c.rc != AOS_EAGAIN)
            break;
          __asm__ volatile("sti; hlt; cli" ::: "memory");
        }
        if (c.out2)
          (void)sys_mem_cap((unsigned)c.a1, SYS_MEM_UNMAP, c.out2, 1);
      }
    } else if (act == 10) {
      if (c.a0 == 0)
        c.rc = ipc_ring_push32(c.ring, 528, c.ent, 32);
      else if (c.a0 == 1)
        c.rc = ipc_retire32(c.ring, 528, (i64)c.a1, (i64)c.a2);
      else if (c.a0 == 2)
        c.rc = ipc_take32(c.ring, 528, c.out_ent, 32);
      else if (c.a0 == 3) {
        u64 rf = spin_lock_irqsave(&frame_lock);
        u8 d32[32];
        for (unsigned i = 0; i < 16; ++i) {
          (void)kt_w1_pack_desc32(d32, 32, (i64)(0x2000ull + i), DOM_BLK_DRV,
                                  (i64)doms[c.a2].dom_gen, 0);
          (void)ipc_ring_push32(doms[c.a1].ring32, 528, d32, 32);
        }
        (void)kt_w1_shorten_tickets((u8 *)g_tickets, (i64)sizeof g_tickets, 0, (i64)c.a3,
                                    (i64)(clock_ns() + c.a4));
        spin_unlock_irqrestore(&frame_lock, rf);
      } else
        c.rc = (g32(doms[c.a1].ring32, 4) != g32(doms[c.a1].ring32, 0)) ? 1 : 0;
    } else if (act == 11) {
      w1_exec_ticket_op(&c);
    } else if (act == 12 || act == 13) {
      w1_exec_dom_svc(&c, act);
    } else if (act == 14) {
      w1_exec_blk_op(&c);
    }
  }
}
