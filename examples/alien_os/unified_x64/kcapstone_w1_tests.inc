/* AlienOS Capstone Wave-1 live 4-vCPU KVM adversarial test runner (included by kcapstone.c).
 * Test logic, loops, non-atomic struct scans, and per-mode FSMs live in freestanding MIR-verified
 * Typed Alien-S (capstone_kt_w1_s.aln); C retains only cross-file helpers, locks/atomics, and
 * single-shot syscall dispatch. */

extern i64 kt_w1_mem_op(i64 op, u8 *buf, i64 blen, i64 a0);
extern i64 kt_w1_ticket_op(u8 *ctx, i64 clen, u8 *tkt, i64 tlen, const u8 *fown, i64 flen,
                           const u8 *down, i64 dlen, i64 now_ns, i64 next_tok);
extern i64 kt_w1_step(u8 *ctx, i64 clen, u8 *doms, i64 dlen, const u8 *st, i64 stlen, const u8 *kcs,
                      i64 kcslen);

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
        offsetof(struct reply_ticket, pending_obj_cls) == 73 && sizeof(struct dom) == 1256 &&
        offsetof(struct dom, used) == 72 && offsetof(struct dom, end) == 80 &&
        offsetof(struct dom, exit_code) == 84 && offsetof(struct dom, quarantined) == 396 &&
        offsetof(struct dom, dom_gen) == 400 && offsetof(struct dom, ready_ver) == 408 &&
        offsetof(struct dom, dom_sinks_ceil) == 432 && offsetof(struct dom, ring32) == 456 &&
        offsetof(struct kcap_state, aosu1_svn) == 32 &&
        offsetof(struct kcap_state, multi_caller) == 48 && ST_LEN == 8192 && ST_DOM(1) == 256 &&
        D_STATE == 0 && CAP_BLK == 2 && BLK_OP_STATUS == 2 && AOS_EAGAIN == -11 &&
        SYS_MEM_UNMAP == 1 && REPLY_TICKET_SHARED == 56u && REPLY_TICKET_QUOTA == 8u &&
        G_POOL_FRAMES == 4096u && G_DMA_USER_FRAMES == 768u && U_MOVE == 0x40180000ull &&
        U_DMA == 0x40190000ull,
    "kt_w1_ctx/dom/kcap_state/reply_ticket ABI mismatch with capstone_kt_w1_s.aln");

static u64 test_count_free_locked(i64 kind) {
  u64 rf = spin_lock_irqsave(&frame_lock);
  u64 n = (u64)(kind == 0 ? kt_w1_mem_op(0, frame_owner, sizeof frame_owner, G_POOL_FRAMES)
                          : kt_w1_mem_op(1, (u8 *)g_tickets, (i64)sizeof g_tickets, 0));
  spin_unlock_irqrestore(&frame_lock, rf);
  return n;
}

static void w1_start_timer(int start_aps) {
  u32 all = (1u << ncpu) - 1;
  u64 count = lapic_khz; /* 1 ms quantum */
  p64(st, ST_STOP, 0);
  if (start_aps && ncpu > 1)
    sched_start_aps(all & ~1u, count);
  lapic_timer(LAPIC, LAPIC_LEN, 0x20000u | VEC_TIMER, (i64)count);
  __atomic_store_n(&percpu[0].stopped, 0, __ATOMIC_RELEASE);
  __atomic_store_n(&percpu[0].timer_on, 1, __ATOMIC_RELEASE);
}

static void test_start_smp_timer(void) { w1_start_timer(1); }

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

static i64 w1_fr_call(int kind, unsigned d, u64 a, u64 b, u64 x, u64 y, u64 *out_rdx) {
  u64 fr[22];
  memset(fr, 0, sizeof fr);
  fr[F_RDI] = a;
  fr[F_RSI] = b;
  fr[F_RDX] = x;
  fr[F_R10] = y;
  i64 r = kind == 0   ? (sys_ipc_send_cap(d, fr), (i64)fr[F_RAX])
          : kind == 1 ? (sys_floor_op(d, fr), (i64)fr[F_RAX])
                      : sys_blk_io_cap(d, fr);
  if (out_rdx)
    *out_rdx = fr[F_RDX];
  return r;
}

