/* AlienOS Capstone Wave-2 live 4-vCPU KVM adversarial test runner (included by kcapstone.c
 * ONLY under #ifdef CAPSTONE_W1_TESTS so release unified.elf has ZERO test symbols).
 * Test logic, RPC/poll loops, struct scans, and per-mode FSMs live in freestanding MIR-verified
 * Typed Alien-S (capstone_kt_w2_s.aln); C retains only locks/atomics and primitive syscalls. */

_Noreturn void capstone_run_w2_test(u64 mode) {
  static struct kt_w2_ctx c;
  static u8 pg[4096];
  memset(&c, 0, sizeof c);
  c.mode = mode;
  for (;;) {
    i64 act = kt_w2_step((u8 *)&c, (i64)sizeof c, pg, (i64)sizeof pg, (const u8 *)doms,
                         (i64)sizeof doms, g_cap32_tbl, (i64)sizeof g_cap32_tbl, caps_all,
                         (i64)sizeof caps_all, (u8 *)&kcs, (i64)sizeof kcs);
    if (act <= 1) {
      if (act == 1)
        test_fail((const char *)c.str_buf, (i64)c.a0);
      if (c.a0)
        (void)kt_w1_mem_op(8, c.str_buf, (i64)sizeof c.str_buf, (i64)c.a1);
      print((const char *)c.str_buf);
      poweroff(0);
    } else if (act == 3) {
      if (c.a0 == 0)
        test_start_smp_timer();
      else if (c.a0 == 1)
        test_stop_smp_timer();
      else if (c.a0 == 2) {
        while (capstone_reaper_step()) {
        }
      } else if (c.a0 == 3)
        c.rc = (i64)clock_ns();
      else {
        if (c.a0 == 5)
          __asm__ volatile("sti; pause; cli" ::: "memory");
        c.rc = (i64)rdtsc();
        c.out1 = tsc_khz;
      }
    } else if (act == 4) {
      g_test_spawn_parked = (c.a2 == 1);
      if (c.a2 == 2) {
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
      else if (c.a0 == 2)
        c.out1 = __atomic_load_n(&doms[c.a1].svc_ready, __ATOMIC_SEQ_CST);
      else if (c.a0 == 3)
        __atomic_store_n(&doms[c.a1].svc_ready, (u32)c.a2, __ATOMIC_SEQ_CST);
      else {
        c.rc = (i64)test_count_free_locked(0);
        c.out3 |= (u64)g_afs_fence << 8;
      }
    } else if (act == 7) {
      u8 *p = c.a2 == 4096 ? pg : ((u8 *)&c + c.a2);
      c.rc = c.a0 == 0   ? sys_mem_cap((unsigned)c.a1, c.a2, c.a3, c.a4)
             : c.a0 == 1 ? dom_copy_from_user((unsigned)c.a1, p, c.a3, c.a4)
                         : dom_copy_to_user((unsigned)c.a1, c.a3, p, c.a4);
    } else if (act == 8) {
      c.rc = c.a0 == 0 ? w1_call_send((unsigned)c.a1, c.a2, c.a3, c.a4, c.a5, &c.out1)
                       : w1_call_recv((unsigned)c.a1, &c.out1, &c.out2, &c.out3);
    } else if (act == 9) {
      u8 *pb = (u8 *)(uintptr_t)(c.a0 == 1 && c.a1 ? G_DMA_GPU_FB : G_DMA_GPU_OVL);
      i64 plen = (i64)(VGPU_W * (c.a0 == 1 && c.a1 ? VGPU_CLIENT_H : VGPU_OVL_H) * 4u);
      c.rc = c.a0 <= 1   ? kt_w2_mem_op((i64)c.a0, pb, plen, (i64)(c.a0 ? c.a2 : c.a1), 0)
             : c.a0 == 2 ? (i64)g32(pb, c.a1)
             : c.a0 == 3 ? sys_gpu_commit((unsigned)c.a1, CAP_GPU, c.a2, c.a3, c.a4, c.a5)
             : c.a0 == 4 ? capstone_display_quarantined()
                         : capstone_gpu_emergency_takeover(c.a1);
    } else if (act == 10) {
      int lock = (c.a0 >= 7);
      u64 prf = lock ? spin_lock_irqsave(&permit_lock) : 0;
      if (c.a0 == 8) {
        for (unsigned s = 0; s < 32; ++s)
          if (!(rd_u16(g_cap32_tbl, s * 32u + 26u) & CAP32_FLAG_LIVE))
            (void)cap32_mint(
                g_cap32_tbl, CAP32_LEN, objs, OBJS_LEN, (i64)(s | ((u64)OBJ_CONSENT << 32)),
                (i64)((u64)AOS_R_USE | ((u64)(CAP32_FLAG_LIVE | CAP32_FLAG_ONESHOT) << 32)));
        c.rc = kt_w2_mem_op(4, (u8 *)g_consent_bind, (i64)sizeof g_consent_bind, 0, 0);
      } else {
        c.rc = c.a0 == 0   ? sys_cap32_op((unsigned)c.a1, c.a2, c.a3, c.a4)
               : c.a0 == 1 ? cap32_mint(c.a4 ? g_cap32_tbl : c.tbl, CAP32_LEN, objs, OBJS_LEN,
                                        (i64)c.a1, (i64)c.a2)
               : c.a0 == 2
                   ? cap32_check_consume(c.tbl, CAP32_LEN, objs, OBJS_LEN, (i64)c.a1, (i64)c.a2)
               : c.a0 == 3 ? cap32_revoke_slot(g_cap32_tbl, CAP32_LEN, (i64)c.a1)
                           : kt_w2_mem_op((i64)(c.a0 - 4), (u8 *)g_consent_tickets,
                                          (i64)sizeof g_consent_tickets, (i64)c.a1, (i64)c.a2);
      }
      if (lock)
        spin_unlock_irqrestore(&permit_lock, prf);
    } else if (act == 11) {
      if (c.a0 == 0) {
        struct cap_inp_event ev;
        u64 arm_srf = 0;
        if (capstone_inp_arm_wait((unsigned)c.a1, &ev, &arm_srf) == 0)
          spin_unlock_irqrestore(&sched_lock, arm_srf);
        doms[c.a1].inp_restarted = 1;
        __atomic_store_n(&doms[c.a1].inp_deadline_ns, clock_ns() - 1000ull, __ATOMIC_RELEASE);
      } else if (c.a0 == 1) {
        u64 fake_f[24];
        memset(fake_f, 0, sizeof fake_f);
        fake_f[F_RDI] = CAP_INP;
        fake_f[F_RSI] = c.a2;
        fake_f[F_RDX] = 1ull;
        c.rc = sys_inp_recv((unsigned)c.a1, 0, fake_f);
        c.out1 = fake_f[F_RAX];
      } else
        capstone_inp_test_inject_overflow();
    }
  }
}
