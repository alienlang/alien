/* AlienOS Capstone kernel AlienFS store authority (Section 2.2 of
 * docs/ALIEN-FS-HW-STORAGE-DESIGN.md), included by kcapstone.c in both the release and the test
 * kernel.
 *
 * Pure decision gates, struct validation, table scans, reservation/ticket/reply/provenance/policy
 * checks, and non-atomic state transitions live in MIR-verified freestanding Typed Alien-S leaves
 * (capstone_kafs_s.als, kafs_s_*), as do the wrapper decisions between them: live-domain scans,
 * routing, grant/policy word packing, user-range bounds and Space prechecks
 * (capstone_afs_leaves.aln, kafs_w_*). This file retains all spinlock acquisition/release,
 * AFS_HELD() lock-discipline checks, atomic acquire/release/seq_cst fence & Cut-1 operations,
 * fixed-address and global objects, and external crypto/IPC/kdev/user-copy hooks. Those
 * externally defined objects wait on S3-8a. Layouts and prototypes come from kernel_abi.h /
 * kernel_leaves.h.
 *
 * Lock discipline: g_afs_resv and g_afs_meta are only accessed under frame_lock; transitions that
 * also move Space epochs, the fence or readiness additionally hold permit_lock
 * (strict order prov_lock -> frame_lock -> permit_lock -> sched_lock). */

#define AFS_POLICY_VERSION 1u
#define AFS_SP_SLICE ((u8 *)g_space_epoch)
#define AFS_SP_LEN 36
_Static_assert(sizeof g_space_mut_owner_gen == 32 && AFS_SP_LEN == 36,
               "store authority slices drifted from capstone_kafs_s.als");
/* ABI-LEAF-LAYOUT checks leaf field offsets; this pins what it can't see: table strides and
 * extents, the state word, the moved-page envelope, and the 36-byte Space epoch slice. */
_Static_assert(sizeof(struct dom) == 1256 && sizeof doms == 20096 && ST_DOM(1) == 256 &&
                   D_STATE == 0 && sizeof(struct reply_ticket) == 208 &&
                   sizeof g_tickets == 13312 && sizeof(struct cap_ipc_env) == 72 &&
                   sizeof g_space_epoch == 32 && sizeof kcs.space_needs_reconcile == 4 &&
                   offsetof(struct kcap_state, space_needs_reconcile) ==
                       offsetof(struct kcap_state, space_epoch) + 32,
               "store authority slices drifted from capstone_afs_leaves.aln");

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
#define g_afs_store_gen (g_afs_meta.store_gen)
#define g_afs_recover_id (g_afs_meta.recover_id)
#define g_afs_root3 (g_afs_meta.root3)

static u8 g_afs_fence;
static u32 g_afs_cut1_mask;
u8 g_afs_frontier_poison;
static u8 g_afs_policy_aosp1[32], g_afs_policy_aosbs1[32];
static u8 g_afs_sha_scratch[512];

static inline int afs_is_v21_tpm_mode(void) {
  const struct boot_info_cap *bi = (const struct boot_info_cap *)(uintptr_t)G_BOOT_INFO;
  return (int)kafs_w_tpm_mode(bi, sizeof *bi);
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
  return (u64)kafs_w_live_blk_gen(doms, sizeof doms, st, ST_LEN);
}

void afs_fence_latch_locked(u64 fenced_gen) {
  AFS_HELD(frame_lock);
  AFS_HELD(permit_lock);
  kafs_s_fence_latch(&g_afs_meta, sizeof g_afs_meta, &g_afs_resv, sizeof g_afs_resv, g_tickets,
                     sizeof g_tickets, AFS_SP_SLICE, AFS_SP_LEN, g_space_mut_owner_gen,
                     sizeof g_space_mut_owner_gen, (i64)fenced_gen);
  __atomic_store_n(&g_afs_fence, 1, __ATOMIC_RELEASE);
  int fs = (int)kafs_w_live_slot(doms, sizeof doms, st, ST_LEN, DOM_FILES);
  if (fs >= 0 && __atomic_load_n(&doms[fs].svc_ready, __ATOMIC_SEQ_CST) == 1) {
    __atomic_store_n(&doms[fs].svc_ready, 0, __ATOMIC_SEQ_CST);
    __atomic_add_fetch(&g_svc_inval_epoch, 1, __ATOMIC_SEQ_CST);
  }
}

void afs_cut1_halt(unsigned d, u32 dom_id) {
  i64 action = kafs_w_cut1_action((i64)d, dom_id);
  if (!action)
    return;
  /* A slot the 32-bit mask can't name gives -1, and the emergency fence still goes up. */
  if (action > 0)
    __atomic_or_fetch(&g_afs_cut1_mask, (u32)action, __ATOMIC_SEQ_CST);
  __atomic_store_n(&g_afs_fence, 1, __ATOMIC_SEQ_CST);
#ifdef CAPSTONE_W1_TESTS
  __atomic_store_n(&g_test_afs_cut1_pause, 0, __ATOMIC_RELEASE);
#endif
}