static i64 w1_call_send(unsigned d, u64 cap, u64 msg, u64 va, u64 rtok, u64 *out_tok) {
  return w1_fr_call(0, d, cap, msg, va, rtok, out_tok);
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

_Noreturn void capstone_run_w1_test(u64 mode) {
  static struct kt_w1_ctx c;
  memset(&c, 0, sizeof c);
  c.mode = mode;
  for (;;) {
    i64 act = kt_w1_step((u8 *)&c, (i64)sizeof c, (u8 *)doms, (i64)sizeof doms, st, ST_LEN,
                         (const u8 *)&kcs, (i64)sizeof kcs);
    if (act <= 2) {
      if (act == 1)
        test_fail((const char *)c.str_buf, (i64)c.a0);
      print((const char *)c.str_buf);
      if (act == 0)
        poweroff(0);
    } else if (act == 3) {
      if (c.a1 == 2)
        __asm__ volatile("sti; hlt; cli" ::: "memory");
      else if (c.a1 == 3)
        __asm__ volatile("sti; pause; cli" ::: "memory");
      c.rc = (i64)rdtsc();
      c.out1 = tsc_khz;
    } else if (act == 4) {
      if (c.a0 == 0 || c.a0 == 2)
        w1_start_timer(c.a0 == 0);
      else if (c.a0 == 1)
        test_stop_smp_timer();
      else {
        while (capstone_reaper_step()) {
        }
      }
    } else if (act == 5) {
      g_test_spawn_parked = (int)c.a2;
      c.rc = spawn_from_snapshot((u32)c.a0, (int)c.a1);
      g_test_spawn_parked = 0;
    } else if (act == 6) {
      c.rc = test_wait_svc_ready((u32)c.a0, c.a1);
    } else if (act == 7) {
      u64 rf = c.a0 == 3 ? spin_lock_irqsave(&frame_lock) : 0;
      u64 srf = spin_lock_irqsave(&sched_lock);
      if (c.a0 == 0)
        sched_set(st, ST_LEN, (i64)c.a1, (i64)c.a2);
      else if (c.a0 == 1)
        cut1_end_locked((unsigned)c.a1, (int)c.a2, -1);
      else
        c.rc = ipc_wait_transition_sched_locked((unsigned)c.a1);
      spin_unlock_irqrestore(&sched_lock, srf);
      if (c.a0 == 3)
        spin_unlock_irqrestore(&frame_lock, rf);
    } else if (act == 8) {
      c.rc = c.a0 == 0   ? sys_mem_cap((unsigned)c.a1, c.a2, c.a3, c.a4)
             : c.a0 == 1 ? dom_copy_to_user((unsigned)c.a1, c.a2, c.buf, c.a3)
             : c.a0 == 2 ? dom_copy_from_user((unsigned)c.a1, c.buf, c.a2, c.a3)
             : c.a0 == 3 ? upt_lookup(dom_pt((unsigned)c.a1), PG, (i64)c.a2, (int)c.a3)
                         : sys_dma_cap((unsigned)c.a1, c.a2, c.a3);
    } else if (act == 9) {
      c.rc = c.a0 == 0 ? w1_call_send((unsigned)c.a1, c.a2, c.a3, c.a4, c.a5, &c.out1)
                       : w1_call_recv((unsigned)c.a1, &c.out1, &c.out2, &c.out3);
    } else if (act == 10) {
      c.rc = c.a0 == 0   ? ipc_ring_push32(c.ring, 528, c.ent, 32)
             : c.a0 == 1 ? ipc_retire32(c.ring, 528, (i64)c.a1, (i64)c.a2)
                         : ipc_take32(c.ring, 528, c.out_ent, 32);
    } else if (act == 11) {
      u64 rf = spin_lock_irqsave(&frame_lock);
      if (c.a0 == 6) {
        for (u64 i = 0; i < 16; ++i) {
          p64(c.ent, 0, 0x2000ull + i);
          (void)ipc_ring_push32(doms[c.a1].ring32, 528, c.ent, 32);
        }
        c.a0 = 1;
        c.a1 = c.a2;
        c.a2 = c.a3;
      }
      g_next_reply_tok =
          (u64)kt_w1_ticket_op((u8 *)&c, (i64)sizeof c, (u8 *)g_tickets, (i64)sizeof g_tickets,
                               frame_owner, (i64)sizeof frame_owner, dma_owner,
                               (i64)sizeof dma_owner, (i64)clock_ns(), (i64)g_next_reply_tok);
      spin_unlock_irqrestore(&frame_lock, rf);
    } else if (act == 12) {
      if (c.a0 == 0)
        c.out2 = __atomic_load_n(&doms[c.a1].svc_ready, __ATOMIC_SEQ_CST);
      else if (c.a0 == 1) {
        __atomic_store_n(&doms[c.a1].svc_ready, (u32)c.a2, __ATOMIC_SEQ_CST);
        __atomic_store_n(&doms[c.a1].ready_ver, c.a3, __ATOMIC_SEQ_CST);
      } else if (c.a0 == 2)
        c.rc = (i64)__atomic_load_n(&g_health_state, __ATOMIC_SEQ_CST);
      else if (c.a0 == 4)
        __atomic_add_fetch(&doms[c.a1].active_syscalls, 1, __ATOMIC_SEQ_CST);
    } else if (act == 13) {
      if (c.a0 == 0) {
        if (c.a4)
          *(c.a4 == 1 ? &g_test_svc_ready_kill_slot : &g_test_svc_ready_post_store_kill_slot) =
              (int)c.a5;
        c.rc = sys_svc_ready((unsigned)c.a1, c.a2, c.a3);
        g_test_svc_ready_kill_slot = g_test_svc_ready_post_store_kill_slot = -1;
      } else if (c.a0 <= 2) {
        if (c.a0 == 1)
          floor_wr32(FLOOR_REG_ADVANCE, (u32)c.a1);
        c.out1 = floor_rd32(FLOOR_REG_CUR_SVN);
        c.rc = (i64)(c.a0 == 1 ? floor_rd32(FLOOR_REG_STATUS) : c.out1);
      } else if (c.a0 == 4) {
        u64 prf = spin_lock_irqsave(&permit_lock);
        if (c.a1 == 0)
          rebind_files_blk_cap_locked((unsigned)c.a2);
        else
          (void)cap_mint(caps_of((unsigned)c.a2), CAPS_DOM, objs, OBJS_LEN,
                         (i64)(c.a3 | ((u64)OBJ_DOM(c.a4) << 32)), (i64)c.a5);
        spin_unlock_irqrestore(&permit_lock, prf);
      } else if (c.a0 == 5) {
        g_test_revoke_before_step3 = (int)OBJ_DOM(c.a1);
        c.rc = w1_call_send((unsigned)c.a2, c.a3, c.a4, c.a5, 0, 0);
        g_test_revoke_before_step3 = -1;
      } else {
        c.rc = c.a0 == 3 ? w1_fr_call(1, (unsigned)c.a1, CAP_FLOOR, FLOOR_OP_ADVANCE, 0, 0, &c.out1)
                         : sys_cap32_op((unsigned)c.a1, c.a2, c.a3, c.a4);
      }
    } else if (act == 14) {
      if (c.a0 == 6) {
        c.rc = capstone_dma_quarantined();
        c.out1 = (u64)capstone_blk_saw_needs_reset();
        c.out2 = (u64)capstone_blk_saw_cfg_irq();
      } else {
        c.rc = c.a0 == 0   ? w1_fr_call(2, (unsigned)c.a1, c.a2, c.a3, c.a4, c.a5, 0)
               : c.a0 == 2 ? capstone_blk_io((unsigned)c.a1, c.a2, c.a3, c.a4, c.a5, 0)
               : c.a0 == 3 ? capstone_blk_init(c.a1)
               : c.a0 == 4 ? capstone_blk_irq_gate(0, (unsigned)c.a1, c.a2, (int)c.a3)
               : c.a0 == 5 ? capstone_blk_reset_sync(c.a1)
                           : kt_w1_mem_op((i64)(c.a0 - 1), pa_ptr(c.a1), (i64)PG, (i64)c.a2);
      }
    }
  }
}
