/* AlienOS Capstone Wave-3 live 4-vCPU KVM adversarial test hooks (included by kcapstone.c
 * ONLY under #ifdef CAPSTONE_W1_TESTS so release unified.elf has ZERO test symbols).
 * Packet/ticket/banner builders, consent minting, polling/reap/B3/B4 loops, and FSM drivers for
 * Modes 154/161/162/177/178/179/184/191/192/2107 live in dual-arch MIR-verified Typed Alien-S
 * modules capstone_kt_w3_s.aln and capstone_kt_w3b_s.aln. */

extern i64 kt_w3_pack_env(u8 *, i64, const u8 *, i64, i64, i64, i64, const u8 *, i64, i64, i64);
extern i64 kt_w3_rpc_reply(u8 *, i64, const u8 *, i64, i64, i64, i64, i64, i64, i64, i64);
extern i64 kt_w3_permit_op(u8 *, i64, u8 *, i64, u8 *, i64, const u8 *, i64, u8 *, i64, i64);
extern i64 kt_w3_mint_step(u8 *, i64, const u8 *, i64, const u8 *, i64, const u8 *, i64, i64);
extern i64 kt_w3_step_a(u8 *, i64, u8 *, i64, const u8 *, i64, const u8 *, i64, const u8 *, i64);
extern i64 kt_w3_step_b(u8 *, i64, u8 *, i64, const u8 *, i64, const u8 *, i64, const u8 *, i64,
                        const u8 *, i64, u8 *, i64);

struct w3_ctx {
  u64 r[32], a[8], res[6], arr[16];
  u8 buf[256], env0[72], env1[72], tag[32], banner[192], eg[32], treq[120], meta[80];
};

_Static_assert(
    sizeof(struct w3_ctx) == 1352 && offsetof(struct w3_ctx, a) == 256 &&
        offsetof(struct w3_ctx, res) == 320 && offsetof(struct w3_ctx, arr) == 368 &&
        offsetof(struct w3_ctx, buf) == 496 && offsetof(struct w3_ctx, env0) == 752 &&
        offsetof(struct w3_ctx, env1) == 824 && offsetof(struct w3_ctx, tag) == 896 &&
        offsetof(struct w3_ctx, banner) == 928 && offsetof(struct w3_ctx, eg) == 1120 &&
        offsetof(struct w3_ctx, treq) == 1152 && offsetof(struct w3_ctx, meta) == 1272 &&
        sizeof(struct dom) == 1256 && offsetof(struct dom, used) == 72 &&
        offsetof(struct dom, fvec) == 120 && offsetof(struct dom, dom_id) == 368 &&
        offsetof(struct dom, untrusted) == 376 && offsetof(struct dom, svc_ready) == 392 &&
        offsetof(struct dom, dom_gen) == 400 && offsetof(struct dom, ready_ver) == 408 &&
        offsetof(struct dom, dom_hwm) == 424 && offsetof(struct dom, dom_sinks_ceil) == 432 &&
        offsetof(struct dom, move_pa) == 984 && offsetof(struct dom, move_slot_state) == 1112 &&
        sizeof(struct consent_ticket_req) == 120 && sizeof(struct cap32_mint_req) == 96 &&
        sizeof(struct egress_snapshot) == 32 && sizeof kglob == 128 &&
        G_DMA_NET_POOL_FRAMES == 64u && CAP_EP_FILES == 17u && CAP_EP_DISPLAY == 18u &&
        CAP_EP_NETBROKER == 20u && OP_FS_PICKER_LIST == 0x0106u &&
        OP_UI_CONSENT_TICKET_NOTIFY == 0x0202u && CAP32_OP_TICKET_CREATE == 0u &&
        CAP32_OP_MINT == 1u && CAP32_OP_SNAPSHOT_EGRESS == 3u && NET_OP_TX_IDX == 7 &&
        NET_OP_RX_IDX == 8 && CAP_SPAWN == 1 && CAP_DMA == 6 && OBJ_SPAWN == 1 &&
        OBJ_NETBROKER == 8 && AOS_R_USE == 1 && AOS_R_SEND == 4 && DS_DYING == 6 && D_CTX == 80 &&
        F_RDI == 9 && F_RIP == 17 && F_RSP == 20 && offsetof(struct cap_ipc_env, arg0) == 40 &&
        offsetof(struct cap_ipc_env, arg1) == 48 && U_STACK_TOP == 0x40200000ull &&
        U_HEAP + 104ull * PG == 0x40168000ull && U_HEAP + 107ull * PG == 0x4016b000ull &&
        KS_OP_COUNTER_READ == 1u && KS_OP_CAP_MINT == 3u && KS_OP_AOSK_RECONCILE == 5u &&
        KS_OP_AOSK_RESERVE == 6u && KS_OP_AOSK_SEAL_BLOCK == 7u && KS_OP_AOSK_GENESIS == 12u &&
        KS_OP_MASK_R3 == 16352u && offsetof(struct kcap_state, next_consent_tid) == 176 &&
        offsetof(struct kcap_state, ev_m_gen) == 184 && SYS_MEM_ALLOC_PAGES == 0 &&
        sizeof(struct consent_bind) == 112 && offsetof(struct consent_bind, obj_meta_epoch) == 12,
    "w3_ctx / dom / KS_OP ABI layout mismatch with capstone_kt_w3{,b}_s.aln");

