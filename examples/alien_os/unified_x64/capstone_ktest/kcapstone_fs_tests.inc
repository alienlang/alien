/* AlienOS Capstone ring-3 AlienFS live KVM tests (included by kcapstone.c ONLY under #ifdef
 * CAPSTONE_W1_TESTS so release unified.elf carries zero test symbols). All 13 modes (193..200,
 * 208..212, V1 and V2.1), Section 2.2 authority suites, SMP Cut-1 handshakes, wait loops and output
 * banners are the script tables of capstone_kt_afs_{drv,ops,v21,auth,smp}.aln, run by MIR-verified
 * Typed Alien-S (capstone_kt_run_s.als). The pure plans, snapshot copies, frame building and
 * checks an executor needs live in kcapstone_w3fs_leaves.aln, which leaves this file the compact
 * C effect executor and its spinlock/atomic/HW primitives. */

static u8 g_afs_rep[4096];

/* BEGIN w3fs layout lock: AlienFS half. */
KT_F(kt_afs_kb, mo, 880, 32); KT_F(kt_afs_kb, next_tok, 944, 8); KT_F(kt_afs_kb, now_ns, 952, 8);
KT_F(kt_afs_kb, blk_gen, 960, 8); KT_F(kt_afs_kb, slots_packed, 968, 8);
KT_F(kt_afs_kb, fence_cut1, 976, 8); KT_F(kt_afs_kb, meta, 1200, 96);
KT_F(kt_afs_kb, resv, 1296, 184); KT_F(kt_afs_kb, sp, 1480, 40); KT_F(kt_afs_kb, slot_ep, 1520, 512);
_Static_assert(sizeof(struct kt_afs_kb) == 2032 && AFS_SP_LEN == 36 &&
                   sizeof g_space_mut_owner_gen == 32 && sizeof g_ticket_slot_ep == 512 &&
                   ST_CPU(0) == 4096 && ST_CPU(1) - ST_CPU(0) == 256 && P_CUR == 0 &&
                   DS_RUNNABLE == 1 && DS_RUNNING == 2 && DOM_FILES == 3u && DOM_BLK_DRV == 40u &&
                   BLK_OP_READ == 0 && BLK_OP_WRITE == 1 && sizeof(((struct dom *)0)->ring32) == 528,
               "kt_w3fs drift");
/* END w3fs layout lock */

/* Strict prov_lock(1) -> frame_lock(2) -> permit_lock(4) -> sched_lock(8) transition. */
static void afs_locks(u8 *h, u64 lf[3], u8 w) {
  static volatile u32 *const lks[3] = {&frame_lock, &permit_lock, &sched_lock};
  i64 p = kt_w3fs_lock_plan(*h, w);
  u8 drop = (u8)p, add = (u8)(p >> 8);
  for (int i = 2; i >= 0; --i)
    if (drop & (2u << i))
      spin_unlock_irqrestore(lks[i], lf[i]);
  if (drop & 1)
    spin_unlock(&prov_lock);
  if (add & 1)
    spin_lock(&prov_lock);
  for (int i = 0; i < 3; ++i)
    if (add & (2u << i))
      lf[i] = spin_lock_irqsave(lks[i]);
  *h = w;
}

static void afs_fault(u64 fk, u64 fv, int on) {
  u64 d[3];
  KT_SZ(d, 24);
  kt_w3fs_fault_plan(KT_SL(d), (i64)fk, (i64)fv, on);
  if (d[0] == 1) {
    g_test_files_cut_flush = d[1];
    g_test_files_cut_mask = d[2];
  } else if (d[0] == 2)
    g_test_hst[d[1]] = d[2];
  else if (d[0])
    *(d[0] == 5 ? &g_test_afs_bump_writer : &g_test_afs_expire_after_end) = (int)d[1];
}

