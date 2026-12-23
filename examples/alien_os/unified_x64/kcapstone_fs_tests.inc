/* AlienOS Capstone ring-3 AlienFS live KVM tests (included by kcapstone.c ONLY under #ifdef
 * CAPSTONE_W1_TESTS so release unified.elf carries zero test symbols). All 13 modes (193..200,
 * 208..212, V1 and V2.1), Section 2.2 authority suites, SMP Cut-1 handshakes, wait/polling FSMs,
 * envelope packers, and output banners live in freestanding MIR-verified Typed Alien-S
 * (capstone_kt_afs_{drv,ops,v21,auth,smp}_s.aln); this file holds only the compact C effect
 * executor, spinlock/atomic/HW primitives, and compile-time ABI locks. */

extern i64 kt_afs_ops_fsm_step(u8 *s, i64 sl, u8 *a, i64 al, u8 *p, i64 pl, const u8 *r, i64 rl);
extern i64 kt_afs_v21_fsm_step(u8 *s, i64 sl, u8 *a, i64 al, u8 *p, i64 pl, const u8 *r, i64 rl);
extern i64 kt_afs_auth_step(u8 *s, i64 sl, u8 *a, i64 al, u8 *p, i64 pl, u8 *kb, i64 kbl, u8 *tk,
                            i64 tkl, u8 *dm, i64 dml);
extern i64 kt_afs_drv_step(u8 *s, i64 sl, u8 *a, i64 al, u8 *p, i64 pl, const u8 *r, i64 rl);
extern i64 kt_afs_smp_step(u8 *s, i64 sl, u8 *a, i64 al, u8 *p, i64 pl, const u8 *r, i64 rl);

struct kt_afs_kb {
  struct afs_mut_plan plan;
  u8 desc[32];
  struct afs_fold fo;
  u8 ks[368], saved[256];
  u64 mo[4];
  u8 req1_dig[32];
  u64 next_tok, now_ns, blk_gen, slots_packed, fence_cut1, pg_pa;
  struct reply_ticket t_loc;
  struct afs_meta meta;
  struct afs_resv resv;
  u8 sp[40];
  u64 slot_ep[64];
};

_Static_assert(
    sizeof(struct afs_resv) == 184 && sizeof(struct afs_meta) == 96 && AFS_SP_LEN == 36 &&
        sizeof(g_space_mut_owner_gen) == 32 && sizeof(struct reply_ticket) == 208 &&
        sizeof(struct afs_mut_plan) == 176 && sizeof(struct dom) == 1256 &&
        sizeof(struct cap_ipc_env) == 72 && sizeof(struct consent_ticket_req) == 120 &&
        sizeof(struct cap32_mint_req) == 96 && sizeof(struct afs_fold) == 48 &&
        sizeof(struct kt_afs_kb) == 2032 && offsetof(struct kt_afs_kb, desc) == 176 &&
        offsetof(struct kt_afs_kb, fo) == 208 && offsetof(struct kt_afs_kb, ks) == 256 &&
        offsetof(struct kt_afs_kb, saved) == 624 && offsetof(struct kt_afs_kb, mo) == 880 &&
        offsetof(struct kt_afs_kb, req1_dig) == 912 &&
        offsetof(struct kt_afs_kb, next_tok) == 944 &&
        offsetof(struct kt_afs_kb, slots_packed) == 968 &&
        offsetof(struct kt_afs_kb, t_loc) == 992 && offsetof(struct kt_afs_kb, meta) == 1200 &&
        offsetof(struct kt_afs_kb, resv) == 1296 && offsetof(struct kt_afs_kb, sp) == 1480 &&
        offsetof(struct kt_afs_kb, slot_ep) == 1520 && DOM_KERNEL == 1u && DOM_INIT == 2u &&
        DOM_FILES == 3u && DOM_ALIEN_PIC == 6u && DOM_DISPLAY == 14u && DOM_BLK_DRV == 40u &&
        BLK_OP_READ == 0 && BLK_OP_WRITE == 1 && BLK_OP_FLUSH == 6 && CAP_BLK == 2 && F_RDI == 9 &&
        F_RSI == 10 && F_RDX == 11 && F_R10 == 5 && U_DMA == 0x40190000ull &&
        KS_OP_AOSK_STAGE_ROOT == 9u && KS_OP_AOSK_COMMIT == 10u &&
        CAP32_OP_SPACE_MUT_RECOVER == 6u && CAP32_OP_SNAPSHOT_SPACE_EPOCH == 7u &&
        CAP32_OP_STORE_FENCE == 8u && CAP32_SPACES_ALL == 0x10eu && REPLY_TICKET_SHARED == 56u &&
        AOS_ENOMEM == -12 && MOVE_SLOT_FREE == 0u && MOVE_SLOT_RESERVED == 1u &&
        CAP_ERR_DEV_TIMEOUT == 25u && offsetof(struct cap_ipc_env, flags) == 14 &&
        offsetof(struct cap_ipc_env, src_dom_id) == 16 &&
        offsetof(struct cap_ipc_env, src_dom_gen) == 24 &&
        offsetof(struct cap_ipc_env, arg3) == 64 &&
        offsetof(struct consent_ticket_req, photo_cid) == 88 &&
        offsetof(struct cap32_mint_req, photo_cid) == 64,
    "kcapstone_fs_tests.inc ABI mismatch with capstone_kt_afs_*_s.aln");

