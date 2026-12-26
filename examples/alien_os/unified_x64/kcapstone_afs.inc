/* AlienOS Capstone kernel AlienFS store authority (Section 2.2 of
 * docs/ALIEN-FS-HW-STORAGE-DESIGN.md), included by kcapstone.c in both the release and the test
 * kernel.
 *
 * Pure decision gates, struct validation, table scans, reservation/ticket/reply/provenance/policy
 * checks, and non-atomic state transitions live in MIR-verified freestanding Typed Alien-S leaves
 * (capstone_kafs_s.als, kafs_s_*). This file retains all spinlock acquisition/release, AFS_HELD()
 * lock-discipline checks, atomic acquire/release/seq_cst fence & Cut-1 operations, and external
 * crypto/IPC/kdev/user-copy hooks. Layouts and prototypes come from kernel_abi.h / kernel_leaves.h.
 *
 * Lock discipline: g_afs_resv and g_afs_meta are only accessed under frame_lock; transitions that
 * also move Space epochs, the fence or readiness additionally hold permit_lock
 * (strict order prov_lock -> frame_lock -> permit_lock -> sched_lock). */

#define AFS_MIN_ISSUE_BUDGET_NS 200000000ull
#define AFS_CLIENT_QUEUE_MAX 8u
#define AFS_POLICY_VERSION 1u
#define AFS_SP_SLICE ((u8 *)g_space_epoch)
#define AFS_SP_LEN 36
_Static_assert(sizeof g_space_mut_owner_gen == 32 && AFS_SP_LEN == 36,
               "store authority slices drifted from capstone_kafs_s.als");