void afs_cut1_latched_locked(unsigned d) {
  AFS_HELD(frame_lock);
  AFS_HELD(permit_lock);
  __atomic_and_fetch(&g_afs_cut1_mask, ~(u32)kafs_w_slot_bit((i64)d), __ATOMIC_SEQ_CST);
}

static void afs_resv_lost_locked(int permit_held) {
  AFS_HELD(frame_lock);
  if (kafs_w_resv_lost(&g_afs_resv, sizeof g_afs_resv) != 2)
    return;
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
  u64 sid = (u64)kafs_w_admit_sid(dst, sizeof *dst, moved_pa ? pa_ptr(moved_pa) : 0,
                                  moved_pa ? 4096 : 0);
  i64 is_ks = kafs_s_is_v21_ks_attach(afs_is_v21_tpm_mode(), doms[d].dom_id, dst->dom_id, opcode,
                                      (i64)msg, (i64)moved_pa,
                                      (i64)__atomic_load_n(&dst->ready_ver, __ATOMIC_SEQ_CST),
                                      (i64)__atomic_load_n(&dst->svc_ready, __ATOMIC_SEQ_CST));
  if (kafs_s_ticket_admit(nt, sizeof *nt, &doms[d], sizeof doms[d], dst, sizeof *dst, &g_afs_meta,
                          sizeof g_afs_meta, &g_afs_resv, sizeof g_afs_resv, AFS_SP_SLICE,
                          AFS_SP_LEN, (i64)msg, opcode, (i64)sid,
                          kafs_w_admit_flags(is_ks, (i64)moved_pa)) == 1)
    kafs_w_mark_digest(nt, sizeof *nt,
                       cap_sha256(pa_ptr(moved_pa) + 72, kafs_w_digest_len((i64)msg),
                                  nt->afs_req_digest, 32, g_afs_sha_scratch,
                                  sizeof g_afs_sha_scratch));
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
  i64 fence = __atomic_load_n(&g_afs_fence, __ATOMIC_ACQUIRE);
  i64 cut1 = __atomic_load_n(&g_afs_cut1_mask, __ATOMIC_ACQUIRE);
  i64 rver = (i64)__atomic_load_n(&dst->ready_ver, __ATOMIC_SEQ_CST);
  i64 srdy = __atomic_load_n(&dst->svc_ready, __ATOMIC_SEQ_CST);
  i64 dof = kafs_w_request_word((i64)d, opcode, commit, afs_is_v21_tpm_mode(), fence, cut1,
                                g_afs_frontier_poison, rver, srdy, (i64)va, (i64)moved_pa);
  u64 now = kafs_w_request_now(&g_afs_resv, sizeof g_afs_resv, opcode) ? clock_ns() : 0;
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
  i64 flags =
      kafs_w_submit_flags(afs_is_v21_tpm_mode(), g_afs_fence, g_afs_cut1_mask,
                          g_afs_frontier_poison);
  u64 now = rtok ? clock_ns() : 0;
  i64 rc = kafs_s_dev_submit(g_tickets, sizeof g_tickets, doms, sizeof doms, st, ST_LEN,
                             &g_afs_meta, sizeof g_afs_meta, &g_afs_resv, sizeof g_afs_resv,
                             (i64)drv_gen, (i64)bop, (i64)sector, (i64)rtok, (i64)now, flags);
  return kafs_w_submit_finish(g_tickets, sizeof g_tickets, out_tok, sizeof *out_tok, out_resv,
                              sizeof *out_resv, out_resv_lost,
                              out_resv_lost ? (i64)sizeof *out_resv_lost : 0, rc, (i64)rtok);
}

void capstone_afs_dev_complete_locked(u64 tok, u64 resv_id, u64 bop, u64 drv_gen, int ok,
                                      int reached_dev) {
  AFS_HELD(frame_lock);
  kafs_s_dev_complete(g_tickets, sizeof g_tickets, &g_afs_meta, sizeof g_afs_meta, &g_afs_resv,
                      sizeof g_afs_resv, (i64)tok, (i64)resv_id, (i64)bop, (i64)drv_gen,
                      kafs_w_complete_flags(ok, reached_dev));
}

int afs_writer_frozen_locked(int dst_slot, const struct dom *dst, u32 hwm, u32 fhwm, u32 sinks) {
  return (int)kafs_s_writer_frozen(&g_afs_resv, sizeof g_afs_resv, dst_slot, dst, sizeof *dst, hwm,
                                   fhwm, sinks);
}

