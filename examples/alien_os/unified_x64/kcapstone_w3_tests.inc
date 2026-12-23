/* AlienOS Capstone Wave-3 live 4-vCPU KVM adversarial test hooks (included by kcapstone.c
 * ONLY under #ifdef CAPSTONE_W1_TESTS so release unified.elf has ZERO test symbols).
 * Packet builders, ticket/notify builders, assertions, and step-machine drivers for Modes
 * 154/161/162/177/178/179/184/191/192/2107 live in dual-arch MIR-verified Typed Alien-S modules
 * capstone_kt_w3_s.aln and capstone_kt_w3b_s.aln. */

extern i64 kt_w3_pack_env(u8 *, i64, const u8 *, i64, i64, i64, i64, const u8 *, i64, i64, i64);
extern i64 kt_w3_mint_prep(i64, u8 *, i64, const u8 *, i64, i64, i64, const u8 *, i64, u8 *, i64);
extern i64 kt_w3_badport_prep(u8 *, i64, u8 *, i64, const u8 *, i64, u8 *, i64, i64, i64, i64, i64);
extern i64 kt_w3_step_a(u8 *, i64, u8 *, i64, const u8 *, i64, const u8 *, i64);
extern i64 kt_w3_step_b(u8 *, i64, u8 *, i64, const u8 *, i64, const u8 *, i64, const u8 *, i64,
                        const u8 *, i64);

struct w3_ctx {
  u64 r[32], a[8];
  i64 res[6];
  u64 arr[16];
  u8 buf[256], env0[72], env1[72], tag[32], banner[160];
};

struct r3_ks_bench_ctl {
  u64 ks_cap, op, buf_va, buf_len, warmup, iters, mode, tx_token, expect_svn, sum_cycles, fail_code,
      iters_done;
};