static u8 g_afs_rep[4096];
#define AFS_SEND_ERR(rc) (0x10000u + (u32)(-(rc)))
#define KT_SL(x) ((u8 *)&(x)), (i64)sizeof(x)
#define KT_CSL(x) ((const u8 *)&(x)), (i64)sizeof(x)

/* Strict prov_lock(1) -> frame_lock(2) -> permit_lock(4) -> sched_lock(8) transition. */
static void afs_locks(u8 *h, u64 lf[3], u8 w) {
  static volatile u32 *const lks[3] = {&frame_lock, &permit_lock, &sched_lock};
  u8 add = (u8)(w & ~*h), drop = (u8)(*h & ~w);
  if (add)
    drop |= (u8)(*h & (u8)(~((add & (u8)-add) - 1u)));
  for (int i = 2; i >= 0; --i)
    if (drop & (2u << i))
      spin_unlock_irqrestore(lks[i], lf[i]);
  if (drop & 1)
    spin_unlock(&prov_lock);
  *h &= (u8)~drop;
  add = (u8)(w & ~*h);
  if (add & 1)
    spin_lock(&prov_lock);
  for (int i = 0; i < 3; ++i)
    if (add & (2u << i))
      lf[i] = spin_lock_irqsave(lks[i]);
  *h = w;
}

static void afs_fault(u64 fk, u64 fv, int on) {
  u64 v = on ? fv : 0;
  if (fk == 1 || fk == 7) {
    g_test_files_cut_flush = v & 0xffffu;
    g_test_files_cut_mask = (fk == 7 && on) ? (0x100u | (v >> 16)) : 0;
  } else if (fk >= 2 && fk <= 4)
    g_test_hst[fk == 2 ? 1 : (fk + 1)] = v;
  else if (fk == 5 || fk == 6)
    *(fk == 5 ? &g_test_afs_bump_writer : &g_test_afs_expire_after_end) = on;
}