i64 afs_reply_gate_locked(unsigned d, int dst_slot, const struct dom *dst,
                          const struct reply_ticket *t, u64 msg, u64 desc, u64 moved_pa,
                          struct afs_fold *fo) {
  i64 route = kafs_w_reply_route(&doms[d], sizeof doms[d], t, sizeof *t, fo, sizeof *fo, (i64)msg);
  if (route == 0)
    return 0;
  if (route < 3) {
    int idle = route == 2 ? capstone_blk_idle_locked(t->dst_dom_gen) != 0 : 0;
    return kafs_s_driver_reply_gate(
        g_tickets, sizeof g_tickets, t, sizeof *t, fo, sizeof *fo, (i64)msg,
        kafs_w_driver_flags(idle, g_afs_frontier_poison, g_afs_cut1_mask));
  }
  const struct cap_fs_grant_row *g =
      kafs_s_is_read(t->opcode) ? cap_fs_grant(t->req_dom_id, t->afs_sid) : 0;
  u32 sr = __atomic_load_n(&doms[d].svc_ready, __ATOMIC_SEQ_CST);
  /* Explicit snapshots, in the original order. */
  i64 tpm = afs_is_v21_tpm_mode();
  i64 halted = afs_halted();
  i64 cut1 = __atomic_load_n(&g_afs_cut1_mask, __ATOMIC_ACQUIRE);
  i64 rver = (i64)__atomic_load_n(&doms[d].ready_ver, __ATOMIC_SEQ_CST);
  i64 fg = kafs_w_reply_flags(g, g ? (i64)sizeof *g : 0, tpm, halted, cut1, rver, sr);
  const void *pg = moved_pa ? pa_ptr(moved_pa) : 0;
  i64 rc = kafs_s_reply_gate(&g_afs_meta, sizeof g_afs_meta, AFS_SP_SLICE, AFS_SP_LEN, t, sizeof *t,
                             pg, moved_pa ? 4096 : 0, fo, sizeof *fo, (i64)msg, (i64)desc,
                             (i64)doms[d].dom_gen, fg);
  if (rc == 1)
    return kafs_w_reply_finish(fo, sizeof *fo,
                               afs_writer_frozen_locked(dst_slot, dst, fo->cls, fo->fhwm,
                                                        fo->sinks));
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
  kafs_s_commit(&g_afs_meta, sizeof g_afs_meta, t, t ? (i64)sizeof *t : 0, fo, sizeof *fo,
                kafs_w_commit_fs_gen(fo, sizeof *fo, doms, sizeof doms, st, ST_LEN));
}