/* ---- Ring-3 CAP-B4 inline assembly stub (kept strictly intact for CPL=3 SYSCALL fidelity) ---- */
extern const u8 r3_ks_bench_start[];
extern const u8 r3_ks_bench_end[];
/* clang-format off */
__asm__(
    ".section .rodata\n"
    ".balign 16\n"
    "r3_ks_bench_start:\n"
    "  movq %rdi, %rbx\n"          /* rbx = ctl */
    "  movq 16(%rbx), %rbp\n"      /* rbp = buf_va */
    "  xorl %r12d, %r12d\n"        /* r12 = i = 0 */
    "  movq 32(%rbx), %r13\n"
    "  addq 40(%rbx), %r13\n"      /* r13 = warmup + iters */
    "  xorl %r14d, %r14d\n"        /* r14 = sum_cycles */
    "1:\n"
    "  cmpq %r13, %r12\n"
    "  jae 5f\n"
    "  cmpq $0, 48(%rbx)\n"        /* mode == 0 (COUNTER_READ) ? */
    "  jne 2f\n"
    "  movq $0, 0(%rbp)\n"         /* zero dst qword before copyout */
    "  jmp 3f\n"
    "2:\n"                         /* mode == 1 (SEAL_BLOCK): populate 24 B header */
    "  movq 56(%rbx), %rax\n"
    "  movq %rax, 0(%rbp)\n"       /* +0: tx_token */
    "  movl %r12d, 8(%rbp)\n"      /* +8: block_seq = i */
    "  movl $0, 12(%rbp)\n"        /* +12: flags=0, reserved=0 */
    "  movl $4032, 16(%rbp)\n"     /* +16: payload_len = 4032 */
    "  movl $0, 20(%rbp)\n"        /* +20: reserved2 = 0 */
    "3:\n"
    "  movq 0(%rbx), %rdi\n"       /* ks_cap */
    "  movq 8(%rbx), %rsi\n"       /* op */
    "  xorl %r10d, %r10d\n"        /* arg2 = 0 */
    "  movq %rbp, %r8\n"           /* buf_va */
    "  movq 24(%rbx), %r9\n"       /* buf_len */
    "  lfence\n"
    "  rdtsc\n"
    "  shlq $32, %rdx\n"
    "  orq %rdx, %rax\n"
    "  movq %rax, %r15\n"          /* r15 = t0 */
    "  lfence\n"
    "  xorl %edx, %edx\n"          /* arg1 = 0 */
    "  movl $27, %eax\n"           /* SYS_KEYSTORE_OP */
    "  syscall\n"
    "  movq %rax, %rcx\n"          /* save rc */
    "  movq %rdx, %r11\n"          /* save outcome */
    "  lfence\n"
    "  rdtsc\n"
    "  shlq $32, %rdx\n"
    "  orq %rdx, %rax\n"
    "  lfence\n"
    "  subq %r15, %rax\n"          /* rax = delta_cycles */
    "  testq %rcx, %rcx\n"         /* fail closed on rc != 0 */
    "  jnz 6f\n"
    "  testq %r11, %r11\n"         /* fail closed on outcome != BOOT_OK (0) */
    "  jnz 7f\n"
    "  cmpq $0, 48(%rbx)\n"
    "  jne 4f\n"
    "  movq 0(%rbp), %rcx\n"
    "  cmpq 64(%rbx), %rcx\n"      /* verify copied-out effective_svn */
    "  jne 8f\n"
    "  jmp 9f\n"
    "4:\n"
    "  movabsq $0x314b4c424b534f41, %rcx\n" /* "AOSKBLK1" LE */
    "  cmpq %rcx, 0(%rbp)\n"
    "  jne 8f\n"
    "  cmpl %r12d, 32(%rbp)\n"     /* verify copied-out block_seq == i */
    "  jne 8f\n"
    "9:\n"
    "  cmpq 32(%rbx), %r12\n"      /* i >= warmup? */
    "  jb 10f\n"
    "  addq %rax, %r14\n"
    "  incq 88(%rbx)\n"
    "10:\n"
    "  incq %r12\n"
    "  jmp 1b\n"
    "5:\n"
    "  movq %r14, 72(%rbx)\n"
    "  movq $0, 80(%rbx)\n"
    "  xorl %edi, %edi\n"
    "  movl $16, %eax\n"           /* SYS_EXIT(0) */
    "  syscall\n"
    "  ud2\n"
    "6:\n"
    "  movq $1, 80(%rbx)\n"
    "  jmp 11f\n"
    "7:\n"
    "  movq $2, 80(%rbx)\n"
    "  jmp 11f\n"
    "8:\n"
    "  movq $3, 80(%rbx)\n"
    "11:\n"
    "  movq $1, %rdi\n"
    "  movl $16, %eax\n"           /* SYS_EXIT(1) */
    "  syscall\n"
    "  ud2\n"
    "r3_ks_bench_end:\n"
    ".previous\n"
);
/* clang-format on */