_Static_assert(
    sizeof(struct w3_ctx) == 1088 && offsetof(struct w3_ctx, a) == 256 &&
        offsetof(struct w3_ctx, res) == 320 && offsetof(struct w3_ctx, arr) == 368 &&
        offsetof(struct w3_ctx, buf) == 496 && offsetof(struct w3_ctx, env0) == 752 &&
        offsetof(struct w3_ctx, env1) == 824 && offsetof(struct w3_ctx, tag) == 896 &&
        offsetof(struct w3_ctx, banner) == 928 && sizeof(struct r3_ks_bench_ctl) == 96 &&
        sizeof(struct dom) == 1256 && offsetof(struct dom, dom_id) == 368 &&
        offsetof(struct dom, untrusted) == 376 && offsetof(struct dom, svc_ready) == 392 &&
        offsetof(struct dom, dom_gen) == 400 && offsetof(struct dom, dom_hwm) == 424 &&
        offsetof(struct dom, dom_sinks_ceil) == 432 && offsetof(struct dom, move_pa) == 984 &&
        offsetof(struct dom, move_slot_state) == 1112 && sizeof(struct consent_ticket_req) == 120 &&
        sizeof(struct cap32_mint_req) == 96 && sizeof(struct egress_snapshot) == 32 &&
        G_DMA_NET_POOL_FRAMES == 64u && CAP_EP_DISPLAY == 18u && CAP_EP_NETBROKER == 20u &&
        KS_OP_COUNTER_READ == 1u && KS_OP_CAP_MINT == 3u && KS_OP_AOSK_RECONCILE == 5u &&
        KS_OP_AOSK_RESERVE == 6u && KS_OP_AOSK_SEAL_BLOCK == 7u && KS_OP_AOSK_GENESIS == 12u &&
        KS_OP_MASK_R3 == 16352u && offsetof(struct kcap_state, next_consent_tid) == 176 &&
        offsetof(struct kcap_state, ev_m_gen) == 184,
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

/* Marks domain slot DS_RUNNABLE with given RIP/RDI/RSP under sched_lock and kicks APs. */
static void w3_kick_runnable(unsigned slot, u64 rip, u64 rdi, u64 rsp) {
  u64 srf = spin_lock_irqsave(&sched_lock);
  u64 *ctx = (u64 *)(st + ST_DOM(slot) + D_CTX);
  ctx[F_RIP] = rip;
  if (rsp) {
    ctx[F_RDI] = rdi;
    ctx[F_RSP] = rsp;
  }
  __atomic_store_n((u32 *)(st + ST_DOM(slot) + D_STATE), DS_RUNNABLE, __ATOMIC_SEQ_CST);
  spin_unlock_irqrestore(&sched_lock, srf);
  for (unsigned k = 1; k < ncpu; ++k)
    kick_cpu(k);
}

/* Waits until domain slot is reaped, calling test_fail(tag, code) on timeout. */
static void w3_wait_reap(unsigned slot, u64 t0, u64 lim, const char *tag, i64 code) {
  while (doms[slot].used) {
    if (!capstone_reaper_step())
      __asm__ volatile("sti; pause; cli" ::: "memory");
    if (rdtsc() - t0 > lim)
      test_fail(tag, code);
  }
}

static void w3_run_r3_ks_stub(unsigned slot, struct r3_ks_bench_ctl *ctl) {
  u64 code_va = U_HEAP + 0x20000ull, ctl_va = U_HEAP, buf_va = U_HEAP + PG;
  u64 code_len = (u64)(r3_ks_bench_end - r3_ks_bench_start);
  if (code_len == 0 || code_len > PG)
    test_fail("b4_r3_codelen", (i64)code_len);
  if (dom_map_fresh(slot, code_va, 2) != 0 || dom_map_fresh(slot, ctl_va, 1) != 0 ||
      dom_map_fresh(slot, buf_va, 1) != 0)
    test_fail("b4_r3_map_code", -1);
  i64 pa_code = upt_lookup(dom_pt(slot), PG, (i64)code_va, 0);
  i64 pa_ctl = upt_lookup(dom_pt(slot), PG, (i64)ctl_va, 1);
  if (pa_code < 0 || pa_ctl < 0)
    test_fail("b4_r3_pa", -1);
  memcpy(pa_ptr((u64)pa_code), r3_ks_bench_start, (size_t)code_len);
  ctl->buf_va = buf_va;
  ctl->sum_cycles = 0;
  ctl->fail_code = 99;
  ctl->iters_done = 0;
  memcpy(pa_ptr((u64)pa_ctl), ctl, sizeof *ctl);
  w3_kick_runnable(slot, code_va, ctl_va, U_STACK_TOP);
  u64 t0 = rdtsc(), lim = 5000ull * tsc_khz;
  while (__atomic_load_n((u32 *)(st + ST_DOM(slot) + D_STATE), __ATOMIC_ACQUIRE) != DS_DYING) {
    if (rdtsc() - t0 > lim)
      test_fail("b4_r3_timeout", (i64)ctl->mode);
    __asm__ volatile("sti; pause; cli" ::: "memory");
  }
  memcpy(ctl, pa_ptr((u64)pa_ctl), sizeof *ctl);
  w3_wait_reap(slot, t0, lim, "b4_r3_reap_timeout", (i64)ctl->mode);
  if (ctl->fail_code != 0 || ctl->iters_done != ctl->iters || ctl->sum_cycles == 0)
    test_fail("b4_r3_exec", (i64)ctl->fail_code);
}

static i64 w3_rpc_env(unsigned src_s, u64 ep_cap, u32 expect_src, u16 op, u64 cap32_h, const u8 *pl,
                      u16 plen, u64 op_id, u64 *out_pva, u32 *out_err, u64 *out_outcome,
                      u64 *out_stage, u64 timeout_ms) {
  if (out_pva)
    *out_pva = 0;
  if (out_err)
    *out_err = 0xffffu;
  if (out_outcome)
    *out_outcome = 0xffffu;
  if (out_stage)
    *out_stage = 0xffffu;
  u64 tx_va = U_HEAP + 102ull * PG, tok = 0;
  (void)sys_mem_cap(src_s, SYS_MEM_UNMAP, tx_va, 1);
  if (sys_mem_cap(src_s, SYS_MEM_ALLOC_PAGES, tx_va, 1) != 1)
    return -1;
  static u8 pg[4096];
  i64 msg = kt_w3_pack_env(pg, sizeof pg, (const u8 *)doms, sizeof doms, (i64)src_s, (i64)op,
                           (i64)cap32_h, pl, pl ? (i64)plen : 0, (i64)plen, (i64)op_id);
  if (msg < 0 || !dom_copy_to_user(src_s, tx_va, pg, sizeof pg)) {
    (void)sys_mem_cap(src_s, SYS_MEM_UNMAP, tx_va, 1);
    return -2;
  }
  i64 sr = w1_call_send(src_s, ep_cap, (u64)msg, tx_va, 0, &tok);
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
    u32 sdom = (u32)(rdx >> 32);
    if (rtok == tok && (sdom == expect_src || sdom == DOM_KERNEL)) {
      if (out_err)
        *out_err = (u32)((rep >> 16) & 0xffffu);
      if (pva) {
        struct cap_ipc_env renv;
        if (dom_copy_from_user(src_s, &renv, pva, sizeof renv)) {
          if (out_outcome)
            *out_outcome = renv.arg0;
          if (out_stage)
            *out_stage = renv.arg1;
        }
      } else {
        if (out_outcome)
          *out_outcome = (rep >> 33) & 0xfu;
        if (out_stage)
          *out_stage = 0;
      }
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

static void w3_boot_core_svcs(unsigned *out_init, int *out_blk, int *out_nic, int *out_files,
                              unsigned *out_disp) {
  unsigned init_s = w1_spawn_parked(DOM_INIT, -1);
  if (spawn_from_snapshot(DOM_BLK_DRV, (int)init_s) < 0)
    test_fail("w3_blk_spawn", -1);
  if (g_wave3_mode && spawn_from_snapshot(DOM_NIC_DRV, (int)init_s) < 0)
    test_fail("w3_nic_spawn", -1);
  test_start_smp_timer();
  int blk_s = test_wait_svc_ready(DOM_BLK_DRV, 3000), nic_s = -1;
  if (blk_s < 0)
    test_fail("w3_blk_rdy", -1);
  if (g_wave3_mode && (nic_s = test_wait_svc_ready(DOM_NIC_DRV, 3000)) < 0)
    test_fail("w3_nic_rdy", -1);
  if (spawn_from_snapshot(DOM_FILES, (int)init_s) < 0)
    test_fail("w3_files_spawn", -1);
  int files_s = test_wait_svc_ready(DOM_FILES, 3000);
  if (files_s < 0)
    test_fail("w3_files_rdy", -1);
  unsigned disp_s = w1_spawn_parked(DOM_DISPLAY, (int)init_s);
  __atomic_store_n(&doms[disp_s].svc_ready, 1u, __ATOMIC_SEQ_CST);
  doms[disp_s].ready_ver = 1ull;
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

static u64 w3_mint_consent_for_obj(unsigned disp_s, unsigned ap_s, u32 want_idx, u64 *out_oid,
                                   u32 *out_meta_ep) {
  u8 preq[8], npl[96];
  p64(preq, 0, 2ull);
  u64 pva = 0, meta[10], h = 0, d_va = U_HEAP + 104ull * PG;
  u32 err = 0;
  if (w3_rpc_env(disp_s, CAP_EP_FILES, DOM_FILES, OP_FS_PICKER_LIST, 0, preq, 8, 8001ull + want_idx,
                 &pva, &err, 0, 0, 2000) < 0 ||
      err != CAP_ERR_OK || !pva)
    test_fail("w3_picker_list", (i64)err);
  static u8 pbuf[4096];
  if (!dom_copy_from_user(disp_s, pbuf, pva, sizeof pbuf))
    test_fail("w3_picker_cp", -1);
  (void)sys_mem_cap(disp_s, SYS_MEM_UNMAP, pva, 1);
  if (kt_w3_mint_prep(0, 0, 0, (const u8 *)doms, sizeof doms, (i64)ap_s, (i64)want_idx, pbuf,
                      sizeof pbuf, (u8 *)meta, sizeof meta) < 0)
    test_fail("w3_picker_idx", (i64)meta[0]);
  if (out_oid)
    *out_oid = meta[1];
  if (out_meta_ep)
    *out_meta_ep = (u32)meta[3];
  meta[8] = (clock_ns() / 1000000ull) + 4000ull;
  meta[9] = g_ev_m_gen;
  (void)sys_mem_cap(disp_s, SYS_MEM_UNMAP, d_va, 1);
  struct egress_snapshot eg;
  struct consent_ticket_req treq;
  if (sys_mem_cap(disp_s, SYS_MEM_ALLOC_PAGES, d_va, 1) != 1 ||
      sys_cap32_op(disp_s, CAP32_OP_SNAPSHOT_EGRESS, d_va, 0) != 0 ||
      !dom_copy_from_user(disp_s, &eg, d_va, sizeof eg))
    test_fail("w3_snap_eg", -1);
  (void)kt_w3_mint_prep(1, (u8 *)&treq, sizeof treq, (const u8 *)doms, sizeof doms, (i64)ap_s, 0,
                        (const u8 *)&eg, sizeof eg, (u8 *)meta, sizeof meta);
  if (!dom_copy_to_user(disp_s, d_va, &treq, sizeof treq))
    test_fail("w3_treq_cp", -1);
  i64 tid = sys_cap32_op(disp_s, CAP32_OP_TICKET_CREATE, d_va, 0);
  (void)sys_mem_cap(disp_s, SYS_MEM_UNMAP, d_va, 1);
  if (tid <= 0)
    test_fail("w3_ticket_create", tid);
  (void)kt_w3_mint_prep(2, npl, sizeof npl, (const u8 *)doms, sizeof doms, (i64)ap_s, tid,
                        (const u8 *)&eg, sizeof eg, (u8 *)meta, sizeof meta);
  if (w3_rpc_env(disp_s, CAP_EP_FILES, DOM_FILES, OP_UI_CONSENT_TICKET_NOTIFY, 0, npl, 96,
                 8010ull + want_idx, &pva, &err, 0, 0, 2000) < 0 ||
      err != CAP_ERR_OK || !pva || !dom_copy_from_user(disp_s, &h, pva + 72, 8))
    test_fail("w3_notify_mint", (i64)err);
  (void)sys_mem_cap(disp_s, SYS_MEM_UNMAP, pva, 1);
  if (h == 0)
    test_fail("w3_h_zero", 0);
  return h;
}

/* Executes ACT_CAP_LOCK_OP (act == 8) sub-ops requiring kernel spinlocks/syscalls/hardware traps.
 */
static void w3_exec_cap_lock_op(struct w3_ctx *c) {
  switch (c->a[0]) {
  case 0: {
    i64 z = os_net_zone_v4(10, 42, 0, 1);
    c->res[0] = z;
    c->res[1] = os_net_zone_ok(z, 2, 1, 0);
    c->res[2] = os_net_zone_ok(z, 2, 0, 0);
    break;
  }
  case 1:
    c->res[0] = sys_cap32_op((unsigned)c->a[1], c->a[2], c->a[3], c->a[4]);
    break;
  case 2: {
    u64 prf = spin_lock_irqsave(&permit_lock);
    g_consent_bind[c->a[1]].obj_meta_epoch += 1u;
    spin_unlock_irqrestore(&permit_lock, prf);
    break;
  }
  case 3: {
    u64 prf = spin_lock_irqsave(&permit_lock);
    obj_revoke_all(objs, OBJS_LEN, OBJ_SPAWN);
    spin_unlock_irqrestore(&permit_lock, prf);
    break;
  }
  case 4: {
    u64 prf = spin_lock_irqsave(&permit_lock);
    cap_mint(caps_of((unsigned)c->r[2]), CAPS_DOM, objs, OBJS_LEN,
             (i64)(CAP_SPAWN | ((u64)OBJ_SPAWN << 32)), AOS_R_USE);
    obj_revoke_all(objs, OBJS_LEN, OBJ_NETBROKER);
    c->res[0] =
        cap_check(caps_of((unsigned)c->r[2]), CAPS_DOM, objs, OBJS_LEN, CAP_SPAWN, AOS_R_USE);
    cap_mint(caps_of((unsigned)c->r[7]), CAPS_DOM, objs, OBJS_LEN,
             (i64)(CAP_EP_NETBROKER | ((u64)OBJ_NETBROKER << 32)), AOS_R_SEND);
    spin_unlock_irqrestore(&permit_lock, prf);
    break;
  }
  case 5: {
    u64 prf = spin_lock_irqsave(&permit_lock);
    if (c->a[1] == 0) {
      c->res[0] = (i64)g_space_epoch[2];
      g_space_epoch[2] += 2ull;
    } else {
      g_space_epoch[2] = c->a[2];
    }
    spin_unlock_irqrestore(&permit_lock, prf);
    break;
  }
  case 6:
    if (c->a[4] != 2) {
      u64 srf = spin_lock_irqsave(&sched_lock);
      if (c->a[5] == 1) {
        cut1_end_locked((unsigned)c->a[1], END_FAULT, -1);
        cut1_end_locked((unsigned)c->a[2], END_KILLED, -1);
        cut1_end_locked((unsigned)c->a[3], END_KILLED, -1);
      } else {
        cut1_end_locked((unsigned)c->a[1], (int)c->a[2], (int)c->a[3]);
      }
      spin_unlock_irqrestore(&sched_lock, srf);
    }
    if (c->a[4] != 0)
      while (capstone_reaper_step()) {
      }
    break;
  case 7: {
    u64 rf = spin_lock_irqsave(&frame_lock);
    if (ipc_ring_push32(doms[c->a[1]].ring32, 528, c->buf, 32) == 0)
      cap_wake_slot_under_framelock((unsigned)c->a[1]);
    spin_unlock_irqrestore(&frame_lock, rf);
    if (c->a[2]) {
      u64 tw = rdtsc();
      while (rdtsc() - tw < 30ull * tsc_khz)
        __asm__ volatile("sti; pause; cli" ::: "memory");
    }
    break;
  }
  case 8:
    c->res[0] = spawn_from_snapshot((u32)c->a[1], (int)c->a[2]) < 0
                    ? -99
                    : test_wait_svc_ready((u32)c->a[1], 3000);
    break;
  case 9:
    c->res[0] = sys_dma_cap((unsigned)c->a[1], CAP_DMA, U_DMA);
    c->res[1] = sys_dma_cap((unsigned)c->a[2], CAP_DMA, U_DMA);
    c->res[2] = cap_grant(caps_of((unsigned)c->a[2]), CAPS_DOM, objs, OBJS_LEN,
                          (i64)(CAP_DMA | (20ull << 32)), AOS_R_USE);
    break;
  case 10:
    c->res[0] = netbroker_sys_net_idx((unsigned)c->a[1], c->a[2], NET_OP_TX_IDX, 1ull << 8);
    c->res[1] = netbroker_sys_net_idx((unsigned)c->a[1], c->a[2], NET_OP_RX_IDX, 1ull << 8);
    c->res[2] = capstone_net_irq_gate((unsigned)c->a[1], c->a[2], 0);
    break;
  case 11:
    c->res[0] = (i64)test_count_free_pool();
    c->res[1] = (i64)test_count_free_shared_tickets();
    break;
  case 12:
    c->res[0] = dom_is_live_slot((unsigned)c->a[1]);
    c->res[1] = dom_is_live_slot((unsigned)c->a[2]);
    break;
  case 13: {
    unsigned files_s = (unsigned)c->a[2];
    struct cap32_mint_req mreq;
    u64 m_va = U_HEAP + 107ull * PG, prf = spin_lock_irqsave(&permit_lock);
    i64 bad_tid = kt_w3_badport_prep((u8 *)g_consent_tickets, sizeof g_consent_tickets, (u8 *)&mreq,
                                     sizeof mreq, (const u8 *)doms, sizeof doms, (u8 *)&kcs,
                                     sizeof kcs, (i64)c->a[1], (i64)files_s, (i64)c->a[3],
                                     (i64)(clock_ns() / 1000000ull));
    spin_unlock_irqrestore(&permit_lock, prf);
    (void)sys_mem_cap(files_s, SYS_MEM_UNMAP, m_va, 1);
    if (bad_tid == 0 || sys_mem_cap(files_s, SYS_MEM_ALLOC_PAGES, m_va, 1) != 1 ||
        !dom_copy_to_user(files_s, m_va, &mreq, sizeof mreq))
      test_fail("neg7d_mint_alloc", -1);
    c->res[0] = sys_cap32_op(files_s, CAP32_OP_MINT, m_va, 0);
    (void)sys_mem_cap(files_s, SYS_MEM_UNMAP, m_va, 1);
    prf = spin_lock_irqsave(&permit_lock);
    (void)kt_w3_badport_prep((u8 *)g_consent_tickets, sizeof g_consent_tickets, 0, 0, 0, 0, 0, 0,
                             bad_tid, 0, 0, -1);
    spin_unlock_irqrestore(&permit_lock, prf);
    break;
  }
  case 14: {
    unsigned ap1_s = (unsigned)c->a[1];
    __atomic_store_n(&g_b3_pf_start_ns, 0ull, __ATOMIC_RELEASE);
    __atomic_store_n(&g_b3_pf_watch_slot, (int)ap1_s, __ATOMIC_RELEASE);
    w3_kick_runnable(ap1_s, 0x401f0000ull, 0, 0);
    u64 wait_t0 = rdtsc(), wait_lim = 2000ull * tsc_khz, t0_ns = 0;
    while (!(t0_ns = __atomic_load_n(&g_b3_pf_start_ns, __ATOMIC_ACQUIRE))) {
      (void)capstone_reaper_step();
      if (rdtsc() - wait_t0 > wait_lim)
        test_fail("bench_b3_pf_timeout", -1);
      __asm__ volatile("sti; pause; cli" ::: "memory");
    }
    u64 pf_vec = doms[ap1_s].fvec;
    w3_wait_reap(ap1_s, wait_t0, wait_lim, "bench_b3_reap_timeout", -1);
    __atomic_store_n(&g_b3_pf_watch_slot, -1, __ATOMIC_RELEASE);
    c->res[0] = (i64)t0_ns;
    c->res[1] = (i64)pf_vec;
    break;
  }
  case 15:
    if (c->a[1] == 0) {
      const struct boot_info_cap *bi = (const struct boot_info_cap *)(uintptr_t)G_BOOT_INFO;
      if (!(bi->flags & G_BOOT_INFO_FLAG_TPM)) {
        c->res[0] = -1;
        break;
      }
      test_start_smp_timer();
      unsigned init_s = w1_spawn_parked(DOM_INIT, -1);
      unsigned blk_s = w1_spawn_parked(DOM_BLK_DRV, (int)init_s);
      __atomic_store_n(&doms[blk_s].svc_ready, 1u, __ATOMIC_SEQ_CST);
      doms[blk_s].ready_ver = 1ull;
      c->res[0] = init_s;
      c->res[1] = w1_spawn_parked(DOM_FILES, (int)init_s);
      c->res[2] = (i64)g_tpm_effective_svn;
    } else if (c->a[1] == 1) {
      u64 rdx = 0;
      c->res[0] = kkeystore_syscall(ST_ND, (u32)c->a[2], doms[c->a[3]].dom_gen, c->a[4], c->a[5], 0,
                                    0, (u64)c->buf, c->a[6], &rdx);
      c->res[1] = (i64)rdx;
    } else if (c->a[1] == 2) {
      struct r3_ks_bench_ctl *ctl = (struct r3_ks_bench_ctl *)c->buf;
      w3_run_r3_ks_stub((unsigned)c->a[2], ctl);
      c->res[0] = (i64)ctl->sum_cycles;
    } else {
      c->res[0] = (i64)clock_ns();
    }
    break;
  }
}

/* Executes ACT_NB_TEST_OP (act == 9) NetBroker test-hook sub-ops. */
static void w3_exec_nb_test_op(struct w3_ctx *c) {
  u64 sub = c->a[0], otok = 0;
  if (sub == 0) {
    c->res[0] = (i64)nb_test_grant_live_conns((unsigned)c->a[1]);
    c->res[1] = (i64)nb_test_in_flight();
    c->res[2] = (i64)nb_test_free_pool_slots();
  } else if (sub == 1)
    nb_test_saturate_inflight((int)c->a[1]);
  else if (sub == 2)
    c->res[0] = nb_test_stale_tx_release_check();
  else if (sub == 3)
    (void)nb_test_set_grant_conns((unsigned)c->a[1], (unsigned)c->a[2]);
  else if (sub == 4)
    nb_test_saturate_pool((int)c->a[1]);
  else if (sub == 5)
    c->res[0] = (i64)nb_test_set_wire_op_id(c->a[1]);
  else if (sub == 6) {
    (void)sys_mem_cap((unsigned)c->a[2], SYS_MEM_UNMAP, c->a[4], 1);
    if (sys_mem_cap((unsigned)c->a[2], SYS_MEM_ALLOC_PAGES, c->a[4], 1) != 1)
      test_fail("neg7d_forged_alloc", (i64)c->a[5]);
    c->res[0] = nb_test_forged_files_inject((unsigned)c->a[1], (unsigned)c->a[2], c->a[3], c->a[4],
                                            (int)c->a[5], &otok);
    (void)sys_mem_cap((unsigned)c->a[2], SYS_MEM_UNMAP, c->a[4], 1);
    c->res[1] = (i64)otok;
  } else if (sub == 7) {
    c->res[0] = nb_test_rx_forged_dst_inject((unsigned)c->a[1], (int)c->a[2], &otok);
    c->res[1] = (i64)otok;
  } else if (sub == 8) {
    c->res[0] = nb_test_teardown_vs_idx_race(c->a[1]);
    c->res[1] = nb_test_late_rx_reuse_check();
    c->res[2] = nb_test_kernel_ticket_handoff_check();
    c->res[3] = nb_test_deferred_reply_expired_check((unsigned)c->a[2]);
    c->res[4] = nb_test_kernel_reserve_drain_check((unsigned)c->a[2]);
  } else if (sub == 9)
    c->res[0] = nb_test_r14_fetch_expire_check((unsigned)c->a[1]);
  else if (sub == 10)
    c->res[0] = nb_test_delayed_respawn_check(c->a[1], (unsigned)c->a[2]);
  else if (sub == 11) {
    u32 d = 0, ir = 0, gc = 0;
    nb_test_tx_hold_state(&d, &ir, &gc);
    c->res[0] = d;
    c->res[1] = ir;
    c->res[2] = gc;
    c->res[3] = nb_test_draining_timer_wake_check();
  } else if (sub == 12)
    c->res[0] = nb_test_force_vnet_reset_drain();
  else if (sub == 13)
    c->res[0] = (i64)nb_test_net_idx_calls();
  else if (sub == 14)
    nb_test_set_grant_concurrency((u32)c->a[1], (u32)c->a[2]);
  else if (sub == 15)
    c->res[0] = nb_test_slot_state_machine_check(c->a[1]);
  else if (sub == 16) {
    int nl = 1, nt = 0;
    u64 nc = 0;
    nb_test_nic_state(&nl, &nt, &nc);
    c->res[0] = nl;
    c->res[1] = nt;
    c->res[2] = (i64)nc;
    c->res[3] = nb_test_gated_reset_closed_nic_check();
    c->res[4] = nb_test_rx_used_len_overflow_check();
  }
}

/* Receives one reply on domain s, copies u16 rlen from pva+72, and unmaps pva. */
static int w3_recv_rlen(unsigned s, u64 *rtok, u32 *err, u16 *rl) {
  u64 rdx = 0, rpva = 0;
  i64 rmsg = w1_call_recv(s, &rdx, &rpva, rtok);
  if (rmsg < 0)
    return 0;
  *err = (u32)((rmsg >> 16) & 0xffffu);
  *rl = 0;
  if (rpva) {
    (void)dom_copy_from_user(s, rl, rpva + 72, 2);
    (void)sys_mem_cap(s, SYS_MEM_UNMAP, rpva, 1);
  }
  return 1;
}

/* Executes ACT_IPC_SEND_RECV (act == 7) send/recv/poll/8-way-burst helpers. */
static void w3_exec_ipc_op(struct w3_ctx *c) {
  u64 sub = c->a[0];
  if (sub == 0) {
    u64 tok = 0;
    c->res[0] = w1_call_send((unsigned)c->a[1], c->a[2], c->a[3], c->a[4], c->a[5], &tok);
    c->res[1] = (i64)tok;
  } else if (sub == 1) {
    u64 rdx = 0, pva = 0, rtok = 0;
    c->res[0] = w1_call_recv((unsigned)c->a[1], &rdx, &pva, &rtok);
    c->res[1] = (i64)pva;
    c->res[2] = (i64)rtok;
    c->res[3] = (i64)rdx;
    if (pva && c->a[2] == 1) {
      if (!dom_copy_from_user((unsigned)c->a[1], c->env0, pva, 72))
        c->env0[0] = 0;
      (void)sys_mem_cap((unsigned)c->a[1], SYS_MEM_UNMAP, pva, 1);
    } else if (pva && c->a[2] == 2) {
      (void)sys_mem_cap((unsigned)c->a[1], SYS_MEM_UNMAP, pva, 1);
    }
  } else if (sub == 2) {
    int saw = 0, got = 0;
    u32 err = 0;
    u16 rlen = 0;
    u64 t0 = rdtsc(), lim = c->a[3] * tsc_khz, rtok = 0;
    while (rdtsc() - t0 < lim) {
      (void)netbroker_step();
      if (c->a[4] && nb_test_grant_live_conns(1) == 1u)
        saw = 1;
      if (w3_recv_rlen((unsigned)c->a[1], &rtok, &err, &rlen) && rtok == c->a[2]) {
        got = 1;
        break;
      }
      __asm__ volatile("sti; pause; cli" ::: "memory");
    }
    c->res[0] = got;
    c->res[1] = err;
    c->res[2] = rlen;
    c->res[3] = saw;
  } else if (sub == 3) {
    int done[8] = {0};
    unsigned comp = 0;
    i64 bad = 0;
    u64 t0 = rdtsc(), lim = 4000ull * tsc_khz, rtok = 0;
    while (comp < 8u && rdtsc() - t0 < lim) {
      (void)netbroker_step();
      for (unsigned di = 0; di < 2u; ++di) {
        unsigned rs = (unsigned)(di == 0 ? c->a[1] : c->a[2]);
        u32 rerr = 0;
        u16 rl = 0;
        if (!w3_recv_rlen(rs, &rtok, &rerr, &rl))
          continue;
        for (unsigned k = 0; k < 8u; ++k) {
          if (!done[k] && c->arr[8 + k] == rs && c->arr[k] == rtok) {
            if ((rerr != CAP_ERR_OK || rl != 48u) && !bad)
              bad = (i64)((k << 16) | rerr);
            done[k] = 1;
            comp++;
            break;
          }
        }
      }
      __asm__ volatile("sti; pause; cli" ::: "memory");
    }
    c->res[0] = comp;
    c->res[1] = bad;
  }
}

/* Unified FSM runner for all 10 Wave-3 test & benchmark modes. */
_Noreturn void capstone_run_w3_test(u64 mode) {
  if (mode != 154 && mode != 161 && mode != 162 && mode != 177 && mode != 178 && mode != 179 &&
      mode != 184 && mode != 191 && mode != 192 && mode != 2107)
    test_fail("unknown_w3_mode", (i64)mode);
  static struct w3_ctx c;
  memset(&c, 0, sizeof c);
  c.r[1] = mode;
  int part_b = (mode == 177 || mode == 184 || mode == 191);
  for (;;) {
    i64 act =
        part_b
            ? kt_w3_step_b((u8 *)&c, sizeof c, (u8 *)doms, sizeof doms, g_cap32_tbl,
                           sizeof g_cap32_tbl, (const u8 *)g_consent_bind, sizeof g_consent_bind,
                           (const u8 *)g_tickets, sizeof g_tickets, (const u8 *)&kcs, sizeof kcs)
            : kt_w3_step_a((u8 *)&c, sizeof c, (u8 *)doms, sizeof doms, g_cap32_tbl,
                           sizeof g_cap32_tbl, (const u8 *)g_consent_bind, sizeof g_consent_bind);
    if (act == 10)
      continue;
    if (act == 0) {
      test_stop_smp_timer();
      if (mode == 192 || mode == 2107) {
        print("CAP_TSC_SKEW max_us=");
        num(g_max_vcpu_tsc_skew_us);
        kv("rtt_us", g_max_vcpu_tsc_rtt_us);
        if (mode == 192) {
          print("\nCAP_B3_GUEST pf_vec=");
          num(c.r[11]);
          kv("recovery_us", c.r[14] / 1000ull);
          kv("recovery_ns", c.r[14]);
          kv("g1", c.r[9]);
          kv("g2", c.r[12]);
          print("\n");
        } else {
          print("\nCAP_B4_RING3_CYCLES ctr_read=");
          num(c.r[13]);
          print(" seal_4k=");
          num(c.r[12]);
          print("\nCAPSTONE_V21_TEST PASS cap_b4_ring3_bench\n");
        }
      } else {
        print((const char *)c.banner);
      }
      poweroff(0);
    }
    if (act == 1)
      test_fail((const char *)c.tag, c.res[0]);
    if (act == 2) {
      unsigned is = 0, ds = 0;
      int bs = -1, ns = -1, fs = -1;
      w3_boot_core_svcs(&is, &bs, &ns, &fs, &ds);
      c.r[2] = is;
      c.r[3] = (u64)bs;
      c.r[4] = (u64)ns;
      c.r[5] = (u64)fs;
      c.r[6] = ds;
    } else if (act == 3) {
      c.res[0] = (i64)w1_spawn_parked((u32)c.a[0], (int)c.a[1]);
    } else if (act == 4) {
      c.res[0] =
          (i64)w3_mint_consent_for_obj((unsigned)c.a[0], (unsigned)c.a[1], (u32)c.a[2], 0, 0);
    } else if (act == 5) {
      u64 pva = 0, outc = 0, stg = 0;
      u32 err = 0, cm = (u32)(c.a[5] >> 16);
      u16 plen = (u16)(c.a[5] & 0xffffu);
      c.res[0] = w3_rpc_env((unsigned)c.a[0], c.a[1], (u32)c.a[2], (u16)c.a[3], c.a[4],
                            plen ? c.buf : 0, plen, c.a[6], &pva, &err, &outc, &stg, c.a[7]);
      c.res[1] = err;
      c.res[2] = (i64)outc;
      c.res[3] = (i64)stg;
      c.res[4] = (i64)pva;
      if (cm == 3) {
        u16 rl = 0;
        if (pva) {
          (void)dom_copy_from_user((unsigned)c.a[0], &rl, pva + 72, 2);
          (void)sys_mem_cap((unsigned)c.a[0], SYS_MEM_UNMAP, pva, 1);
        }
        c.res[4] = rl;
      } else if (pva) {
        if (cm == 1 && !dom_copy_from_user((unsigned)c.a[0], c.env0, pva, 72))
          test_fail("neg5c_live_cp", -1);
        else if (cm == 2 && !dom_copy_from_user((unsigned)c.a[0], c.env1, pva, 72))
          test_fail("neg5c_bad_cp", -1);
        else if (cm == 4 && !dom_copy_from_user((unsigned)c.a[0], c.buf, pva + 72, 32))
          test_fail("neg9_rb_cp", -1);
        (void)sys_mem_cap((unsigned)c.a[0], SYS_MEM_UNMAP, pva, 1);
      }
    } else if (act == 6) {
      if (c.a[4] == 2) {
        c.res[0] = upt_lookup(dom_pt((unsigned)c.a[0]), PG, (i64)c.a[2], 0);
      } else if (c.a[4] == 3) {
        for (u64 k = 0; k < c.a[3]; ++k)
          (void)sys_mem_cap((unsigned)c.a[0], SYS_MEM_UNMAP, c.arr[k], 1);
      } else {
        c.res[0] = sys_mem_cap((unsigned)c.a[0], c.a[1], c.a[2], c.a[3]);
        if (c.a[4] == 1 && c.res[0] == 1) {
          static u8 pg[4096];
          memset(pg, 0, sizeof pg);
          memcpy(pg, c.buf, c.a[5]);
          if (!dom_copy_to_user((unsigned)c.a[0], c.a[2], pg, sizeof pg))
            c.res[0] = -99;
        }
      }
    } else if (act == 7) {
      w3_exec_ipc_op(&c);
    } else if (act == 8) {
      w3_exec_cap_lock_op(&c);
    } else if (act == 9) {
      w3_exec_nb_test_op(&c);
    }
  }
}