u64 afs_recv_gate_prov_framelocked(unsigned d, const u8 *desc, int *fold_ti) {
  AFS_HELD(prov_lock);
  AFS_HELD(frame_lock);
  AFS_HELD(sched_lock);
  *fold_ti = -1;
  i64 f = kafs_s_recv_find(g_tickets, sizeof g_tickets, doms, sizeof doms, st, ST_LEN, desc, 32, d);
  int ti = (int)kafs_w_recv_index(f);
  if (ti < 0)
    return (u64)f;
  struct reply_ticket *t = &g_tickets[ti];
  u64 now = clock_ns();
  int fs = (int)kafs_w_live_slot(doms, sizeof doms, st, ST_LEN, DOM_FILES);
  i64 fs_sr = fs >= 0 ? __atomic_load_n(&doms[fs].svc_ready, __ATOMIC_SEQ_CST) : 0;
  int grant_ok = 0;
  if (kafs_w_recv_grant_wanted(t, sizeof *t, kafs_s_is_mutator(t->opcode))) {
    const struct cap_fs_grant_row *g = cap_fs_grant(t->req_dom_id, t->afs_sid);
    grant_ok = (int)kafs_w_recv_grant_ok(g, g ? (i64)sizeof *g : 0,
                                         (i64)(u32)kafs_s_op_need(t->opcode));
  }
  i64 halted = capstone_afs_halted_schedlocked();
  i64 cut1 = __atomic_load_n(&g_afs_cut1_mask, __ATOMIC_ACQUIRE);
  i64 packed = kafs_w_recv_word(desc, 32, ti, (i64)d, halted, cut1, fs, fs_sr, grant_ok);
  i64 rc = kafs_s_recv_check_ticket(
      t, sizeof *t, g_ticket_slot_ep, sizeof g_ticket_slot_ep, &doms[d], sizeof doms[d],
      &g_afs_meta, sizeof g_afs_meta, AFS_SP_SLICE, AFS_SP_LEN, &g_afs_resv, sizeof g_afs_resv,
      kafs_w_recv_sgen(desc, 32), (i64)now, kafs_w_dom_gen(doms, sizeof doms, fs), packed);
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
  if (kafs_w_ticket_expired(&g_afs_resv, sizeof g_afs_resv, t, sizeof *t))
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
  kafs_s_resv_install(&g_afs_meta, sizeof g_afs_meta, &g_afs_resv, sizeof g_afs_resv, g_tickets,
                      sizeof g_tickets, AFS_SP_SLICE, AFS_SP_LEN, g_space_mut_owner_gen,
                      sizeof g_space_mut_owner_gen, (i64)gen, mask, kafs_w_install_word(ti, ws),
                      (i64)rtok, kafs_w_dom_gen(doms, sizeof doms, ws), (i64)afs_live_blk_gen());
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
  int ws = (int)kafs_w_live_slot(doms, sizeof doms, st, ST_LEN, t->req_dom_id);
  int nb_busy = (ws >= 0) ? netbroker_dom_tx_active_locked(doms[ws].dom_id, doms[ws].dom_gen) : 0;
  int bump = 0;
#ifdef CAPSTONE_W1_TESTS
  bump = g_test_afs_bump_writer != 0;
#endif
  i64 fg = kafs_w_plan_flags(g, g ? (i64)sizeof *g : 0, ws, nb_busy, bump);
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
  i64 auth_ok = kafs_w_end_auth_wanted(&g_afs_resv, sizeof g_afs_resv, (i64)aux)
                    ? kafs_s_resv_authority_ok(&g_afs_resv, sizeof g_afs_resv, g_tickets,
                                               sizeof g_tickets, doms, sizeof doms, st, ST_LEN,
                                               (i64)clock_ns())
                    : 1;
  i64 mf = kafs_w_end_word(mask, afs_halted(), auth_ok);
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
  if (kafs_w_expire_after_end(g_tickets, sizeof g_tickets, rc, g_test_afs_expire_after_end))
    g_test_afs_expire_after_end = 0;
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
  i64 fence = g_afs_fence;
  i64 cut1 = __atomic_load_n(&g_afs_cut1_mask, __ATOMIC_SEQ_CST);
  i64 fc = kafs_w_halt_flags(fence, cut1);
  int ok = (int)kafs_s_ready_commit(
      &g_afs_meta, sizeof g_afs_meta, &g_afs_resv, sizeof g_afs_resv, AFS_SP_SLICE, AFS_SP_LEN,
      g_space_mut_owner_gen, sizeof g_space_mut_owner_gen, root3, 32, (i64)gen, (i64)store_gen, fc);
  if (ok)
    __atomic_store_n(&g_afs_fence, 0, __ATOMIC_SEQ_CST);
  spin_unlock_irqrestore(&sched_lock, srf);
  return ok;
}

i64 afs_ticket_prov(unsigned d, u64 rtok, u64 out_va) {
  if (!kafs_w_user_range_ok((i64)out_va, (i64)sizeof(struct afs_ticket_prov)))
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
  if (!kafs_w_user_range_ok((i64)out_va, (i64)sizeof(struct afs_policy_info)))
    return AOS_EINVAL;
  struct afs_policy_info o;
  kafs_s_policy_info_fill(&o, sizeof o, g_afs_policy_aosp1, 32, g_afs_policy_aosbs1, 32,
                          AFS_POLICY_VERSION, CAP_FS_GRANTS_LEN);
  return dom_copy_to_user(d, out_va, &o, sizeof o) ? 0 : AOS_EFAULT;
}

i64 afs_space_op(unsigned d, u64 op, u64 arg, u64 aux) {
  u32 mask = (u32)kafs_s_space_mask((i64)arg);
  struct afs_mut_plan plan;
  i64 pre = kafs_w_space_precheck((i64)op, (i64)arg, mask, (i64)aux, (i64)sizeof plan);
  if (pre < 0)
    return pre;
  if (pre == 1 && !dom_copy_from_user(d, &plan, aux, sizeof plan))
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
  ret = kafs_w_space_result(AFS_SP_SLICE, AFS_SP_LEN, ret, (i64)arg, (i64)op);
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
  i64 fence = g_afs_fence;
  i64 cut1 = __atomic_load_n(&g_afs_cut1_mask, __ATOMIC_ACQUIRE);
  i64 flags = kafs_w_halt_flags(fence, cut1);
  u64 now = kafs_w_keystore_now(&g_afs_resv, sizeof g_afs_resv, (i64)op) ? clock_ns() : 0;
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
  kafs_w_boot_policy(g_afs_policy_aosp1, sizeof g_afs_policy_aosp1, g_afs_policy_aosbs1,
                     sizeof g_afs_policy_aosbs1, &g_afs_resv, sizeof g_afs_resv, d_aosp1, 32,
                     d_aosbs1, 32);
}