/* Section 2.2 locked kernel authority effect executor (ops 18..21). */
static void afs_exec_auth_op(i64 kind, u64 *a, u8 *pl, struct kt_afs_kb *kb, const i64 sl[5]) {
  u64 d[8];
  KT_SZ(d, 64);
  unsigned fsl = (unsigned)sl[3], bs = (unsigned)sl[4];
  i64 rc = 0;
  if (kind == 18) {
    rc = a[1] == 0   ? afs_plan_locked(fsl, (u32)a[2], &kb->plan)
         : a[1] == 1 ? afs_begin_locked(fsl, (u32)a[2], a[3])
         : a[1] == 2 ? afs_end_locked(fsl, (u32)a[2], a[3])
         : a[1] == 3 ? afs_recover_locked(fsl, (u32)a[2])
         : a[1] == 4 ? afs_ready_commit_locked(fsl, g_afs_store_gen, g_afs_root3)
                     : (afs_fence_latch_locked(a[2]), 0);
  } else if (kind == 19) {
    kt_w3fs_auth_ticket(KT_SL(d), a, 128, (i64)g_afs_recover_id);
    if (a[1] == 0) {
      if (a[5] && afs_request_gate_locked(fsl, &doms[bs], (u16)a[3], a[4], 1, 1, 1) != 0)
        rc = -1;
      else
        afs_ticket_admit_locked(&g_tickets[a[2]], a[6] ? (unsigned)sl[0] : fsl,
                                &doms[a[6] ? fsl : bs], a[6] ? kb->pg_pa : 0, a[4], (u16)a[3]);
    } else if (a[1] == 1) {
      u64 tok = 0, resv = 0, ss = spin_lock_irqsave(&sched_lock);
      int rl = 0;
      rc = capstone_afs_dev_submit_locked(a[2], a[3], a[4], a[5], &tok, &resv, &rl);
      spin_unlock_irqrestore(&sched_lock, ss);
      a[10] = (u64)rl;
      if ((i64)a[6] >= -1) {
        if (rl)
          afs_resv_lost_locked(1);
        if (rc == 0 && (i64)a[6] >= 0)
          capstone_afs_dev_complete_locked(tok, resv, a[3], a[2], (int)a[6], 1);
      }
    } else if (a[1] == 2) {
      struct reply_ticket *t = &g_tickets[d[0]];
      capstone_afs_dev_complete_locked(t->reply_tok, d[1], d[2], t->dst_dom_gen, (int)a[3],
                                       (int)a[4]);
    } else if (a[1] == 3) {
      rc = afs_reply_gate_locked((unsigned)d[2], (int)d[1], &doms[d[1]],
                                 (i64)d[0] < 0 ? &kb->t_loc : &g_tickets[(i64)d[0]], a[3], a[4],
                                 d[3] ? (u64)(uintptr_t)pl : 0, &kb->fo);
    } else
      rc = a[1] == 4 ? afs_kernel_reply_gate_locked(fsl, a[2])
                     : afs_request_gate_locked(fsl, &doms[bs], (u16)a[2], 0, 0, 0, 0);
  } else if (kind == 20) {
    if (a[1] == 0) {
      int fti = (int)(i64)a[3];
      a[8] = afs_recv_gate_prov_framelocked((unsigned)a[2], kb->desc, &fti);
      a[9] = (u64)(i64)fti;
      return;
    }
    rc = afs_client_admit_locked(&doms[a[2]], a[3], (int)a[4]);
  } else if (kind == 21) {
    if (a[1] == 0)
      nb_test_set_tx_owner_locked(0u, (u32)a[2], a[3], (int)a[4]);
    else if (a[1] == 1) {
      a[10] = sl[3] >= 0 ? __atomic_load_n(&doms[fsl].svc_ready, __ATOMIC_SEQ_CST) : 0;
      kt_w3fs_cut1_plan(KT_SL(d), a, 128);
      if (d[0]) {
        __atomic_store_n(&g_afs_fence, (u8)d[1], __ATOMIC_RELEASE);
        if (d[2])
          g_afs_frontier_poison = (u8)d[3];
      }
      if (d[4] == 1)
        __atomic_and_fetch(&g_afs_cut1_mask, ~(u32)d[5], __ATOMIC_SEQ_CST);
      else if (d[4] == 2)
        __atomic_store_n(&g_afs_cut1_mask, (u32)d[5], __ATOMIC_SEQ_CST);
      else if (d[4] == 3)
        __atomic_or_fetch(&g_afs_cut1_mask, (u32)d[5], __ATOMIC_SEQ_CST);
      if (d[6])
        __atomic_store_n(&doms[fsl].svc_ready, (u32)d[7], __ATOMIC_SEQ_CST);
    } else if (a[1] == 2) {
      u64 ss = spin_lock_irqsave(&sched_lock);
      afs_cut1_halt(fsl, DOM_FILES);
      spin_unlock_irqrestore(&sched_lock, ss);
    } else if (a[1] == 3) {
      int cti = (int)(i64)a[3];
      afs_resv_install_locked(doms[fsl].dom_gen, (u32)a[2], cti,
                              cti >= 0 ? g_tickets[cti].reply_tok : 0, cti >= 0 ? 0 : -1);
    } else if (a[1] == 4)
      rc = a[2] == 3   ? (i64)afs_count_tickets(TICKET_ORPHAN, DOM_FILES, DOM_BLK_DRV, 0)
           : a[2] == 2 ? capstone_afs_store_open()
           : a[2] == 1 ? capstone_afs_halt_serialized()
                       : (!capstone_afs_store_open() && g_afs_fence);
    else if (a[1] == 6)
      rc = capstone_afs_writer_reserved_locked((unsigned)sl[2]);
    else if (a[1] == 8) {
      if (a[2] == 0)
        rc = (kb->pg_pa = frame_alloc(KERNEL_TRANSIT)) ? (p64(pa_ptr(kb->pg_pa), 72, 3ull), 0) : -1;
      else if (kb->pg_pa) {
        frame_free_locked(kb->pg_pa);
        kb->pg_pa = 0;
      }
    }
  }
  a[8] = (u64)rc;
  a[9] = g_afs_fence;
}