/* Section 2.2 locked kernel authority effect executor (ops 18..21). */
static void afs_exec_auth_op(i64 kind, u64 *a, u8 *pl, struct kt_afs_kb *kb, const int sl[5]) {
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
      struct reply_ticket *t = &g_tickets[a[2] & 0xffu];
      capstone_afs_dev_complete_locked(t->reply_tok, (a[2] >> 32) ? 0 : g_afs_recover_id,
                                       (a[2] >> 32) ? BLK_OP_READ : BLK_OP_WRITE, t->dst_dom_gen,
                                       (int)a[3], (int)a[4]);
    } else if (a[1] == 3) {
      int ti = (int)((a[2] >> 16) & 0xffffu) - 1;
      unsigned ds = (unsigned)((a[2] >> 8) & 0xffu);
      rc = afs_reply_gate_locked((unsigned)(a[2] & 0xffu), (int)ds, &doms[ds],
                                 ti < 0 ? &kb->t_loc : &g_tickets[ti], a[3], a[4],
                                 (a[2] >> 32) ? (u64)(uintptr_t)pl : 0, &kb->fo);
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
      if ((i64)a[2] >= 0) {
        __atomic_store_n(&g_afs_fence, (u8)a[2], __ATOMIC_RELEASE);
        if (a[2] & 0x100u)
          g_afs_frontier_poison = (u8)(a[2] >> 16);
      }
      if (a[3] & (1ull << 63))
        __atomic_and_fetch(&g_afs_cut1_mask, ~(u32)a[3], __ATOMIC_SEQ_CST);
      else if (a[3] & (1ull << 62))
        __atomic_store_n(&g_afs_cut1_mask, (u32)a[3], __ATOMIC_SEQ_CST);
      else if (a[3])
        __atomic_or_fetch(&g_afs_cut1_mask, (u32)a[3], __ATOMIC_SEQ_CST);
      if ((i64)a[4] >= 0)
        __atomic_store_n(&doms[fsl].svc_ready, (u32)a[4], __ATOMIC_SEQ_CST);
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
  typedef i64 (*kt_step_fn)(u8 *, i64, u8 *, i64, u8 *, i64, const u8 *, i64);
  static const kt_step_fn fns[5] = {kt_afs_drv_step, kt_afs_ops_fsm_step, kt_afs_v21_fsm_step, 0,
                                    kt_afs_smp_step};
  static u8 st_s[6][256], act_s[6][128], pl[4096] __attribute__((aligned(4096)));
  static struct kt_afs_kb kb;
  static const u8 req1[4] = {'r', 'e', 'q', '1'};
  u8 which[6] = {0}, held = 0;
  int sp = 0, sl[5] = {0, 0, 0, -1, -1};
  u64 lf[3] = {0};
  memset(st_s, 0, sizeof st_s);
  memset(act_s, 0, sizeof act_s);
  memset(&kb, 0, sizeof kb);
  (void)cap_sha256(req1, 4, kb.req1_dig, 32, g_afs_sha_scratch, sizeof g_afs_sha_scratch);
  p64(st_s[0], 0, mode);
  p64(st_s[0], 16, (u64)afs_is_v21_tpm_mode());
  p64(st_s[0], 24, ncpu);
  for (;;) {
    u64 *a = (u64 *)act_s[sp];
    memset(a, 0, 64);
    i64 kind = 1;
    if (which[sp] != 3)
      kind = fns[which[sp]](KT_SL(st_s[sp]), KT_SL(act_s[sp]), KT_SL(pl), KT_CSL(g_afs_rep));
    else {
      kb.next_tok = g_next_reply_tok;
      kb.now_ns = clock_ns();
      kb.blk_gen = afs_live_blk_gen();
      kb.slots_packed = (u64)(u8)sl[0] | ((u64)(u8)sl[1] << 8) | ((u64)(u8)sl[2] << 16) |
                        ((u64)(u8)sl[3] << 24) | ((u64)(u8)sl[4] << 32);
      kb.fence_cut1 =
          (u64)g_afs_fence | ((u64)g_afs_frontier_poison << 8) | ((u64)g_afs_cut1_mask << 32);
      memcpy(&kb.meta, &g_afs_meta, 96);
      memcpy(&kb.resv, &g_afs_resv, 184);
      memcpy(kb.sp, AFS_SP_SLICE, 36);
      if (held & 2) {
        memcpy(kb.mo, g_space_mut_owner_gen, 32);
        memcpy(kb.slot_ep, g_ticket_slot_ep, 512);
      }
      kind = kt_afs_auth_step(KT_SL(st_s[sp]), KT_SL(act_s[sp]), KT_SL(pl), KT_SL(kb),
                              KT_SL(g_tickets), KT_SL(doms));
      if (held & 2) {
        g_next_reply_tok = kb.next_tok;
        memcpy(&g_afs_meta, &kb.meta, 96);
        memcpy(&g_afs_resv, &kb.resv, 184);
        memcpy(g_ticket_slot_ep, kb.slot_ep, 512);
        if (held & 4) {
          memcpy(AFS_SP_SLICE, kb.sp, 36);
          memcpy(g_space_mut_owner_gen, kb.mo, 32);
        }
      }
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
      memcpy((u64 *)act_s[--sp] + 8, a + 1, 56);
    } else if (kind == 2) {
      unsigned s = (unsigned)sl[a[1] < 3 ? a[1] : 0];
      u64 g0 = g_afs_store_gen, fgen0 = sl[3] >= 0 ? doms[sl[3]].dom_gen : 0, pva = 0, oc = 0xffffu;
      u32 err = 0xffffu;
      memset(g_afs_rep, 0, sizeof g_afs_rep);
      afs_fault(a[5], a[6], 1);
      i64 rep = w3_rpc_env(s, CAP_EP_FILES, DOM_FILES, (u16)a[2], 0, pl, (u16)a[3], a[4], &pva,
                           &err, &oc, 0, 15000);
      afs_fault(a[5], a[6], 0);
      if (rep >= 0 && pva) {
        (void)dom_copy_from_user(s, g_afs_rep, pva, sizeof g_afs_rep);
        (void)sys_mem_cap(s, SYS_MEM_UNMAP, pva, 1);
      }
      a[8] = rep < 0 ? AFS_SEND_ERR(rep) : err;
      a[9] = rep < 0 ? 0 : oc;
      a[10] = rep < 0 ? 0 : (((u64)rep >> 32) & 0xffffu);
      a[11] = g_afs_store_gen;
      a[12] = fgen0;
      a[13] = g0;
    } else if (kind == 6 || kind == 11) {
      u64 w = kind == 6 ? 0 : (a[1] & 0xffu), su = kind == 6 ? 900 : a[2];
      sp++;
      which[sp] = (u8)w;
      memset(st_s[sp], 0, 256);
      p64(st_s[sp], w == 3 ? 248 : 0, su);
      memcpy(st_s[sp] + 16, kind == 6 ? a + 1 : a + 3, kind == 6 ? 48 : 40);
      if (kind == 6 || (a[1] >> 8))
        memcpy(st_s[sp] + 96, pl, 64);
    } else if (kind == 12) {
      u64 sub = a[1];
      if (sub == 0) {
        unsigned r0 = 0, r1 = 0;
        w3_boot_core_svcs(&r0, &sl[4], 0, &sl[3], &r1);
        sl[0] = (int)r0;
        sl[1] = (int)r1;
        a[8] = (u64)(i64)sl[3];
      } else if (sub == 1) {
        unsigned s = w1_spawn_parked((u32)a[3], (i64)a[4] == -2 ? sl[0] : (int)(i64)a[4]);
        if (a[5]) {
          __atomic_store_n(&doms[s].svc_ready, 1u, __ATOMIC_SEQ_CST);
          doms[s].ready_ver = 1ull;
        }
        if (a[2] < 3)
          sl[a[2]] = (int)s;
        a[8] = s;
      } else if (sub == 2)
        a[8] = (u64)spawn_from_snapshot((u32)a[2], sl[0]);
      else if (sub == 3)
        test_start_smp_timer();
      else if (sub == 4 || sub == 5) {
        int s =
            sub == 4 ? test_wait_svc_ready((u32)a[2], a[3]) : find_live_slot_by_dom_id((u32)a[2]);
        if (s >= 0 && (a[2] == DOM_FILES || a[2] == DOM_BLK_DRV))
          sl[a[2] == DOM_FILES ? 3 : 4] = s;
        a[8] = (u64)(i64)s;
        a[9] = (sub == 5 && a[3] && s >= 0) ? kkeystore_test_mint_files_cap(doms[s].dom_gen) : 0;
      } else if (sub == 6)
        a[8] = (u64)sys_cap32_op((unsigned)sl[a[4] ? a[4] - 1 : 3], (u32)a[2], a[3], 0);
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
      else if (sub == 10)
        afs_fault(a[3] ? 7 : 2, a[3] ? (a[2] | ((a[3] & 0xffu) << 16)) : a[2],
                  a[2] != 0 || a[3] != 0);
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
        int tgt = a[2] == 0 ? sl[3] : a[2] == 3 ? (int)a[3] : find_live_slot_by_dom_id(DOM_BLK_DRV);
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
      unsigned s = a[2] >= 16 ? (unsigned)(a[2] - 16) : (unsigned)sl[a[2] < 5 ? a[2] : 0];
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
        a[8] = clock_ns() / 1000000ull;
        a[9] = doms[sl[2]].dom_gen;
        a[10] = g_ev_m_gen;
        a[11] = g_live_egress_epoch;
        a[12] = g_space_epoch[2];
      } else if (sub == 6) {
        __atomic_store_n(&g_test_afs_cut1_entered, 0, __ATOMIC_RELEASE);
        __atomic_store_n(&g_test_afs_cut1_slot, sl[3], __ATOMIC_RELEASE);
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
        __atomic_store_n(&g_test_recv_ser_slot, sl[3], __ATOMIC_RELEASE);
      } else if (sub == 11) {
        a[8] = (__atomic_load_n(&g_test_recv_ser_slot, __ATOMIC_ACQUIRE) < 0);
        a[9] = g_test_recv_held_bits;
        a[10] = (g_test_recv_seq_gate == g_test_recv_seq_map &&
                 g_test_recv_seq_gate == g_test_recv_seq_fold &&
                 __atomic_load_n(&g_test_sched_lock_seq, __ATOMIC_ACQUIRE) > g_test_recv_seq_fold);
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
        a[8] = (find_live_slot_by_dom_id(DOM_FILES) < 0 &&
                __atomic_load_n(&g_deferred_files_slot, __ATOMIC_ACQUIRE) < 0 && !dy);
      } else if (sub == 15) {
        u64 f = spin_lock_irqsave(&sched_lock);
        u32 stv = __atomic_load_n((u32 *)(st + ST_DOM(s) + D_STATE), __ATOMIC_ACQUIRE);
        int on = 0;
        for (unsigned c = 0; c < ncpu; ++c)
          on |= ((i64)g64(st, ST_CPU(c) + P_CUR) == (i64)s);
        spin_unlock_irqrestore(&sched_lock, f);
        a[8] = (stv != DS_RUNNING && stv != DS_RUNNABLE && !on);
        a[9] = ((u64)stv << 8) | (u64)on;
      } else {
        a[8] = rdtsc();
        a[9] = tsc_khz;
        a[10] = (g32(doms[sl[0]].ring32, 4) != g32(doms[sl[0]].ring32, 0));
      }
    } else if (kind == 16)
      afs_locks(&held, lf, (u8)a[1]);
    else
      afs_exec_auth_op(kind, a, pl, &kb, sl);
  }
}