#ifdef CAPSTONE_W1_TESTS
#define AFS_HELD(l)                                                                                \
  do {                                                                                             \
    if (!__atomic_load_n(&(l), __ATOMIC_RELAXED))                                                  \
      panic("afs lock discipline: " #l " not held");                                               \
  } while (0)
#else
#define AFS_HELD(l)                                                                                \
  do {                                                                                             \
  } while (0)
#endif

struct afs_resv g_afs_resv;
static struct afs_meta g_afs_meta = {.frontier_clean = 1};
#define g_afs_fence_gen (g_afs_meta.fence_gen)
#define g_afs_store_gen (g_afs_meta.store_gen)
#define g_afs_recover_gen (g_afs_meta.recover_gen)
#define g_afs_frontier_gen (g_afs_meta.frontier_gen)
#define g_afs_next_resv_id (g_afs_meta.next_resv_id)
#define g_afs_recover_id (g_afs_meta.recover_id)
#define g_afs_ks_attach_gen (g_afs_meta.ks_attach_gen)
#define g_afs_rec_dev_inflight (g_afs_meta.rec_dev_inflight)
#define g_afs_frontier_clean (g_afs_meta.frontier_clean)
#define g_afs_rec_dev_unflushed (g_afs_meta.rec_dev_unflushed)
#define g_afs_rec_dev_failed (g_afs_meta.rec_dev_failed)
#define g_afs_root3 (g_afs_meta.root3)

static u8 g_afs_fence;
static u32 g_afs_cut1_mask;
u8 g_afs_frontier_poison;
static u8 g_afs_policy_aosp1[32], g_afs_policy_aosbs1[32];
static u8 g_afs_sha_scratch[512];

static inline int afs_is_v21_tpm_mode(void) {
  const struct boot_info_cap *bi = (const struct boot_info_cap *)(uintptr_t)G_BOOT_INFO;
  return (bi->flags & G_BOOT_INFO_FLAG_TPM) != 0;
}

static int afs_halted(void) {
  return __atomic_load_n(&g_afs_fence, __ATOMIC_ACQUIRE) ||
         __atomic_load_n(&g_afs_cut1_mask, __ATOMIC_ACQUIRE);
}

int capstone_afs_store_open(void) { return !afs_halted(); }

int capstone_afs_halt_serialized(void) {
  u64 srf = spin_lock_irqsave(&sched_lock);
  int h = afs_halted();
  spin_unlock_irqrestore(&sched_lock, srf);
  return h;
}

int capstone_afs_halted_schedlocked(void) {
  AFS_HELD(sched_lock);
  return afs_halted();
}

static u64 afs_live_blk_gen(void) {
  int bs = find_live_slot_by_dom_id(DOM_BLK_DRV);
  return bs >= 0 && !doms[bs].ipc_closed ? doms[bs].dom_gen : 0;
}

void afs_fence_latch_locked(u64 fenced_gen) {
  AFS_HELD(frame_lock);
  AFS_HELD(permit_lock);
  kafs_s_fence_latch(&g_afs_meta, sizeof g_afs_meta, &g_afs_resv, sizeof g_afs_resv, g_tickets,
                     sizeof g_tickets, AFS_SP_SLICE, AFS_SP_LEN, g_space_mut_owner_gen,
                     sizeof g_space_mut_owner_gen, (i64)fenced_gen);
  __atomic_store_n(&g_afs_fence, 1, __ATOMIC_RELEASE);
  int fs = find_live_slot_by_dom_id(DOM_FILES);
  if (fs >= 0 && __atomic_load_n(&doms[fs].svc_ready, __ATOMIC_SEQ_CST) == 1) {
    __atomic_store_n(&doms[fs].svc_ready, 0, __ATOMIC_SEQ_CST);
    __atomic_add_fetch(&g_svc_inval_epoch, 1, __ATOMIC_SEQ_CST);
  }
}

void afs_cut1_halt(unsigned d, u32 dom_id) {
  if (dom_id != DOM_FILES && dom_id != DOM_BLK_DRV)
    return;
  __atomic_or_fetch(&g_afs_cut1_mask, 1u << d, __ATOMIC_SEQ_CST);
  __atomic_store_n(&g_afs_fence, 1, __ATOMIC_SEQ_CST);
#ifdef CAPSTONE_W1_TESTS
  __atomic_store_n(&g_test_afs_cut1_pause, 0, __ATOMIC_RELEASE);
#endif
}

void afs_cut1_latched_locked(unsigned d) {
  AFS_HELD(frame_lock);
  AFS_HELD(permit_lock);
  __atomic_and_fetch(&g_afs_cut1_mask, ~(1u << d), __ATOMIC_SEQ_CST);
}

static void afs_resv_lost_locked(int permit_held) {
  AFS_HELD(frame_lock);
  if (!g_afs_resv.active)
    return;
  if (!g_afs_resv.issued) {
    g_afs_resv.canceled = 1;
    return;
  }
  u64 prf = permit_held ? 0 : spin_lock_irqsave(&permit_lock);
  afs_fence_latch_locked(g_afs_resv.files_gen);
  if (!permit_held)
    spin_unlock_irqrestore(&permit_lock, prf);
}

void capstone_afs_resv_authority_lost_framelocked(void) { afs_resv_lost_locked(0); }

int capstone_afs_writer_reserved_locked(unsigned slot) {
  return (int)kafs_s_writer_reserved(&g_afs_resv, sizeof g_afs_resv, (i64)slot,
                                     (i64)doms[slot].dom_gen);
}

void afs_ticket_admit_locked(struct reply_ticket *nt, unsigned d, const struct dom *dst,
                             u64 moved_pa, u64 msg, u16 opcode) {
  u64 sid = (dst->dom_id == DOM_FILES && moved_pa) ? g64(pa_ptr(moved_pa), 72) : 0;
  i64 is_ks = kafs_s_is_v21_ks_attach(afs_is_v21_tpm_mode(), doms[d].dom_id, dst->dom_id, opcode,
                                      (i64)msg, (i64)moved_pa,
                                      (i64)__atomic_load_n(&dst->ready_ver, __ATOMIC_SEQ_CST),
                                      (i64)__atomic_load_n(&dst->svc_ready, __ATOMIC_SEQ_CST));
  i64 flags = (is_ks ? 1 : 0) | (moved_pa ? 2 : 0);
  if (kafs_s_ticket_admit(nt, sizeof *nt, &doms[d], sizeof doms[d], dst, sizeof *dst, &g_afs_meta,
                          sizeof g_afs_meta, &g_afs_resv, sizeof g_afs_resv, AFS_SP_SLICE,
                          AFS_SP_LEN, (i64)msg, opcode, (i64)sid, flags) == 1) {
    u64 plen = (msg >> 32) & 0xffffull;
    if (cap_sha256(pa_ptr(moved_pa) + 72, (i64)plen, nt->afs_req_digest, 32, g_afs_sha_scratch,
                   sizeof g_afs_sha_scratch) == 0)
      nt->afs_req_digest_ok = 1;
  }
}

#ifdef CAPSTONE_W1_TESTS
static unsigned afs_count_tickets(u8 state, u32 req_id, u32 dst_id, u64 dst_gen) {
  return (unsigned)kafs_s_count_tickets(g_tickets, sizeof g_tickets, state, req_id, dst_id,
                                        (i64)dst_gen);
}

static i64 afs_client_admit_locked(const struct dom *dst, u64 va, int own) {
  return kafs_s_client_admit(g_tickets, sizeof g_tickets, dst, sizeof *dst, (i64)va, own,
                             afs_halted());
}
#endif

i64 afs_request_gate_locked(unsigned d, const struct dom *dst, u16 opcode, u64 msg, u64 va,
                            u64 moved_pa, int commit) {
  AFS_HELD(frame_lock);
  i64 fence = __atomic_load_n(&g_afs_fence, __ATOMIC_ACQUIRE) != 0 ? 1 : 0;
  i64 cut1 = __atomic_load_n(&g_afs_cut1_mask, __ATOMIC_ACQUIRE) != 0 ? 1 : 0;
  i64 rver = __atomic_load_n(&dst->ready_ver, __ATOMIC_SEQ_CST) != 0 ? 1 : 0;
  i64 srdy = __atomic_load_n(&dst->svc_ready, __ATOMIC_SEQ_CST) != 0 ? 1 : 0;
  i64 dof = (i64)(d & 0xffu) | ((i64)opcode << 8) | ((i64)(commit != 0) << 24) |
            ((i64)afs_is_v21_tpm_mode() << 25) | (fence << 26) | (cut1 << 27) |
            ((i64)(g_afs_frontier_poison != 0) << 28) | (rver << 29) | (srdy << 30) |
            ((i64)(va != 0) << 31) | ((i64)(moved_pa != 0) << 32);
  u64 now = (g_afs_resv.active && opcode == OP_BLK_WRITE_4K) ? clock_ns() : 0;
  i64 rc = kafs_s_request_gate(g_tickets, sizeof g_tickets, doms, sizeof doms, st, ST_LEN, dst,
                               sizeof *dst, &g_afs_meta, sizeof g_afs_meta, &g_afs_resv,
                               sizeof g_afs_resv, dof, (i64)msg, (i64)now);
  if (rc == 1) {
    afs_resv_lost_locked(commit);
    return AOS_EPERM;
  }
  return rc;
}

i64 capstone_afs_dev_submit_locked(u64 drv_gen, u64 bop, u64 sector, u64 rtok, u64 *out_tok,
                                   u64 *out_resv, int *out_resv_lost) {
  AFS_HELD(frame_lock);
  AFS_HELD(sched_lock);
  if (out_resv_lost)
    *out_resv_lost = 0;
  *out_tok = 0;
  *out_resv = 0;
  i64 flags = (afs_is_v21_tpm_mode() ? 1 : 0) | (g_afs_fence ? 2 : 0) | (g_afs_cut1_mask ? 4 : 0) |
              (g_afs_frontier_poison ? 8 : 0);
  u64 now = rtok ? clock_ns() : 0;
  i64 rc = kafs_s_dev_submit(g_tickets, sizeof g_tickets, doms, sizeof doms, st, ST_LEN,
                             &g_afs_meta, sizeof g_afs_meta, &g_afs_resv, sizeof g_afs_resv,
                             (i64)drv_gen, (i64)bop, (i64)sector, (i64)rtok, (i64)now, flags);
  if (rc > 0) {
    *out_tok = rtok;
    *out_resv = g_tickets[rc - 1].afs_resv_id;
    return 0;
  }
  if (rc == -2) {
    if (out_resv_lost)
      *out_resv_lost = 1;
    return AOS_EPERM;
  }
  return rc;
}

void capstone_afs_dev_complete_locked(u64 tok, u64 resv_id, u64 bop, u64 drv_gen, int ok,
                                      int reached_dev) {
  AFS_HELD(frame_lock);
  i64 flags = (ok ? 1 : 0) | (reached_dev ? 2 : 0);
  kafs_s_dev_complete(g_tickets, sizeof g_tickets, &g_afs_meta, sizeof g_afs_meta, &g_afs_resv,
                      sizeof g_afs_resv, (i64)tok, (i64)resv_id, (i64)bop, (i64)drv_gen, flags);
}

int afs_writer_frozen_locked(int dst_slot, const struct dom *dst, u32 hwm, u32 fhwm, u32 sinks) {
  return (int)kafs_s_writer_frozen(&g_afs_resv, sizeof g_afs_resv, dst_slot, dst, sizeof *dst, hwm,
                                   fhwm, sinks);
}

i64 afs_reply_gate_locked(unsigned d, int dst_slot, const struct dom *dst,
                          const struct reply_ticket *t, u64 msg, u64 desc, u64 moved_pa,
                          struct afs_fold *fo) {
  if (doms[d].dom_id == DOM_BLK_DRV && t->req_dom_id == DOM_FILES) {
    int idle = (t->afs_rflush && ((msg >> 16) & 0xffffu) == 0 && t->opcode == OP_BLK_FLUSH)
                   ? (capstone_blk_idle_locked(t->dst_dom_gen) != 0)
                   : 0;
    i64 flags = (idle ? 1 : 0) | (g_afs_frontier_poison ? 2 : 0) | (g_afs_cut1_mask ? 4 : 0);
    return kafs_s_driver_reply_gate(g_tickets, sizeof g_tickets, t, sizeof *t, fo, sizeof *fo,
                                    (i64)msg, flags);
  }
  if (doms[d].dom_id != DOM_FILES || t->dst_dom_id != DOM_FILES || t->req_dom_id == DOM_KERNEL) {
    memset(fo, 0, sizeof *fo);
    return 0;
  }
  const struct cap_fs_grant_row *g =
      kafs_s_is_read(t->opcode) ? cap_fs_grant(t->req_dom_id, t->afs_sid) : 0;
  u32 sr = __atomic_load_n(&doms[d].svc_ready, __ATOMIC_SEQ_CST);
  i64 fg = (afs_is_v21_tpm_mode() ? 1 : 0) | (afs_halted() ? 2 : 0) |
           (__atomic_load_n(&g_afs_cut1_mask, __ATOMIC_ACQUIRE) ? 4 : 0) |
           (__atomic_load_n(&doms[d].ready_ver, __ATOMIC_SEQ_CST) != 0 ? 8 : 0) |
           (sr == 1 ? 16 : 0) | (sr == 0 ? 32 : 0) | (g ? 64 : 0) |
           (g ? (((i64)g->op_mask << 8) | ((i64)g->sink_mask << 16) | ((i64)g->max_cls << 24)) : 0);
  const void *pg = moved_pa ? pa_ptr(moved_pa) : 0;
  i64 rc = kafs_s_reply_gate(&g_afs_meta, sizeof g_afs_meta, AFS_SP_SLICE, AFS_SP_LEN, t, sizeof *t,
                             pg, moved_pa ? 4096 : 0, fo, sizeof *fo, (i64)msg, (i64)desc,
                             (i64)doms[d].dom_gen, fg);
  if (rc == 1) {
    if (afs_writer_frozen_locked(dst_slot, dst, fo->cls, fo->fhwm, fo->sinks)) {
      fo->cls = 0;
      fo->fhwm = 0;
      fo->sinks = 0;
      return AOS_EAGAIN;
    }
    fo->apply = 1;
    return 0;
  }
  return rc;
}

i64 afs_kernel_reply_gate_locked(unsigned d, u64 msg) {
  return kafs_s_kernel_reply_gate(&g_afs_meta, sizeof g_afs_meta, (i64)msg, (i64)doms[d].dom_gen,
                                  (i64)__atomic_load_n(&doms[d].svc_ready, __ATOMIC_SEQ_CST),
                                  afs_halted());
}

void afs_commit_locked(struct reply_ticket *t, const struct afs_fold *fo) {
  AFS_HELD(prov_lock);
  AFS_HELD(frame_lock);
  AFS_HELD(permit_lock);
  u64 fs_gen = 0;
  if (fo->settle_frontier) {
    int fs = find_live_slot_by_dom_id(DOM_FILES);
    if (fs >= 0)
      fs_gen = doms[fs].dom_gen;
  }
  kafs_s_commit(&g_afs_meta, sizeof g_afs_meta, t, t ? (i64)sizeof *t : 0, fo, sizeof *fo,
                (i64)fs_gen);
}

u64 afs_recv_gate_prov_framelocked(unsigned d, const u8 *desc, int *fold_ti) {
  AFS_HELD(prov_lock);
  AFS_HELD(frame_lock);
  AFS_HELD(sched_lock);
  *fold_ti = -1;
  i64 f = kafs_s_recv_find(g_tickets, sizeof g_tickets, doms, sizeof doms, st, ST_LEN, desc, 32, d);
  if (f == 0)
    return 0;
  if (f > 64)
    return (u64)f;
  int ti = (int)(f - 1);
  struct reply_ticket *t = &g_tickets[ti];
  u64 msg = g64(desc, 0), sgen = g64(desc, 16);
  u16 op = (u16)(msg & 0xffffu);
  u64 tag = (msg >> 48) & 0x3fffull;
  u64 now = clock_ns();
  int fs = find_live_slot_by_dom_id(DOM_FILES);
  int fs_ready = (fs >= 0 && __atomic_load_n(&doms[fs].svc_ready, __ATOMIC_SEQ_CST) == 1) ? 1 : 0;
  int grant_ok = 0;
  if (!t->afs_attach && kafs_s_is_mutator(t->opcode)) {
    const struct cap_fs_grant_row *g = cap_fs_grant(t->req_dom_id, t->afs_sid);
    u32 need = (u32)kafs_s_op_need(t->opcode);
    grant_ok = (g != 0 && (g->op_mask & need) == need) ? 1 : 0;
  }
  i64 packed = (i64)(ti & 63) | ((i64)(d & 15u) << 6) | ((i64)op << 10) | ((i64)tag << 26) |
               ((i64)(capstone_afs_halted_schedlocked() != 0) << 40) |
               ((i64)(__atomic_load_n(&g_afs_cut1_mask, __ATOMIC_ACQUIRE) != 0) << 41) |
               ((i64)(fs >= 0) << 42) | ((i64)fs_ready << 43) | ((i64)grant_ok << 44);
  i64 rc = kafs_s_recv_check_ticket(
      t, sizeof *t, g_ticket_slot_ep, sizeof g_ticket_slot_ep, &doms[d], sizeof doms[d],
      &g_afs_meta, sizeof g_afs_meta, AFS_SP_SLICE, AFS_SP_LEN, &g_afs_resv, sizeof g_afs_resv,
      (i64)sgen, (i64)now, fs >= 0 ? (i64)doms[fs].dom_gen : 0, packed);
  if (rc == 1) {
    *fold_ti = ti;
#ifdef CAPSTONE_W1_TESTS
    g_test_recv_held_bits = __atomic_load_n(&sched_lock, __ATOMIC_RELAXED) ? 1u : 0u;
    g_test_recv_seq_gate = __atomic_load_n(&g_test_sched_lock_seq, __ATOMIC_RELAXED);
#endif
    return 0;
  }
  return (u64)rc;
}

void afs_recv_fold_prov_framelocked(unsigned d, int ti, u64 tok) {
  AFS_HELD(prov_lock);
  AFS_HELD(frame_lock);
  AFS_HELD(sched_lock);
  i64 out = kafs_s_recv_fold(&g_tickets[ti], sizeof g_tickets[ti], g_ticket_slot_ep,
                             sizeof g_ticket_slot_ep, &doms[d], sizeof doms[d], ti, (i64)tok,
                             dom_is_live_slot(d));
  if (out & 1)
    cap_merge_prov_locked(d, (u32)((out >> 1) & 0xff), (u32)((out >> 9) & 0xff),
                          (u32)((out >> 17) & 0xff));
#ifdef CAPSTONE_W1_TESTS
  if (__atomic_load_n(&sched_lock, __ATOMIC_RELAXED))
    g_test_recv_held_bits |= 4u;
  if (!capstone_afs_halted_schedlocked())
    g_test_recv_held_bits |= 16u;
  g_test_recv_seq_fold = __atomic_load_n(&g_test_sched_lock_seq, __ATOMIC_RELAXED);
#endif
}

void afs_ticket_expired_framelocked(struct reply_ticket *t) {
  if (t->afs_resv && g_afs_resv.active && g_afs_resv.rtok == t->reply_tok)
    capstone_afs_resv_authority_lost_framelocked();
}

int afs_reap_ticket_framelocked(struct reply_ticket *t, u32 dying_id) {
  i64 rc = kafs_s_reap_ticket(&g_afs_resv, sizeof g_afs_resv, t, sizeof *t, dying_id);
  if (rc & 2)
    capstone_afs_resv_authority_lost_framelocked();
  return (int)(rc & 1);
}

void afs_unread_request_retired_framelocked(u32 dying_id, u64 dying_gen, u64 tok) {
  kafs_s_retire_unread(g_tickets, sizeof g_tickets, g_ticket_slot_ep, sizeof g_ticket_slot_ep,
                       dying_id, (i64)dying_gen, (i64)tok);
}

void afs_blk_reset_framelocked(u64 blk_gen) {
  kafs_s_blk_reset(g_tickets, sizeof g_tickets, g_ticket_slot_ep, sizeof g_ticket_slot_ep,
                   (i64)blk_gen);
  g_afs_frontier_poison = 0;
}

static void afs_resv_install_locked(u64 gen, u32 mask, int ti, u64 rtok, int ws) {
  AFS_HELD(frame_lock);
  AFS_HELD(permit_lock);
  i64 ti_ws = (i64)((u64)(u32)ti | ((u64)(u32)ws << 32));
  kafs_s_resv_install(&g_afs_meta, sizeof g_afs_meta, &g_afs_resv, sizeof g_afs_resv, g_tickets,
                      sizeof g_tickets, AFS_SP_SLICE, AFS_SP_LEN, g_space_mut_owner_gen,
                      sizeof g_space_mut_owner_gen, (i64)gen, mask, ti_ws, (i64)rtok,
                      ws >= 0 ? (i64)doms[ws].dom_gen : 0, (i64)afs_live_blk_gen());
}

static i64 afs_begin_locked(unsigned d, u32 mask, u64 aux) {
  if (aux != 0)
    return AOS_EINVAL;
  i64 pc = kafs_s_resv_precheck(&g_afs_meta, sizeof g_afs_meta, &g_afs_resv, sizeof g_afs_resv,
                                AFS_SP_SLICE, AFS_SP_LEN, (i64)doms[d].dom_gen, mask, afs_halted(),
                                (i64)afs_live_blk_gen());
  if (pc != 0)
    return pc;
  afs_resv_install_locked(doms[d].dom_gen, mask, -1, 0, -1);
  return 0;
}

static i64 afs_plan_locked(unsigned d, u32 mask, const struct afs_mut_plan *p) {
  AFS_HELD(prov_lock);
  u64 gen = doms[d].dom_gen;
  i64 ti = kafs_s_plan_step1(g_tickets, sizeof g_tickets, &g_afs_meta, sizeof g_afs_meta,
                             &g_afs_resv, sizeof g_afs_resv, AFS_SP_SLICE, AFS_SP_LEN, p, sizeof *p,
                             (i64)gen, mask, afs_halted(), (i64)afs_live_blk_gen());
  if (ti < 0)
    return ti;
  const struct reply_ticket *t = &g_tickets[ti];
  const struct cap_fs_grant_row *g = cap_fs_grant(t->req_dom_id, 3);
  int ws = find_live_slot_by_dom_id(t->req_dom_id);
  int nb_busy = (ws >= 0) ? netbroker_dom_tx_active_locked(doms[ws].dom_id, doms[ws].dom_gen) : 0;
  int bump = 0;
#ifdef CAPSTONE_W1_TESTS
  bump = g_test_afs_bump_writer != 0;
#endif
  i64 fg = (ws >= 0 ? 1 : 0) | (g ? 2 : 0) | (nb_busy ? 4 : 0) | (bump ? 8 : 0) |
           (g ? (((i64)g->op_mask << 8) | ((i64)g->sink_mask << 16) | ((i64)g->max_cls << 24)) : 0);
  i64 rc = kafs_s_plan_step2(g_tickets, sizeof g_tickets, &g_afs_meta, sizeof g_afs_meta, p,
                             sizeof *p, t, sizeof *t, ws >= 0 ? &doms[ws] : 0,
                             ws >= 0 ? (i64)sizeof doms[ws] : 0, (i64)clock_ns(), fg);
  if (rc == -1000) {
#ifdef CAPSTONE_W1_TESTS
    g_test_afs_bump_writer = 0;
#endif
    return AOS_ESTALE;
  }
  if (rc != 0)
    return rc;
  afs_resv_install_locked(gen, mask, (int)ti, p->rtok, ws);
  kafs_s_resv_bind_plan(&g_afs_resv, sizeof g_afs_resv, p, sizeof *p);
  return 0;
}

static i64 afs_end_locked(unsigned d, u32 mask, u64 aux) {
  AFS_HELD(frame_lock);
  AFS_HELD(permit_lock);
  u64 gen = doms[d].dom_gen;
  i64 auth_ok =
      (aux != 0 && g_afs_resv.active && g_afs_resv.rtok != 0)
          ? kafs_s_resv_authority_ok(&g_afs_resv, sizeof g_afs_resv, g_tickets, sizeof g_tickets,
                                     doms, sizeof doms, st, ST_LEN, (i64)clock_ns())
          : 1;
  i64 mf = (i64)(mask & 0xffu) | ((i64)(afs_halted() != 0) << 8) | ((i64)(auth_ok != 0) << 9);
  i64 rc = kafs_s_end_commit(&g_afs_meta, sizeof g_afs_meta, &g_afs_resv, sizeof g_afs_resv,
                             g_tickets, sizeof g_tickets, AFS_SP_SLICE, AFS_SP_LEN,
                             g_space_mut_owner_gen, sizeof g_space_mut_owner_gen, (i64)gen,
                             (i64)aux, (i64)afs_live_blk_gen(), mf);
  if (rc == -2) {
    afs_fence_latch_locked(gen);
    return AOS_EPERM;
  }
  if (rc < 0)
    return rc;
#ifdef CAPSTONE_W1_TESTS
  if (rc >= 2 && g_test_afs_expire_after_end) {
    g_test_afs_expire_after_end = 0;
    g_tickets[rc - 2].expires_ns = 1;
  }
#endif
  return 0;
}

static i64 afs_recover_locked(unsigned d, u32 mask) {
  AFS_HELD(frame_lock);
  AFS_HELD(permit_lock);
  return kafs_s_recover(&g_afs_meta, sizeof g_afs_meta, AFS_SP_SLICE, AFS_SP_LEN,
                        (i64)doms[d].dom_gen, mask, g_afs_fence ? 1 : 0, g_afs_cut1_mask ? 1 : 0);
}

int afs_ready_commit_locked(unsigned d, u64 store_gen, const u8 root3[32]) {
  AFS_HELD(frame_lock);
  AFS_HELD(permit_lock);
  u64 gen = doms[d].dom_gen;
  u64 srf = spin_lock_irqsave(&sched_lock);
  i64 fc =
      (g_afs_fence ? 1 : 0) | (__atomic_load_n(&g_afs_cut1_mask, __ATOMIC_SEQ_CST) != 0 ? 2 : 0);
  int ok = (int)kafs_s_ready_commit(
      &g_afs_meta, sizeof g_afs_meta, &g_afs_resv, sizeof g_afs_resv, AFS_SP_SLICE, AFS_SP_LEN,
      g_space_mut_owner_gen, sizeof g_space_mut_owner_gen, root3, 32, (i64)gen, (i64)store_gen, fc);
  if (ok)
    __atomic_store_n(&g_afs_fence, 0, __ATOMIC_SEQ_CST);
  spin_unlock_irqrestore(&sched_lock, srf);
  return ok;
}

i64 afs_ticket_prov(unsigned d, u64 rtok, u64 out_va) {
  if (out_va < U_HEAP || out_va >= U_HEAP_END ||
      sizeof(struct afs_ticket_prov) > U_HEAP_END - out_va)
    return AOS_EINVAL;
  struct afs_ticket_prov o;
  u64 rf = spin_lock_irqsave(&frame_lock);
  i64 rc = kafs_s_ticket_prov_fill(g_tickets, sizeof g_tickets, &o, sizeof o, (i64)doms[d].dom_gen,
                                   (i64)rtok);
  spin_unlock_irqrestore(&frame_lock, rf);
  if (rc != 0)
    return rc;
  return dom_copy_to_user(d, out_va, &o, sizeof o) ? 0 : AOS_EFAULT;
}

i64 afs_policy_info(unsigned d, u64 out_va) {
  if (out_va < U_HEAP || out_va >= U_HEAP_END ||
      sizeof(struct afs_policy_info) > U_HEAP_END - out_va)
    return AOS_EINVAL;
  struct afs_policy_info o;
  kafs_s_policy_info_fill(&o, sizeof o, g_afs_policy_aosp1, 32, g_afs_policy_aosbs1, 32,
                          AFS_POLICY_VERSION, CAP_FS_GRANTS_LEN);
  return dom_copy_to_user(d, out_va, &o, sizeof o) ? 0 : AOS_EFAULT;
}

i64 afs_space_op(unsigned d, u64 op, u64 arg, u64 aux) {
  u32 mask = (u32)kafs_s_space_mask((i64)arg);
  if (mask == 0 || (op == CAP32_OP_SNAPSHOT_SPACE_EPOCH && !(arg >= 1 && arg <= 3)))
    return AOS_EINVAL;
  struct afs_mut_plan plan;
  if (op == CAP32_OP_SPACE_MUT_PLAN &&
      (aux < U_HEAP || aux >= U_HEAP_END || sizeof plan > U_HEAP_END - aux ||
       !dom_copy_from_user(d, &plan, aux, sizeof plan)))
    return AOS_EFAULT;
  spin_lock(&prov_lock);
  u64 rf = spin_lock_irqsave(&frame_lock);
  u64 prf = spin_lock_irqsave(&permit_lock);
  i64 ret = AOS_EINVAL;
  if (op == CAP32_OP_SNAPSHOT_SPACE_EPOCH)
    ret = kafs_s_snapshot_epoch(AFS_SP_SLICE, AFS_SP_LEN, (i64)arg, afs_halted());
  else if (op == CAP32_OP_SPACE_MUT_BEGIN)
    ret = afs_begin_locked(d, mask, aux);
  else if (op == CAP32_OP_SPACE_MUT_PLAN)
    ret = afs_plan_locked(d, mask, &plan);
  else if (op == CAP32_OP_SPACE_MUT_END)
    ret = afs_end_locked(d, mask, aux);
  else
    ret = afs_recover_locked(d, mask);
  if (ret == 0 && arg >= 1 && arg <= 3 && op != CAP32_OP_SPACE_MUT_RECOVER)
    ret = (i64)g_space_epoch[arg];
  spin_unlock_irqrestore(&permit_lock, prf);
  spin_unlock_irqrestore(&frame_lock, rf);
  spin_unlock(&prov_lock);
  return ret;
}

i64 afs_store_fence_op(unsigned d) {
  u64 rf = spin_lock_irqsave(&frame_lock);
  u64 prf = spin_lock_irqsave(&permit_lock);
  afs_fence_latch_locked(doms[d].dom_gen);
  spin_unlock_irqrestore(&permit_lock, prf);
  spin_unlock_irqrestore(&frame_lock, rf);
  return 0;
}

i64 afs_keystore_gate(unsigned d, u64 op) {
  if (op == KS_OP_AOSK_ABORT)
    return 0;
  u64 rf = spin_lock_irqsave(&frame_lock);
  i64 flags =
      (g_afs_fence ? 1 : 0) | (__atomic_load_n(&g_afs_cut1_mask, __ATOMIC_ACQUIRE) != 0 ? 2 : 0);
  u64 now = (g_afs_resv.active &&
             (op == KS_OP_AOSK_RESERVE || op == KS_OP_AOSK_STAGE_ROOT || op == KS_OP_AOSK_COMMIT))
                ? clock_ns()
                : 0;
  i64 rc = kafs_s_keystore_gate(&g_afs_meta, sizeof g_afs_meta, &g_afs_resv, sizeof g_afs_resv,
                                g_tickets, sizeof g_tickets, doms, sizeof doms, st, ST_LEN,
                                (i64)doms[d].dom_gen, (i64)op, (i64)now, flags);
  if (rc == 1) {
    afs_resv_lost_locked(0);
    rc = AOS_EPERM;
  }
  spin_unlock_irqrestore(&frame_lock, rf);
  return rc;
}

static void afs_boot_verify_policy(const u8 *d_aosp1, const u8 *d_aosbs1) {
  u8 h[32];
  if (cap_sha256(CAP_AOSP1_BYTES, (i64)sizeof CAP_AOSP1_BYTES, h, 32, cap_scratch, 512) != 0 ||
      !mem_eq(h, d_aosp1, 32))
    boot_err("ERR_CORRUPT", "aosp1_bytes");
  if (cap_sha256(CAP_AOSBS1_BYTES, (i64)sizeof CAP_AOSBS1_BYTES, h, 32, cap_scratch, 512) != 0 ||
      !mem_eq(h, d_aosbs1, 32))
    boot_err("ERR_CORRUPT", "aosbs1_bytes");
  if (!cap_fs_aosp1_view_ok() || !cap_fs_aosbs1_view_ok())
    boot_err("ERR_CORRUPT", "fs_policy_view");
  memcpy(g_afs_policy_aosp1, d_aosp1, 32);
  memcpy(g_afs_policy_aosbs1, d_aosbs1, 32);
  g_afs_resv.t_idx = -1;
}