_Noreturn void capstone_run_afs_test(u64 mode) {
  typedef i64 (*kt_step_fn)(void *, i64, void *, i64, void *, i64, void *, i64);
  static const kt_step_fn fns[5] = {kt_afs_drv_step, kt_afs_ops_fsm_step, kt_afs_v21_fsm_step, 0,
                                    kt_afs_smp_step};
  static u8 st_s[6][256], act_s[6][128], pl[4096] __attribute__((aligned(4096)));
  static struct kt_afs_kb kb;
  static const u8 req1[4] = {'r', 'e', 'q', '1'};
  u8 which[6] = {0}, held = 0;
  int sp = 0;
  i64 sl[5] = {0, 0, 0, -1, -1};
  u64 lf[3] = {0}, d[4];
  KT_SZ(st_s, 1536); KT_SZ(st_s[0], 256); KT_SZ(act_s, 768); KT_SZ(act_s[0], 128);
  KT_SZ(pl, 4096); KT_SZ(kb, 2032); KT_SZ(sl, 40); KT_SZ(d, 32);
  kt_w3fs_afs_init(KT_SL(st_s), KT_SL(act_s), KT_SL(kb), (i64)mode, afs_is_v21_tpm_mode(),
                   (i64)ncpu);
  (void)cap_sha256(req1, 4, kb.req1_dig, 32, g_afs_sha_scratch, sizeof g_afs_sha_scratch);
  for (;;) {
    u64 *a = (u64 *)act_s[sp];
    memset(a, 0, 64);
    i64 kind = 1;
    if (which[sp] != 3)
      kind = fns[which[sp]](KT_SL(st_s[sp]), KT_SL(act_s[sp]), KT_SL(pl), KT_SL(g_afs_rep));
    else {
      u64 now = clock_ns();
      kt_w3fs_kb_scalars(KT_SL(kb), KT_SL(sl), (i64)g_next_reply_tok, (i64)now,
                         (i64)afs_live_blk_gen(), g_afs_fence, g_afs_frontier_poison,
                         g_afs_cut1_mask);
      kt_w3fs_kb_in(KT_SL(kb), KT_SL(g_afs_meta), KT_SL(g_afs_resv), AFS_SP_SLICE, AFS_SP_LEN,
                    KT_SL(g_space_mut_owner_gen), KT_SL(g_ticket_slot_ep), held);
      kind = kt_afs_auth_step(KT_SL(st_s[sp]), KT_SL(act_s[sp]), KT_SL(pl), KT_SL(kb),
                              KT_SL(g_tickets), KT_SL(doms));
      if (held & 2)
        g_next_reply_tok = kb.next_tok;
      kt_w3fs_kb_out(KT_SL(kb), KT_SL(g_afs_meta), KT_SL(g_afs_resv), AFS_SP_SLICE, AFS_SP_LEN,
                     KT_SL(g_space_mut_owner_gen), KT_SL(g_ticket_slot_ep), held);
    }
    if (kind <= 1) {
      afs_locks(&held, lf, 0);
      if (kind == 1)
        test_fail((const char *)pl, (i64)a[2]);
      if (sp == 0) {
        test_stop_smp_timer();
        print((const char *)pl);
        poweroff(0);
      }
      int dst = --sp;
      kt_w3fs_afs_pop(KT_SL(act_s[dst]), a, 128);
    } else if (kind == 2) {
      unsigned s = (unsigned)kt_w3fs_afs_slot(a, 128, KT_SL(sl), 0);
      u64 g0 = g_afs_store_gen, fgen0 = sl[3] >= 0 ? doms[sl[3]].dom_gen : 0, o[4];
      KT_SZ(o, 32);
      memset(g_afs_rep, 0, sizeof g_afs_rep);
      afs_fault(a[5], a[6], 1);
      i64 rep = w3_rpc_env(s, CAP_EP_FILES, DOM_FILES, (u16)a[2], 0, pl, (u16)a[3], a[4], o, 15000);
      afs_fault(a[5], a[6], 0);
      if (rep >= 0 && o[0]) {
        (void)dom_copy_from_user(s, g_afs_rep, o[0], sizeof g_afs_rep);
        (void)sys_mem_cap(s, SYS_MEM_UNMAP, o[0], 1);
      }
      kt_w3fs_afs_rpc_pack(a, 128, KT_SL(o), rep, (i64)g_afs_store_gen, (i64)fgen0, (i64)g0);
    } else if (kind == 6 || kind == 11) {
      sp++;
      which[sp] = (u8)kt_w3fs_afs_push(KT_SL(st_s[sp]), a, 128, KT_SL(pl), kind);
    } else if (kind == 12) {
      u64 sub = a[1];
      if (sub == 0) {
        i64 b[5];
        KT_SZ(b, 40);
        w3_boot_core_svcs(b);
        kt_w3fs_afs_boot_pack(a, 128, KT_SL(sl), KT_SL(b));
      } else if (sub == 1) {
        unsigned s = w1_spawn_parked((u32)a[3], (int)kt_w3fs_afs_slot(a, 128, KT_SL(sl), 2));
        if (a[5]) {
          __atomic_store_n(&doms[s].svc_ready, 1u, __ATOMIC_SEQ_CST);
          doms[s].ready_ver = 1ull;
        }
        kt_w3fs_afs_spawn_pack(a, 128, KT_SL(sl), s);
      } else if (sub == 2)
        a[8] = (u64)spawn_from_snapshot((u32)a[2], (int)sl[0]);
      else if (sub == 3)
        test_start_smp_timer();
      else if (sub == 4 || sub == 5) {
        int s =
            sub == 4 ? test_wait_svc_ready((u32)a[2], a[3]) : find_live_slot_by_dom_id((u32)a[2]);
        i64 mint = kt_w3fs_afs_ready_note(a, 128, KT_SL(sl), s);
        a[9] = (sub == 5 && mint) ? kkeystore_test_mint_files_cap(doms[s].dom_gen) : 0;
      } else if (sub == 6)
        a[8] =
            (u64)sys_cap32_op((unsigned)kt_w3fs_afs_slot(a, 128, KT_SL(sl), 3), (u32)a[2], a[3], 0);
      else if (sub == 7)
        a[8] = cap_ticket_ttl_ns(DOM_FILES, a[2]);
      else if (sub == 8) {
        u64 ss = spin_lock_irqsave(&sched_lock);
        if (a[2]) {
          doms[sl[4]].ipc_wait = 0;
          sched_set(st, ST_LEN, (unsigned)sl[4], DS_BLOCKED);
        } else if (g32(st, ST_DOM((unsigned)sl[4]) + D_STATE) == DS_BLOCKED) {
          sched_wake(st, ST_LEN, (unsigned)sl[4]);
          for (unsigned c = 0; c < ncpu; ++c)
            kick_cpu(c);
        }
        spin_unlock_irqrestore(&sched_lock, ss);
      } else if (sub == 9)
        a[8] = (u64)afs_keystore_gate((unsigned)sl[3], (u32)a[2]);
      else if (sub == 10) {
        kt_w3fs_fault_act(KT_SL(d), a, 128);
        afs_fault(d[0], d[1], (int)d[2]);
      }
      else if (sub == 11) {
        afs_locks(&held, lf, 2);
        int sfl = g_blk_inflight_r3_flush, swr = g_blk_inflight_r3_write;
        g_blk_inflight_r3_flush = 1;
        afs_locks(&held, lf, 0);
        u32 inf0 = kkeystore_r3_inflight_count();
        a[8] = (u64)sys_blk_io_cap((unsigned)sl[4], (u64 *)pl);
        a[10] = (u64)g_blk_inflight_r3_flush;
        a[9] = (u64)sys_blk_io_cap((unsigned)sl[4], (u64 *)pl + 22);
        a[11] = (u64)g_blk_inflight_r3_write;
        a[12] = (u64)swr;
        a[13] = kkeystore_r3_inflight_count() - inf0;
        afs_locks(&held, lf, 2);
        g_blk_inflight_r3_flush = sfl;
        g_blk_inflight_r3_write = swr;
        afs_locks(&held, lf, 0);
      } else if (sub == 12) {
        int tgt =
            a[2] == 0 ? (int)sl[3] : a[2] == 3 ? (int)a[3] : find_live_slot_by_dom_id(DOM_BLK_DRV);
        u64 ss = spin_lock_irqsave(&sched_lock);
        cut1_end_locked((unsigned)tgt, END_FAULT, -1);
        spin_unlock_irqrestore(&sched_lock, ss);
        a[8] = (u64)capstone_afs_store_open();
      } else {
        u32 v;
        __asm__ volatile("inl %1, %0" : "=a"(v) : "d"((u16)0x5f0));
        a[8] = v;
      }
    } else if (kind == 13) {
      u64 sub = a[1];
      unsigned s = (unsigned)kt_w3fs_afs_slot(a, 128, KT_SL(sl), 1);
      if (sub == 0)
        a[8] = (u64)sys_mem_cap(s, a[3], a[4], a[5]);
      else if (sub == 1)
        a[8] = a[5] ? (u64)dom_copy_from_user(s, g_afs_rep, a[3], a[4])
                    : (u64)dom_copy_to_user(s, a[3], pl, a[4]);
      else if (sub == 2) {
        u64 tok = 0;
        a[8] = (u64)w1_call_send(s, a[3], a[4], a[5], a[6], &tok);
        a[9] = tok;
      } else if (sub == 3) {
        u64 rdx = 0, pva = 0, rtok = 0;
        a[8] = (u64)w1_call_recv(s, &rdx, &pva, &rtok);
        if (a[3] && pva)
          (void)sys_mem_cap(s, SYS_MEM_UNMAP, pva, 1);
        a[9] = rdx;
        a[10] = pva;
        a[11] = rtok;
        a[12] = doms[s].move_slots;
      } else if (sub == 4) {
        u8 sc[512];
        a[8] = (u64)cap_aosb1_leaf(pl, a[2], pl + 64, 32, sc, sizeof sc);
      } else if (sub == 5) {
        u64 ms = clock_ns() / 1000000ull;
        kt_w3fs_gen_pack(a, 128, (i64)ms, (i64)doms[sl[2]].dom_gen, (i64)g_ev_m_gen,
                         (i64)g_live_egress_epoch, (i64)g_space_epoch[2]);
      } else if (sub == 6) {
        __atomic_store_n(&g_test_afs_cut1_entered, 0, __ATOMIC_RELEASE);
        __atomic_store_n(&g_test_afs_cut1_slot, (int)sl[3], __ATOMIC_RELEASE);
        __atomic_store_n(&g_test_afs_cut1_pause, 1, __ATOMIC_RELEASE);
      } else if (sub == 7) {
        a[8] = (u64)__atomic_load_n(&g_test_afs_cut1_entered, __ATOMIC_ACQUIRE);
        a[9] = (__atomic_load_n(&g_test_afs_cut1_pause, __ATOMIC_ACQUIRE) == 0);
        __atomic_store_n(&g_test_afs_cut1_pause, 0, __ATOMIC_RELEASE);
      } else if (sub == 8)
        a[8] = (u64)nb_test_consent_stepc_cut1_race((unsigned)sl[2], a[2], pl, pl + 64);
      else if (sub == 9)
        a[8] = (u64)nb_test_consent_tx_cut1_check();
      else if (sub == 10) {
        g_test_recv_held_bits = g_test_recv_seq_gate = 0;
        g_test_recv_seq_map = 1;
        g_test_recv_seq_fold = 2;
        __atomic_store_n(&g_test_recv_ser_slot, (int)sl[3], __ATOMIC_RELEASE);
      } else if (sub == 11) {
        int ser = __atomic_load_n(&g_test_recv_ser_slot, __ATOMIC_ACQUIRE);
        u64 seq = __atomic_load_n(&g_test_sched_lock_seq, __ATOMIC_ACQUIRE);
        kt_w3fs_recv_check(a, 128, ser, g_test_recv_held_bits, (i64)g_test_recv_seq_gate,
                           (i64)g_test_recv_seq_map, (i64)g_test_recv_seq_fold, (i64)seq);
      } else if (sub == 12)
        memcpy(pl, g_consent_tickets, sizeof g_consent_tickets);
      else if (sub == 13) {
        if (a[3])
          while (capstone_reaper_step())
            ;
        if (a[2] == 1)
          __asm__ volatile("sti; hlt; cli" ::: "memory");
        else if (a[2] == 2)
          __asm__ volatile("sti; pause; cli" ::: "memory");
        a[8] = rdtsc();
      } else if (sub == 14) {
        u64 f = spin_lock_irqsave(&sched_lock);
        i64 dy = kcore_leaf_dom_table_op((u8 *)doms, sizeof doms, st, ST_LEN, 4, 0);
        spin_unlock_irqrestore(&sched_lock, f);
        i64 live = find_live_slot_by_dom_id(DOM_FILES);
        i64 deferred =
            live < 0 ? __atomic_load_n(&g_deferred_files_slot, __ATOMIC_ACQUIRE) : -1;
        kt_w3fs_deferred_check(a, 128, live, deferred, dy);
      } else if (sub == 15) {
        u64 f = spin_lock_irqsave(&sched_lock);
        u32 stv = __atomic_load_n((u32 *)(st + ST_DOM(s) + D_STATE), __ATOMIC_ACQUIRE);
        kt_w3fs_dom_quiesced(a, 128, KT_SL(st), s, stv, (i64)ncpu);
        spin_unlock_irqrestore(&sched_lock, f);
      } else {
        kt_w3fs_clock_pack(a, 128, KT_SL(doms[sl[0]].ring32), (i64)rdtsc(), (i64)tsc_khz);
      }
    } else if (kind == 16)
      afs_locks(&held, lf, (u8)a[1]);
    else
      afs_exec_auth_op(kind, a, pl, &kb, sl);
  }
}