static i64 w3_rpc_env(unsigned src_s, u64 ep_cap, u32 expect_src, u16 op, u64 cap32_h, const u8 *pl,
                      u16 plen, u64 op_id, u64 *out_pva, u32 *out_err, u64 *out_outcome,
                      u64 *out_stage, u64 timeout_ms) {
  u64 tx_va = U_HEAP + 102ull * PG, tok = 0, out[3] = {0xffffu, 0xffffu, 0xffffu};
  if (out_pva)
    *out_pva = 0;
  if (out_err)
    *out_err = 0xffffu;
  if (out_outcome)
    *out_outcome = 0xffffu;
  if (out_stage)
    *out_stage = 0xffffu;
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
      if (out_err)
        *out_err = (u32)out[0];
      if (out_outcome)
        *out_outcome = out[1];
      if (out_stage)
        *out_stage = out[2];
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

static void w3_req(int ok, const char *tag) {
  if (!ok)
    test_fail(tag, -1);
}

static void w3_boot_core_svcs(unsigned *out_init, int *out_blk, int *out_nic, int *out_files,
                              unsigned *out_disp) {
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
  if (out_init)
    *out_init = init_s;
  if (out_blk)
    *out_blk = blk_s;
  if (out_nic)
    *out_nic = nic_s;
  if (out_files)
    *out_files = files_s;
  if (out_disp)
    *out_disp = disp_s;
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
      p64(st, ST_DOM(slot) + D_CTX + F_RIP * 8, c->a[3]);
      if (c->a[1] == 3) {
        p64(st, ST_DOM(slot) + D_CTX + F_RDI * 8, c->a[4]);
        p64(st, ST_DOM(slot) + D_CTX + F_RSP * 8, c->a[5]);
      }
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
  memset(&c, 0, sizeof c);
  c.r[1] = mode;
  int part_b = (mode == 177 || mode == 184 || mode == 191), mint = 0;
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
      unsigned is = 0, ds = 0;
      int bs = -1, ns = -1, fs = -1;
      w3_boot_core_svcs(&is, &bs, &ns, &fs, &ds);
      c.r[2] = is;
      c.r[3] = (u64)bs;
      c.r[4] = (u64)ns;
      c.r[5] = (u64)fs;
      c.r[6] = ds;
    } else if (act == 3) {
      c.res[0] = w1_spawn_parked((u32)c.a[0], (int)c.a[1]);
    } else if (act == 5) {
      u32 err = 0;
      u16 plen = (u16)(c.a[5] & 0xffffu);
      c.res[0] = (u64)w3_rpc_env((unsigned)c.a[0], c.a[1], (u32)c.a[2], (u16)c.a[3], c.a[4],
                                 plen ? c.buf : 0, plen, c.a[6], &c.res[4], &err, &c.res[2],
                                 &c.res[3], c.a[7]);
      c.res[1] = err;
    } else if (act == 6) {
      u8 *p = c.a[6] == 4096 ? pbuf : ((u8 *)&c + c.a[6]);
      if (c.a[4] == 7) {
        u64 clen = (u64)(r3_ks_bench_end - r3_ks_bench_start);
        c.res[0] = clen;
        if (clen > 0 && clen <= PG) {
          memcpy(pa_ptr(c.a[2]), r3_ks_bench_start, (size_t)clen);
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
