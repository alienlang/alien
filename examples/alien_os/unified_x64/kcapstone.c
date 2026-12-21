/* AlienOS Capstone Wave-1/2/3/V2.1 Kernel Core: Boot Stage 1 verified loader, certified domain
 * spawn, FloorPort anti-rollback, Dekker SYS_SVC_READY, IpcDesc32 + ReplyTicket IPC with lazy
 * U_MOVE, and Two-Cut SMP Quiescence Reaper around MIR-verified Typed Alien-S leaves. */
#include "kcapstone.h"
#include "capstone_policy_tables.h"
#include "kkeystore.h"
#include "ktpm.h"
#if defined(CAPSTONE_PQ_STAGE1) && (CAPSTONE_PQ_STAGE1 != 0)
#include "cap_mldsa65_verify.h"
#define CAP_PQ_STAGE1_ACTIVE 1
#else
#define CAP_PQ_STAGE1_ACTIVE 0
#endif

#define CAP_SLOT_A_CAP 2097152ull
#define CAP_MAX_SNAPS 8u
#define CAP_MAX_SNAP_FRAMES 64u
#define CAP_REAPER_Q_CAP 32u
#define CAP_SHOOT_TIMEOUT_NS 1000000000ull
#define FLOOR_MMIO ((u8 *)(uintptr_t)G_FLOOR_MMIO)

struct cap_snapshot {
  int valid;
  u32 dom_id;
  u64 len, nframes, frames[CAP_MAX_SNAP_FRAMES];
};
struct reaper_item {
  u32 slot, res;
  u64 dom_gen;
};
struct s1_ws {
  u8 aosu1_buf[65608], aosc_buf[8192], sec0[512], aosc_rel[32], aosu1_hash[32], aost_k[96],
      pdigs[384], s1w[968];
  u64 ba_out[27];
  u8 bh[216];
  u64 ctx[48];
  u8 sig_buf[55296], verify_buf[266248];
  u64 ext[8];
};
_Static_assert(
    sizeof(struct s1_ws) == 398248 && offsetof(struct s1_ws, ext) == 398184 &&
        offsetof(struct s1_ws, aosc_buf) == 65608 && offsetof(struct s1_ws, sec0) == 73800 &&
        offsetof(struct s1_ws, aosc_rel) == 74312 && offsetof(struct s1_ws, aosu1_hash) == 74344 &&
        offsetof(struct s1_ws, aost_k) == 74376 && offsetof(struct s1_ws, s1w) == 74856 &&
        offsetof(struct s1_ws, ba_out) == 75824 && offsetof(struct s1_ws, bh) == 76040 &&
        offsetof(struct s1_ws, ctx) == 76256 && offsetof(struct s1_ws, sig_buf) == 76640 &&
        offsetof(struct s1_ws, verify_buf) == 131936 && sizeof(struct cap_snapshot) == 536 &&
        offsetof(struct cap_snapshot, frames) == 24 && sizeof(struct reaper_item) == 16 &&
        sizeof(struct percpu) == 256 && offsetof(struct percpu, sysret_fast) == 216 &&
        offsetof(struct percpu, sysret_slow) == 224 && CTX_BYTES == 176 && F_RAX == 14 &&
        F_RDX == 11 && G_DMA_USER_FRAMES == 768u && DOM_ALIEN_PIC == 6u && END_EXIT == 1 &&
        CAP_SLOTS == 32 && offsetof(struct dom, ipc_wait) == 92 && DS_BLOCKED == 4 &&
        sizeof CAP_SVC_TABLE == 280 && sizeof CAP_POLICY_C5_SUMMARY == 72 &&
        sizeof(struct cap_c5_policy_row) == 12 && CAP_THR_RELEASE == 1u && CAP_TRUST_EPOCH == 1u &&
        CAP_DEVICE_CLASS == 0x43415031u && CAP_TIER == 6u && CAP_GPU == 11 && CAP_INP == 12 &&
        CAP_KEYSTORE == 14 && DOM_INIT == 2u && DOM_BLK_DRV == 40u,
    "kcapstone ABI mismatch with capstone_kcap{4,5,6,7,8}_leaves.aln");

/* ---- Capstone global state (defaults initialized in kcap8_s1_boot_fsm on Stage-1 entry) ---- */
volatile u32 lifecycle_lock, permit_lock, prov_lock, shoot_lock;
_Alignas(8) struct kcap_state kcs = {.init_slot = -1, .boot_id = 1};
#define g_health_state (kcs.health_state)
#define g_svc_inval_epoch (kcs.svc_inval_epoch)
#define g_aosu1_svn (kcs.aosu1_svn)
#define g_multi_caller (kcs.multi_caller)
#define g_ev_m_gen (kcs.ev_m_gen)
#define g_next_consent_tid (kcs.next_consent_tid)
#define g_deferred_files_slot (kcs.deferred_files_slot)
#define g_blk_inflight_r3_write (kcs.blk_inflight_r3_write)
#define g_blk_inflight_r3_flush (kcs.blk_inflight_r3_flush)

u8 g_cap32_tbl[CAP32_LEN] __attribute__((aligned(64)));
struct consent_bind g_consent_bind[32];
static struct consent_ticket g_consent_tickets[CONSENT_TICKET_CAP];
static u64 g_space_mut_owner_gen[4];
static struct cap_snapshot g_snaps[CAP_MAX_SNAPS];
struct reply_ticket g_tickets[REPLY_TICKET_CAP];
u64 g_ticket_slot_ep[REPLY_TICKET_CAP];
static struct reaper_item g_reaper_q[CAP_REAPER_Q_CAP];
static volatile u32 g_reaper_lock;
static _Alignas(8) struct s1_ws s1;
static u8 cap_scratch[8192];
static u8 g_reap_buf[536] __attribute__((aligned(8)));
#if CAP_PQ_STAGE1_ACTIVE
static u64 g_pq_verify_cycles, g_pq_verify_count;
#endif

#ifdef CAPSTONE_W1_TESTS
static int g_test_svc_ready_kill_slot = -1, g_test_svc_ready_post_store_kill_slot = -1;
static int g_test_revoke_before_step3 = -1, g_test_spawn_parked, g_test_spawn_cut1_kill_slot = -1;
static u64 g_test_hst[6];
#define g_test_files_cut_flush (g_test_hst[0])
#define g_test_files_fail_flush (g_test_hst[1])
#define g_test_files_cut_mask (g_test_hst[2])
#define g_test_afs_picker_bump (g_test_hst[3])
#define g_test_v21_ks_cut_op (g_test_hst[4])
#define g_test_v21_ks_fail_op (g_test_hst[5])
static u32 g_test_afs_picker_reqs, g_test_recv_held_bits;
static int g_test_afs_bump_writer, g_test_afs_expire_after_end, g_test_spawn_saw_dying_before_inval;
static volatile int g_test_afs_cut1_pause, g_test_afs_cut1_entered, g_test_afs_cut1_slot = -1,
                                                                    g_test_recv_ser_slot = -1;
static volatile u64 g_test_sched_lock_seq, g_b3_pf_start_ns;
static u64 g_test_recv_seq_gate, g_test_recv_seq_map, g_test_recv_seq_fold;
static volatile int g_b3_pf_watch_slot = -1, g_v21_init_saw_files_ready, g_test_force_tlb_fail;
static i64 g_v21_reg_id;
volatile int g_lifecycle_lock_owner = -1;
static inline void test_spin_unlock(volatile u32 *l) {
  if (l == &sched_lock)
    __atomic_add_fetch(&g_test_sched_lock_seq, 1, __ATOMIC_RELAXED);
  spin_unlock(l);
}
static inline void test_spin_unlock_irqrestore(volatile u32 *l, u64 rf) {
  test_spin_unlock(l);
  if (rf & 0x200ull)
    __asm__ volatile("sti" ::: "memory");
}
#define spin_unlock(l) test_spin_unlock(l)
#define spin_unlock_irqrestore(l, rf) test_spin_unlock_irqrestore((l), (rf))
static inline void cap_lc_lock(void) {
  spin_lock(&lifecycle_lock);
  __atomic_store_n(&g_lifecycle_lock_owner, (int)cpu_id(), __ATOMIC_RELEASE);
}
static inline void cap_lc_unlock(void) {
  __atomic_store_n(&g_lifecycle_lock_owner, -1, __ATOMIC_RELEASE);
  spin_unlock(&lifecycle_lock);
}
static i64 k4_test(void *a, i64 alen, void *b, i64 blen, u64 x, u64 y, u64 op) {
  u64 c[3] = {x, y, op};
  return kcap_test_all_op((u8 *)a, alen, (u8 *)b, blen, (u8 *)c, sizeof c);
}
void afs_test_cut1_pause_wait(void) {
  if (!__atomic_load_n(&g_test_afs_cut1_pause, __ATOMIC_ACQUIRE))
    return;
  __atomic_add_fetch(&g_test_afs_cut1_entered, 1, __ATOMIC_SEQ_CST);
  int slot = __atomic_exchange_n(&g_test_afs_cut1_slot, -1, __ATOMIC_SEQ_CST);
  if (slot >= 0) {
    u64 srf = spin_lock_irqsave(&sched_lock);
    (void)k4_test(st, ST_LEN, 0, 0, (u64)slot, 0, 3);
    spin_unlock_irqrestore(&sched_lock, srf);
    for (unsigned k = 1; k < ncpu; ++k)
      kick_cpu(k);
  }
  for (u64 t0 = rdtsc(); __atomic_load_n(&g_test_afs_cut1_pause, __ATOMIC_ACQUIRE) &&
                         rdtsc() - t0 < 2000ull * tsc_khz;)
    __asm__ volatile("pause" ::: "memory");
}
#else
static inline void cap_lc_lock(void) { spin_lock(&lifecycle_lock); }
static inline void cap_lc_unlock(void) { spin_unlock(&lifecycle_lock); }
#endif

static i64 k4_misc2(void *a, i64 alen, void *b, i64 blen, u64 x, u64 y, u64 op) {
  u64 c[3] = {x, y, op};
  return kcap5_misc_op((u8 *)a, alen, (u8 *)b, blen, (u8 *)c, sizeof c);
}
static inline u64 cap_rdtsc_ser(void) {
  __asm__ volatile("lfence" ::: "memory");
  u64 v = rdtsc();
  __asm__ volatile("lfence" ::: "memory");
  return v;
}
static inline u8 *pa_ptr(u64 pa) { return (u8 *)(uintptr_t)pa; }
static inline u8 *caps_of(unsigned d) { return caps_all + d * CAPS_DOM; }
static inline u64 cap_bi_flags(void) {
  return ((const struct boot_info_cap *)(uintptr_t)G_BOOT_INFO)->flags;
}
#ifdef CAPSTONE_W1_TESTS
static inline u32 floor_rd32(u32 off) { return *(volatile u32 *)(uintptr_t)(G_FLOOR_MMIO + off); }
static inline void floor_wr32(u32 off, u32 v) {
  *(volatile u32 *)(uintptr_t)(G_FLOOR_MMIO + off) = v;
}
#endif
static _Noreturn void boot_err(const char *err, const char *reason) {
  print("CAPSTONE_BOOT_ERR err=");
  print(err);
  print(" reason=");
  print(reason);
  print("\n");
  poweroff(1);
}
static _Noreturn void boot_err_id(i64 eid) {
  u8 buf[128];
  i64 n = k4_misc2(buf, sizeof buf, 0, 0, (u64)eid, 0, 60);
  if (n > 0)
    uart_write((const char *)buf, (size_t)n);
  poweroff(1);
}
int cap_mem_eq(const u8 *a, const u8 *b, u64 n) {
  return k4_misc2((void *)a, (i64)n, (void *)b, (i64)n, n, 0, 33) == 1;
}
int cap_dom_is_live_slot(unsigned s) {
  return kcore_leaf_dom_table_op((u8 *)doms, sizeof doms, st, ST_LEN, 3, (i64)s) == 1;
}
int cap_find_live_slot_by_dom_id(u32 dom_id) {
  return (int)k4_misc2(doms, sizeof doms, st, ST_LEN, dom_id, 0, 108);
}
#define mem_eq cap_mem_eq
#define rd_u16 cap_rd_u16
#define dom_is_live_slot cap_dom_is_live_slot
#define find_live_slot_by_dom_id cap_find_live_slot_by_dom_id
static u64 cap_live_mask(void) { return (u64)k4_misc2(doms, sizeof doms, st, ST_LEN, 0, 0, 103); }

i64 cap_tlb_shoot_sync(u32 mask, u64 va) {
  u64 rfl;
  __asm__ volatile("pushfq; pop %0" : "=r"(rfl));
  __asm__ volatile("sti" ::: "memory");
  spin_lock(&shoot_lock);
  i64 seq = tlb_shoot(mbox, MBOX_LEN, LAPIC, LAPIC_LEN, (i64)mask, (i64)va), tw = -1;
  if (seq >= 0) {
    for (u64 dl = clock_ns() + CAP_SHOOT_TIMEOUT_NS; tw < 0 && clock_ns() < dl;)
      tw = tlb_wait(mbox, MBOX_LEN, (i64)mask, seq, 200000);
  }
  spin_unlock(&shoot_lock);
  if (!(rfl & 0x200ull))
    __asm__ volatile("cli" ::: "memory");
  return tw;
}
int cap_tlb_shoot_dom(unsigned slot, u64 va) {
  unsigned me = cpu_id();
  u32 m =
      ncpu > 1
          ? ((slot < ST_ND ? __atomic_load_n(&doms[slot].loaded_cpu_mask, __ATOMIC_ACQUIRE) : ~0u) &
             ((1u << ncpu) - 1u) & ~(1u << me))
          : 0;
  if (!m)
    return 0;
  int pt = slot >= ST_ND ? __atomic_exchange_n(&percpu[me].timer_on, 0, __ATOMIC_ACQ_REL) : 0;
  int to = cap_tlb_shoot_sync(m, va) < 0;
  if (slot >= ST_ND)
    __atomic_store_n(&percpu[me].timer_on, pt, __ATOMIC_RELEASE);
  if (to)
    print("CAPSTONE_TLB_WAIT_TIMEOUT tlb_wait\n");
  return to;
}

#include "kcapstone_afs.inc"

void cap_merge_prov_locked(unsigned slot, u32 hwm, u32 fhwm, u32 sinks) {
  if (slot >= ST_ND)
    return;
  if (afs_writer_frozen_locked((int)slot, &doms[slot], hwm, fhwm, sinks & 63u))
    g_afs_resv.prov_broken = 1;
  u64 c[4] = {slot, hwm | ((u64)fhwm << 32), sinks, 31};
  (void)kcap5_misc_op((u8 *)doms, sizeof doms, 0, 0, (u8 *)c, sizeof c);
}
struct aosb1_par_ctx {
  const u8 *buf;
  u64 len, nchunks;
  u8 (*cids)[32];
  volatile u64 next_idx;
  volatile int err;
};
static u8 cap_merkle_scratch[MAX_CPUS][512];
static void aosb1_merkle_worker(unsigned cpu, void *arg) {
  struct aosb1_par_ctx *ctx = (struct aosb1_par_ctx *)arg;
  u8 *sc = cap_merkle_scratch[cpu < MAX_CPUS ? cpu : 0];
  for (u64 i; (i = __atomic_fetch_add(&ctx->next_idx, 1, __ATOMIC_RELAXED)) < ctx->nchunks;) {
    u64 off = i * 4096ull, clen = ctx->len - off < 4096ull ? ctx->len - off : 4096ull;
    if (cap_aosb1_leaf(ctx->buf + off, (i64)clen, ctx->cids[i], 32, sc, 512) != 0)
      __atomic_store_n(&ctx->err, 1, __ATOMIC_RELAXED);
  }
}
static int aosb1_merkle_cid(const u8 *buf, u64 len, u8 out[32]) {
  static u8 cids[64][32];
  if (len == 0)
    return cap_aosb1_leaf(buf, 0, out, 32, cap_scratch, 512) == 0;
  u64 nc = (len + 4095ull) / 4096ull;
  if (nc > 64)
    return 0;
  struct aosb1_par_ctx ctx = {buf, len, nc, cids, 0, 0};
  if (nc >= 16 && ncpu > 1)
    stage1_par_run(aosb1_merkle_worker, &ctx);
  else
    aosb1_merkle_worker(0, &ctx);
  if (ctx.err)
    return 0;
  return nc == 1 ? (memcpy(out, cids[0], 32), 1)
                 : (cap_aosb1_node(cids, (i64)(nc * 32ull), out, 32, cap_scratch, 512) == 0);
}

static i64 cap_run_fsm(u64 fid, u64 d, const u64 args[6], u64 *f, const u8 *ext_buf, u64 *out20);
static void kick_idle_cpus(void) {
  unsigned me = cpu_id();
  for (unsigned c = 0; c < ncpu; ++c)
    if (c != me && (i64)g64(st, ST_CPU(c) + P_CUR) < 0)
      kick_cpu(c);
}
static void cap_scrub_free_batch(const u64 *pas, i64 n, int is_dma) {
  if (n <= 0)
    return;
  for (i64 i = 0; i < n; ++i)
    if (pas[i])
      memset(pa_ptr(pas[i]), 0, PG);
  u64 rf = spin_lock_irqsave(&frame_lock);
  for (i64 i = 0; i < n; ++i)
    if (pas[i])
      (void)kpool_op(is_dma, 1, 0, pas[i], 0);
  spin_unlock_irqrestore(&frame_lock, rf);
}
static i64 cap_fsm(u64 fid, u64 d, u64 a0, u64 a1, u64 *f, const u8 *ext) {
  u64 args[6] = {a0, a1};
  return cap_run_fsm(fid, d, args, f, ext, 0);
}
static i64 spawn_from_snapshot(u32 dom_id, int parent_slot) {
  return cap_fsm(14u, dom_id, (u64)(i64)parent_slot, 0, 0, 0);
}

/* ---- Wakes, timer tick & Two-Cut SMP Quiescence Reaper ---- */
void cap_wake_slot_under_framelock(unsigned s) { (void)cap_fsm(15u, s, 3u, 0, 0, 0); }
void capstone_inp_wake_slot(unsigned slot) { (void)cap_fsm(15u, slot, 4u, 0, 0, 0); }
void capstone_timer_tick(void) { (void)cap_fsm(10u, 0, 0, 0, 0, 0); }
void capstone_cut1_fault(u64 *f, unsigned c, u64 vec) {
  u64 cr2 = 0, pf_ns = 0;
  __asm__ volatile("mov %%cr2, %0" : "=r"(cr2));
#ifdef CAPSTONE_W1_TESTS
  u64 pfc[5] = {cap_rdtsc_ser(), (u64)(c < MAX_CPUS ? g_ap_tsc_offset_cyc[c] : 0), boot_tsc,
                tsc_khz, 2};
  pf_ns = (u64)kcap_test_all_op(0, 0, 0, 0, (u8 *)pfc, sizeof pfc);
#endif
  u64 args[6] = {vec, cr2, f[F_RIP], pf_ns};
  (void)cap_run_fsm(18u, c, args, f, 0, 0);
}
int capstone_reaper_step(void) { return (int)cap_fsm(7u, 0, 0, 0, 0, 0); }

#ifdef CAPSTONE_W1_TESTS
static void cut1_end_locked(unsigned d, int why, int code) {
  (void)cap_fsm(11u, d, (u64)(i64)why, (u64)(i64)code, 0, 0);
}
static int capstone_try_finish_deferred_files(void) { return (int)cap_fsm(13u, 0, 0, 0, 0, 0); }
static void rebind_files_blk_cap_locked(unsigned blk_slot) {
  int ps = find_live_slot_by_dom_id(DOM_PROBE);
  if (ps >= 0)
    cap_mint(caps_of((unsigned)ps), CAPS_DOM, objs, OBJS_LEN,
             (i64)(CAP_EP_BLK_DRV | ((u64)OBJ_DOM(blk_slot) << 32)), AOS_R_SEND);
}
static int ipc_wait_transition_sched_locked(unsigned d) {
  if (!dom_is_live_slot(d))
    return 0;
  doms[d].ipc_wait = 1;
  sched_set(st, ST_LEN, d, DS_BLOCKED);
  return 1;
}
static void v21_cut1_fault(unsigned slot) {
  u64 srf = spin_lock_irqsave(&sched_lock);
  cut1_end_locked(slot, END_FAULT, -1);
  spin_unlock_irqrestore(&sched_lock, srf);
}
static i64 cap_test_apply_sys_hook(unsigned d, u64 *f, i64 kind);
#endif

_Static_assert(sizeof doms == 20096 && sizeof caps_all == 16384 && sizeof objs == 1024 &&
                   sizeof g_tickets == 13312 && sizeof g_ticket_slot_ep == 512 &&
                   sizeof frame_owner == 4096 && sizeof dma_owner == 768 && sizeof kcs == 336 &&
                   sizeof g_cap32_tbl == 1024 && sizeof g_consent_bind == 3584 &&
                   sizeof g_consent_tickets == 2560 && sizeof g_reaper_q == 512 &&
                   sizeof g_snaps == 4288 && sizeof CAP_SVC_TABLE == 280 &&
                   sizeof CAP_POLICY_C5_SUMMARY == 72 && sizeof percpu == 1024 &&
                   sizeof g_reap_buf == 536 && G_FLOOR_MMIO == 0xd0004000u &&
                   G_FLOOR_MMIO_SIZE == 256u && offsetof(struct dom, pt) == 24,
               "cap_bp / kcap7_tab_desc table sizes and offsets mismatch");

static inline u8 *cap_bp(u64 *f, u64 *vm, u64 b, u64 off) {
  static u8 *const base[19] = {0,
                               (u8 *)doms,
                               st,
                               caps_all,
                               objs,
                               (u8 *)g_tickets,
                               (u8 *)g_ticket_slot_ep,
                               frame_owner,
                               dma_owner,
                               (u8 *)&kcs,
                               g_cap32_tbl,
                               (u8 *)g_consent_bind,
                               (u8 *)g_consent_tickets,
                               (u8 *)g_reaper_q,
                               (u8 *)g_snaps,
                               (u8 *)CAP_SVC_TABLE,
                               (u8 *)CAP_POLICY_C5_SUMMARY,
                               (u8 *)percpu,
                               g_reap_buf};
  return b == 21   ? pa_ptr(off)
         : b == 20 ? ((u8 *)vm + off)
         : b == 19 ? ((u8 *)f + off)
         : b       ? (base[b] + off)
                   : 0;
}

/* ---- Unified Ring-0 Capstone FSM Trampoline (driven by kcap8_fsm_step) ---- */
static i64 cap_run_fsm(u64 fid, u64 d, const u64 args[6], u64 *f, const u8 *ext_buf, u64 *out20) {
  static volatile u32 *const locks[7] = {&sched_lock,     &frame_lock, &permit_lock,  &prov_lock,
                                         &lifecycle_lock, &print_lock, &g_reaper_lock};
  static u64 g_cap_vm[MAX_CPUS][4][496];
  static volatile u32 g_cap_sp[MAX_CPUS];
  unsigned me = cpu_id();
  u32 sp = __atomic_fetch_add(&g_cap_sp[me], 1, __ATOMIC_ACQ_REL);
  if (sp >= 4u)
    panic("capstone fsm ring overflow");
  u64 *vm = g_cap_vm[me][sp];
  memset(vm, 0, 496 * 8);
  vm[0] = fid;
  vm[2] = d;
  if (args)
    memcpy(vm + 10, args, 6 * 8);
  u64 lrf[21] = {0};
  struct afs_fold ipc_fo = {0};
#ifdef CAPSTONE_W1_TESTS
  int tks_save = -1;
  i64 tpst_save = 0;
  vm[369] = g_test_spawn_parked ? DS_BLOCKED : DS_RUNNABLE;
#else
  vm[369] = DS_RUNNABLE;
#endif
  vm[366] = cap_bi_flags();
  vm[367] = ((xcr0_val & 4) ? AOS_HW_AVX : 0) | (xsave_mode ? AOS_HW_XSAVE : 0);
  vm[368] = (1u << ncpu) - 1u;
  vm[389] = ncpu;
  vm[403] = me;
  for (i64 act; (act = kcap8_fsm_step((u8 *)&kcs, sizeof kcs, (u8 *)doms, sizeof doms, (u8 *)vm,
                                      496 * 8)) != 0;) {
    if (act == 99)
      continue;
    u64 a0 = vm[4], a1 = vm[5], a2 = vm[6], a3 = vm[7], a4 = vm[8], a5 = vm[9];
    u64 *dlrf = lrf + vm[360] * 7;
    if (act == 1 || act == 2) {
      if (a0 == 4) {
        if (act == 1)
          cap_lc_lock();
        else
          cap_lc_unlock();
      } else if (a1) {
        if (act == 1)
          lrf[a2] = spin_lock_irqsave(locks[a0]);
        else
          spin_unlock_irqrestore(locks[a0], lrf[a2]);
      } else {
        if (act == 1)
          spin_lock(locks[a0]);
        else
          spin_unlock(locks[a0]);
      }
    } else if (act == 3) {
      u8 *pa = cap_bp(f, vm, vm[380], vm[381]), *pb = cap_bp(f, vm, vm[383], vm[384]),
         *pc = cap_bp(f, vm, vm[386], vm[387]);
      vm[3] = (u64)(vm[379] ? kc4_core_op(pa, (i64)vm[382], pb, (i64)vm[385], pc, (i64)vm[388])
                            : kcap5_misc_op(pa, (i64)vm[382], pb, (i64)vm[385], pc, (i64)vm[388]));
    } else if (act == 11) {
      if (a0 <= 1)
        memcpy(a0 ? (u8 *)f : (u8 *)(vm + 312), a0 ? (u8 *)(vm + 312) : (u8 *)f, CTX_BYTES);
      else if (a0 == 2 || a0 == 4) {
        f[F_RAX] = a1;
        if (a0 == 4) {
          f[F_RDX] = a2;
          vm[3] = 0;
        }
      } else
        f[F_RDX] = OUTCOME_CLEAN_NONE;
    } else if (act == 12) {
      u64 boff = a5 & ((1ull << 62) - 1ull);
      vm[3] = (u64)kdev_dir(a0, a1, a2, a3, a4, boff ? ((u8 *)vm + boff) : 0,
                            (a5 >> 62) ? &dlrf[0] : 0);
    } else if (act == 13)
      vm[3] = (u64)kkeystore_op(a0, a1, a2, a3 ? (const u8 *)pa_ptr(a3) : 0);
    else if (act == 4)
      vm[3] = (u64)(a0 ? dom_copy_to_user((unsigned)a1, a2, (u8 *)vm + a3, a4)
                       : dom_copy_from_user((unsigned)a1, (u8 *)vm + a3, a2, a4));
    else if (act == 5)
      vm[3] = clock_ns();
    else if (act == 6) {
      if (a0 == 0)
        invlpg(a1);
      else if (a0 == 2)
        vm[3] = (u64)upt_lookup(dom_pt((unsigned)a1), PG, (i64)a2, (i64)a3);
      else if (a0 == 3)
        vm[3] = (u64)upt_map(dom_pt((unsigned)a1), PG, (i64)a2, (i64)a3, (i64)a4);
      else if (a0 == 5)
        vm[3] = (u64)dom_map_fresh((unsigned)a1, a2, (i64)a3);
      else if (a0 == 6)
        vm[3] = kpool_op((int)a1, (int)a2, (u8)a3, a4, (int)a5);
      else if (a0 == 8)
        cap_scrub_free_batch((const u64 *)((a3 == 2 ? g_reap_buf : (u8 *)vm) + a1), (i64)a2,
                             a3 == 1);
    } else if (act == 7) {
      if (a0 == 0)
        sched_set(st, ST_LEN, (unsigned)a1, (i64)a2);
      else if (a0 == 4) {
        if (a4 == 3)
          fault_resched_locked(f, (unsigned)a1, a2);
        else {
          if (a2)
            f[F_RIP] -= 2;
          resched_locked(f, (unsigned)a1);
        }
        spin_unlock_irqrestore(&sched_lock, lrf[a3]);
        if (a4 == 1 || a4 == 3)
          stop_if_idle_now((unsigned)a1);
        else if (a4 == 2)
          ++percpu[a1].sysret_slow;
      } else if (a0 == 5)
        stop_if_idle_now((unsigned)a1);
    } else if (act == 8)
      vm[3] = (u64)(a0 == 1 ? capstone_consent_mint_admit((u8 *)vm + a1, 288)
                            : cap_egress_allowed((u8 *)vm + a1, 152));
    else if (act == 9) {
      if (a0 == 1)
        vm[3] = (capstone_afs_halt_serialized() ? 1ull : 0ull) |
                (capstone_display_quarantined() ? 2ull : 0ull);
      else if (a0 == 10)
        vm[3] = (u64)(a2 == CAP32_OP_STORE_FENCE   ? afs_store_fence_op((unsigned)a1)
                      : a2 == CAP32_OP_TICKET_PROV ? afs_ticket_prov((unsigned)a1, a3, a4)
                      : a2 == CAP32_OP_POLICY_INFO ? afs_policy_info((unsigned)a1, a3)
                                                   : afs_space_op((unsigned)a1, a2, a3, a4));
      else if (a0 == 16)
        vm[3] = (u64)capstone_afs_halted_schedlocked();
      else if (a0 == 21)
        vm[3] = (u64)netbroker_sys_net_idx((unsigned)a1, a2, a3, a4);
      else if (a0 == 23) {
        if (a1 == 0)
          memcpy(pa_ptr(G_DMA_R3_BOUNCE), pa_ptr(a2), PG);
        else
          vm[3] = (u64)capstone_blk_io((unsigned)a2, doms[a2].dom_gen, a3, a4, a5, vm[14]);
      } else if (a0 == 25)
        uart_write((const char *)vm + a1, a2);
      else if (a0 == 27) {
        const u64 *gp = (const u64 *)((u8 *)vm + a3);
        vm[3] = (u64)capstone_gpu_commit_user((unsigned)a1, (u32)a2, (u32)gp[0], (u32)gp[1],
                                              (u32)gp[2], (u32)gp[3], a4, 500);
      } else if (a0 == 33)
        vm[3] = (u64)afs_ready_commit_locked((unsigned)a1, a2, (u8 *)vm + a3);
      else if (a0 == 34)
        cap_mint(caps_of((unsigned)a1), CAPS_DOM, objs, OBJS_LEN,
                 (i64)(CAP_EP_BLK_DRV | ((u64)OBJ_DOM(a2) << 32)), AOS_R_SEND);
      else if (a0 == 41)
        cap_merge_prov_locked((unsigned)a1, (u32)a2, (u32)a3, (u32)a4);
      else if (a0 == 43) {
        int fti = -1;
        vm[3] = afs_recv_gate_prov_framelocked((unsigned)a1, (u8 *)vm + a2, &fti);
        vm[7] = (u64)(i64)fti;
      } else if (a0 == 45)
        afs_recv_fold_prov_framelocked((unsigned)a1, (int)a2, a3);
      else if (a0 == 50)
        netbroker_ipc_in((i64)a5 != -1, (unsigned)a1, f, (i64)a5 == -1 ? a2 : 0, a3, a4,
                         (i64)a5 == -1 ? 0 : a5, (i64)a5 == -1 ? -1 : (int)a2);
      else if (a0 == 51)
        vm[3] = a2 ? 0
                   : (u64)afs_request_gate_locked((unsigned)a1, &doms[a3], (u16)(a4 & 0xffffu), a4,
                                                  a5, 0, 0);
      else if (a0 == 53)
        vm[3] = (u64)afs_kernel_reply_gate_locked((unsigned)a1, a2);
      else if (a0 == 56)
        vm[3] = cap_tlb_shoot_dom((unsigned)a1, a2) ? (u64)(i64)-1 : 0;
      else if (a0 == 57) {
        unsigned d0 = (unsigned)a2;
        int ir = (int)a3, ds = (int)a4, ati = (int)(a5 & 255), ch = (int)((a5 >> 8) & 1),
            ti = (int)(i64)vm[19];
        u32 ss = (u32)(a5 >> 16);
        u64 msg0 = vm[11], mpa = vm[59];
        u16 op16 = (u16)(msg0 & 0xffffu);
        if (a1 == 0) {
          memset(&ipc_fo, 0, sizeof ipc_fo);
          i64 err = ir ? afs_reply_gate_locked(d0, ds, &doms[ds], &g_tickets[ti], msg0, vm[14], mpa,
                                               &ipc_fo)
                       : afs_request_gate_locked(d0, &doms[ds], op16, msg0, vm[12], mpa, 1);
          if (err == 0 &&
              ((doms[ds].dom_id != DOM_FILES && capstone_afs_writer_reserved_locked(d0)) ||
               (ch && afs_writer_frozen_locked(ds, &doms[ds], doms[d0].dom_hwm & 7u,
                                               doms[d0].dom_fhwm & 7u, ss))))
            err = AOS_EAGAIN;
          vm[6] = ipc_fo.queue ? 1ull : 0ull;
          vm[3] = (u64)err;
        } else {
          if (!ir)
            afs_ticket_admit_locked(&g_tickets[ati], d0, &doms[ds], mpa, msg0, op16);
          afs_commit_locked(ir && ipc_fo.queue ? &g_tickets[ti] : 0, &ipc_fo);
          if (ch)
            cap_merge_prov_locked((unsigned)ds, doms[d0].dom_hwm & 7u, doms[d0].dom_fhwm & 7u, ss);
        }
      } else if (a0 == 65)
        (void)netbroker_ctl(4, a1, a2, a3);
      else if (a0 == 66) {
        if (a1 == 16)
          panic(a2 == 2 ? "capstone sub-fsm depth"
                : a2    ? "capstone reaper queue overflow"
                        : "capstone dom obj");
        else if (a1 == 17)
          (void)cap_fsm(11u, a2, a3, a4, 0, 0);
        else if (a1 == 18)
          kick_cpu((unsigned)a2);
        else if (a1 == 19) {
          sched_wake(st, ST_LEN, (unsigned)a2);
          kick_idle_cpus();
        } else if (a1 == 20)
          (void)netbroker_ctl(8, a2, 0, 0);
        else if (a1 == 22) {
          u64 pa = frame_alloc(SNAP_OWNER);
          if (pa)
            memcpy(pa_ptr(pa), ext_buf + a2, a3);
          vm[3] = pa;
        } else if (a1 == 23) {
          const struct cap_snapshot *sn = &g_snaps[a3];
          if (!kdom_dir(1, a2, pcid_on, 0, 0, 0))
            vm[3] = (u64)AOS_ENOMEM;
          else {
            i64 ph = a5 ? elf_hdr_check(pa_ptr(a4), (i64)PG) : -1;
            if (ph <= 0) {
              for (u64 i = 0; i < sn->nframes; ++i) {
                u64 rem = sn->len - i * PG;
                memcpy(s1.verify_buf + i * PG, pa_ptr(sn->frames[i]), rem < PG ? rem : PG);
              }
              vm[3] = (u64)(kdom_dir(3, a2, (u64)(uintptr_t)s1.verify_buf, sn->len, 0, 0) == 0
                                ? 0
                                : AOS_ENOMEM);
            } else
              vm[3] = (u64)ph;
          }
        } else if (a1 == 25)
          afs_cut1_halt((unsigned)a2, (u32)a3);
        else if (a1 == 28 || a1 == 42)
          fpu_scrub((unsigned)a2);
        else if (a1 == 30)
          (void)netbroker_step();
        else if (a1 == 32)
          g_afs_frontier_poison = 1;
        else if (a1 == 33)
          afs_ticket_expired_framelocked(&g_tickets[a2]);
        else if (a1 == 37)
          vm[3] = (u64)afs_reap_ticket_framelocked(&g_tickets[a2], (u32)a3);
        else if (a1 == 38) {
          if (a2 == DOM_BLK_DRV)
            afs_blk_reset_framelocked(a3);
          else
            (void)netbroker_ctl(3, a3, 0, 0);
        } else if (a1 == 40) {
          afs_fence_latch_locked(a3);
          afs_cut1_latched_locked((unsigned)a2);
        } else if (a1 == 45)
          resched_locked(f, (unsigned)a2);
        else if (a1 == 46)
          vm[3] = (u64)capstone_dma_quarantined();
        else if (a1 == 47) {
          i64 d0 = (i64)g64(st, ST_CPU(a2) + P_CUR);
#ifdef CAPSTONE_W1_TESTS
          if (d0 >= 0 && (int)d0 == __atomic_load_n(&g_b3_pf_watch_slot, __ATOMIC_ACQUIRE) &&
              !__atomic_load_n(&g_b3_pf_start_ns, __ATOMIC_RELAXED))
            __atomic_store_n(&g_b3_pf_start_ns, a3, __ATOMIC_RELEASE);
#endif
          vm[3] = (u64)d0;
        } else if (a1 == 49)
          afs_unread_request_retired_framelocked((u32)a2, a3, a4);
        else if (a1 == 53) {
          __asm__ volatile("pause" ::: "memory");
          vm[3] = rdtsc();
          vm[6] = 500ull * tsc_khz;
        } else if (a1 == 54) {
          int q = 1;
#ifdef CAPSTONE_W1_TESTS
          if (__atomic_exchange_n(&g_test_force_tlb_fail, 0, __ATOMIC_ACQ_REL))
            q = 0;
#endif
          vm[3] = (u64)(q && !cap_tlb_shoot_dom(ST_ND, U_LO));
        }
      } else if (a0 == 74) {
        u32 capmask = (u32)vm[20],
            cm = capmask & ~(u32)((1u << CAP_GPU) | (1u << CAP_INP) | (1u << 20));
        if (capmask & (1u << CAP_GPU))
          cm |= (1u << CAP_GPU);
        if (capmask & (1u << CAP_INP))
          cm |= (1u << CAP_INP);
        for (u32 ci = 0; g_wave3_mode && ci < CAP_POLICY_C5_SUMMARY_LEN; ++ci)
          if (CAP_POLICY_C5_SUMMARY[ci].dom_id == (u32)a2 &&
              (g_neg_probe_mode ? CAP_POLICY_C5_SUMMARY[ci].has_netbroker_neg
                                : CAP_POLICY_C5_SUMMARY[ci].has_netbroker_primary))
            cm |= (1u << 20);
        vm[3] = cm;
      } else if (a0 == 75)
        (void)netbroker_ctl(2, a1, 0, 0);
      else if (a0 == 77)
        kick_idle_cpus();
      else if (a0 == 85) {
        if (a1 == 0)
          vm[3] = (u64)afs_keystore_gate((unsigned)a2, a3);
        else {
          u64 rdx_out = BOOT_ERR_CLEAN;
          __asm__ volatile("sti" ::: "memory");
          f[F_RAX] =
              (u64)kkeystore_syscall((unsigned)a2, doms[a2].dom_id, doms[a2].dom_gen, f[F_RDI],
                                     f[F_RSI], f[F_RDX], f[F_R10], f[F_R8], f[F_R9], &rdx_out);
          __asm__ volatile("cli" ::: "memory");
          f[F_RDX] = rdx_out;
          vm[3] = 0;
        }
      }
    } else if (act == 10) {
#ifdef CAPSTONE_W1_TESTS
      if (a0 == 1)
        afs_test_cut1_pause_wait();
      else if (a0 == 2) {
        int rs = __atomic_exchange_n(&g_test_recv_ser_slot, -1, __ATOMIC_SEQ_CST);
        if (rs >= 0) {
          (void)k4_test(st, ST_LEN, 0, 0, (u64)rs, 0, 3);
          for (unsigned k = 1; k < ncpu; ++k)
            kick_cpu(k);
        }
      } else if (a0 == 3) {
        AFS_HELD(sched_lock);
        if (__atomic_load_n(&sched_lock, __ATOMIC_RELAXED))
          g_test_recv_held_bits |= 2u;
        if (!capstone_afs_halted_schedlocked())
          g_test_recv_held_bits |= 8u;
        g_test_recv_seq_map = __atomic_load_n(&g_test_sched_lock_seq, __ATOMIC_RELAXED);
      } else if (a0 == 4 && g_test_revoke_before_step3 >= 0) {
        u64 rprf = spin_lock_irqsave(&permit_lock);
        obj_revoke_all(objs, OBJS_LEN, g_test_revoke_before_step3);
        g_test_revoke_before_step3 = -1;
        spin_unlock_irqrestore(&permit_lock, rprf);
      } else if (a0 == 5 || a0 == 6) {
        int *sv = a0 == 5 ? &g_test_svc_ready_kill_slot : &g_test_svc_ready_post_store_kill_slot;
        vm[3] = (u64)(i64)(*sv + 1);
        *sv = -1;
      } else if (a0 == 7) {
        tks_save = g_test_spawn_cut1_kill_slot;
        g_test_spawn_cut1_kill_slot = -1;
        tpst_save =
            tks_save >= 0 ? k4_test(doms, sizeof doms, st, ST_LEN, (u64)tks_save, 0, 10) : 0;
      } else if (a0 == 8 && !a2 && tks_save >= 0) {
        if (k4_test(doms, sizeof doms, st, ST_LEN, (u64)tks_save,
                    (u64)(1 | (tpst_save << 8) | ((i64)a1 << 16)), 10))
          g_test_spawn_saw_dying_before_inval = 1;
        cut1_end_locked((unsigned)tks_save, END_FAULT, -1);
        tks_save = -1;
      } else if (a0 == 9 || a0 == 11)
        vm[3] = (u64)cap_test_apply_sys_hook((unsigned)a1, f, a0 == 11 ? 1 : 0);
      else if (a0 == 10)
        __atomic_store_n(&g_v21_init_saw_files_ready, 1, __ATOMIC_RELEASE);
#else
      vm[3] = 0;
#endif
    }
  }
  i64 res = (i64)vm[3];
  if (out20)
    *out20 = vm[20];
  __atomic_fetch_sub(&g_cap_sp[me], 1, __ATOMIC_ACQ_REL);
  return res;
}

/* ---- Health CAS, Syscall Entrypoints & Dispatch ---- */
static i64 cap_health_locked(u64 arg) {
  spin_lock(&lifecycle_lock);
  i64 r = k4_misc2(&kcs, sizeof kcs, doms, sizeof doms, arg, 0, 18);
  spin_unlock(&lifecycle_lock);
  return r;
}
int cap_health_begin_advance(void) { return (int)cap_health_locked(1u | (cap_live_mask() << 8)); }
void cap_health_finish_advance(int ok) {
  (void)cap_health_locked(2u | ((u64)(ok ? 1u : 0u) << 24));
}
#ifdef CAPSTONE_W1_TESTS
u32 cap_test_set_health_state(u32 state) {
  return (u32)k4_misc2(&kcs, sizeof kcs, doms, sizeof doms, 4u | ((u64)state << 24), 0, 18);
}
static u64 cap_ticket_ttl_ns(u32 dst_dom_id, u16 opcode) {
  return (u64)k4_misc2(0, 0, 0, 0, dst_dom_id, opcode, 34);
}
static i64 cap_sys_call(u64 fid, unsigned d, u64 *f, u64 a0, u64 a1, u64 a2, u64 a3, u64 a4,
                        u64 a5) {
  u64 args[6] = {a0, a1, a2, a3, a4, a5}, v20 = 0;
  i64 r = cap_run_fsm(fid, d, args, f, 0, &v20);
  if (fid == (3u | (3u << 8)) && !r)
    f[F_RAX] = v20;
  else if (f && r < 0 && ((fid == (8u | (1u << 8))) || (fid == 6u && r != -999)))
    f[F_RAX] = (u64)r;
  return r;
}
#define sys_floor_op(d, f)                                                                         \
  ((void)((f)[F_RDX] = OUTCOME_CLEAN_NONE,                                                         \
          cap_sys_call(8u | (1u << 8), (d), (f), (f)[F_RDI], (f)[F_RSI], 0, 0, 0, 0)))
#define sys_ipc_send_cap(d, f)                                                                     \
  do {                                                                                             \
    u64 _va = (f)[F_RDX];                                                                          \
    (f)[F_RDX] = 0;                                                                                \
    (void)cap_sys_call(6u, (d), (f), (f)[F_RDI], (f)[F_RSI], _va, (f)[F_R10],                      \
                       doms[d].dom_id == DOM_FILES ? (f)[F_R8] : 0, 0);                            \
  } while (0)
#define sys_svc_ready(d, ov, sg) cap_sys_call(4u, (d), 0, (ov), (sg), 0, 0, 0, 0)
#define sys_ipc_recv_cap(d, c, f, w)                                                               \
  ((int)cap_sys_call(5u, (d), (f), (f)[F_RDI], (u64)(w), (c), 0, 0, 0))
#define sys_mem_cap(d, nr, va, n) cap_sys_call(2u | (5u << 8), (d), 0, (nr), (va), (n), 0, 0, 0)
#define sys_dma_cap(d, sl, va) cap_sys_call(2u, (d), 0, (sl), (va), 0, 0, 0, 0)
#define sys_blk_io_cap(d, f)                                                                       \
  cap_sys_call(1u, (d), (f), (f)[F_RDI], (f)[F_RSI], (f)[F_RDX], (f)[F_R10], (f)[F_R8],            \
               (cap_bi_flags() & G_BOOT_INFO_FLAG_TPM) ? 1ull : 0ull)
#define sys_cap32_op(d, op, arg, aux) cap_sys_call(0u, (d), 0, (op), (arg), (aux), 0, 0, 0)
#define sys_gpu_commit(d, gc, bd, xy, wh, va)                                                      \
  cap_sys_call(2u | (3u << 8), (d), 0, (gc), (bd), (xy), (wh), (va), 0)
#define sys_inp_recv(d, c, f)                                                                      \
  ((int)cap_sys_call(3u | (3u << 8), (d), (f), (f)[F_RDI], (f)[F_RSI], (f)[F_RDX], (c), 0, 0))

static u64 g_v21_fc[576] __attribute__((aligned(8)));
static i64 v21_drv(u64 op, u64 act, u64 x0, u64 x1) {
  g_v21_fc[22] = act;
  g_v21_fc[25] = x0;
  g_v21_fc[26] = x1;
  g_v21_fc[31] = op;
  return kcap_test_v21_drv((u8 *)&kcs, sizeof kcs, (u8 *)doms, sizeof doms, (u8 *)g_v21_fc,
                           sizeof g_v21_fc);
}
static i64 cap_test_apply_sys_hook(unsigned d, u64 *f, i64 kind) {
  i64 ha = k4_test(g_test_hst, sizeof g_test_hst, f, CTX_BYTES, doms[d].dom_id, (u64)kind, 4);
  if (kind == 0 && ha == 1 && g_test_files_cut_mask) {
    __asm__ volatile("outw %0, %1" ::"a"((u16)g_test_files_cut_mask), "d"((u16)0x5f0));
    g_test_files_cut_mask = 0;
  } else if (kind == 0 && ha == 3) {
    g_test_afs_picker_reqs++;
    if (g_test_afs_picker_bump == 1 && dom_copy_from_user(d, g_v21_fc, f[F_RDX] + 72, 24)) {
      u64 prf = spin_lock_irqsave(&permit_lock);
      if (v21_drv(5, 0, 0, 0) == 1)
        g_test_afs_picker_bump = 2;
      spin_unlock_irqrestore(&permit_lock, prf);
    }
  }
  return (ha == 1 || ha == 2) ? ha : 0;
}
#endif

int capstone_syscall_dispatch(unsigned d, unsigned c, u64 *f) {
  u64 args[6] = {c, f[F_RAX], f[F_RDI], f[F_RSI]};
  return (int)cap_run_fsm(9u, d, args, f, 0, 0);
}

#ifdef CAPSTONE_W1_TESTS
/* clang-format off */
#include "kcapstone_w1_tests.inc"
#include "kcapstone_w2_tests.inc"
#include "kcapstone_w3_tests.inc"
#include "kcapstone_fs_tests.inc"
/* clang-format on */

static i64 v21_ks_call(unsigned fs, unsigned call_d, u64 op, u64 va, u64 len, u64 *rdx) {
  u64 fgen = doms[fs].dom_gen, fcap = kkeystore_test_mint_files_cap(fgen);
  return fcap ? kkeystore_syscall(call_d, DOM_FILES, fgen, fcap, op, 0, 0, va, len, rdx) : -1;
}
static void v21_run_post_tests(void) {
  u64 *fc = g_v21_fc, rf7 = 0;
  (void)v21_drv(6, 0, g_tpm_effective_svn, 0);
  fc[30] = fc[570] = 0;
  for (i64 op; (op = kcap_test_v21_loop2((u8 *)&kcs, sizeof kcs, (u8 *)doms, sizeof doms, (u8 *)fc,
                                         sizeof g_v21_fc)) != 0;) {
    if (op == 99)
      continue;
    u64 a0 = fc[22], a1 = fc[23], a2 = fc[24], a3 = fc[25], a4 = fc[26];
    if (op == 1)
      fc[28] = a0 >= 20 ? kkeystore_test_q((i64)a0 - 20, (i64)a1)
                        : (u64)kkeystore_op(a0, a1, a2, a3 ? (const u8 *)(fc + 64) : 0);
    else if (op == 2)
      fc[28] = (u64)kcap_test_all_op((u8 *)doms, sizeof doms, st, ST_LEN, (u8 *)fc, 21 * 8);
    else if (op == 3) {
      do {
      } while (capstone_reaper_step() && a0);
    } else if (op == 4)
      v21_cut1_fault((unsigned)a0);
    else if (op == 5) {
      u64 rdx = 99u;
      fc[28] = (u64)v21_ks_call((unsigned)a0, (unsigned)a1, a2, a3 ? a3 : (u64)(fc + 32), a4, &rdx);
      fc[29] = rdx;
    } else if (op == 6) {
      fc[28] = (u64)spawn_from_snapshot(DOM_FILES, -1);
      fc[29] = (u64)(i64)find_live_slot_by_dom_id(DOM_FILES);
    } else if (op == 11)
      fc[25] = (u64)sys_mem_cap((unsigned)a0, SYS_MEM_ALLOC_PAGES, U_HEAP + 120ull * PG, 1);
    else if (op == 7)
      rf7 = spin_lock_irqsave(&frame_lock);
    else if (op == 18)
      spin_unlock_irqrestore(&frame_lock, rf7);
    else if (op == 8) {
      __atomic_store_n(&g_test_force_tlb_fail, 1, __ATOMIC_RELEASE);
      u64 rf = spin_lock_irqsave(&g_reaper_lock);
      (void)k4_misc2(&kcs, sizeof kcs, g_reaper_q, sizeof g_reaper_q, a0 << 8, a1, 14);
      spin_unlock_irqrestore(&g_reaper_lock, rf);
      (void)capstone_reaper_step();
    } else if (op == 16)
      cap_lc_lock();
    else if (op == 19)
      cap_lc_unlock();
    else if (op == 9) {
      fc[28] = (u64)capstone_try_finish_deferred_files();
      fc[25] = g_reaper_q[a0 & 31u].slot;
      fc[26] = g_reaper_q[a0 & 31u].dom_gen;
    } else if (op == 10) {
      i64 ph = upt_lookup(dom_pt((unsigned)a1), PG, (i64)U_HEAP, 1);
      if (ph >= 0)
        (void)k4_test(doms, sizeof doms, pa_ptr((u64)ph), PG, 4, a2, 6);
      fc[28] = ph >= 0 ? 1ull : 0ull;
    }
  }
  if ((i64)fc[28] > 0)
    uart_write((const char *)fc, (size_t)fc[28]);
}
#endif

/* ---- Boot Stage 1 verified loader & SMP event loop (Typed Alien-S FSM trampoline) ---- */
_Noreturn void capstone_boot_stage1(void) {
  kcs.b1_boot_ns = clock_ns();
  const struct boot_info_cap *bi = (const struct boot_info_cap *)(uintptr_t)G_BOOT_INFO;
#ifdef CAPSTONE_W1_TESTS
  u8 tag[48] = {0}, ch;
  g_v21_reg_id = 0;
  if ((uk_in8(0x3fd) & 1) && (tag[0] = (u8)uk_in8(0x3f8)) == 'v') {
    for (u32 n = 1; n < 47 && (uk_in8(0x3fd) & 1) && (ch = (u8)uk_in8(0x3f8)) >= 32;)
      tag[n++] = ch;
    g_v21_reg_id = k4_test(tag, sizeof tag, 0, 0, 0, 0, 0);
  }
  u64 *vt = g_v21_fc + 32;
  memset(vt, 0, 13 * 8);
  vt[0] = (bi->flags & G_BOOT_INFO_FLAG_TPM) ? (u64)g_v21_reg_id : 0ull;
#endif
#if defined(CAPSTONE_V21_REQUIRE_TPM) && CAPSTONE_V21_REQUIRE_TPM
  i64 req_tpm = 1;
#else
  i64 req_tpm = 0;
#endif
  i64 bi_rc = k4_misc2((void *)bi, sizeof *bi, 0, 0, (u64)(i64)-99, (u64)req_tpm, 50);
  if (bi_rc < 0)
    boot_err_id(bi_rc == -1 ? 1 : 2);
#ifdef CAPSTONE_W1_TESTS
  if ((bi->flags & G_BOOT_INFO_FLAG_TPM) &&
      (bi->test_mode == 201 || bi->test_mode == 202 || bi->test_mode == 206)) {
    u8 dummy_h[32] = {0};
    ktpm_run_w1_test(bi->test_mode, dummy_h, 1);
  }
#endif
  memset(&s1, 0, sizeof s1);
  const u8 *const keys[15] = {CAP_AOST1_ED_PK,      CAP_AOST1_KEY_ID,    CAP_AOST1_PLAT_KEY_ID,
                              bi->kernel_sha256,    CAP_DIGEST_AOSP1,    CAP_DIGEST_AOSBS1,
                              CAP_DIGEST_AOSD1,     CAP_DIGEST_AOSH1,    CAP_DIGEST_AOSN1,
                              CAP_DIGEST_AOSN1_NEG, CAP_DIGEST_AOSI1,    CAP_DIGEST_AOSI1_NEG,
                              CAP_DIGEST_AOSI1_W1,  CAP_DIGEST_AOSI1_MC, CAP_DIGEST_AOSI1_W2};
  for (unsigned i = 0; i < 15; ++i)
    memcpy(s1.aost_k + i * 32, keys[i], 32);
  u64 c4[4] = {bi->flags, bi->test_mode, (u64)req_tpm, CAP_PQ_STAGE1_ACTIVE};
  memcpy(s1.ctx + 1, c4, sizeof c4);
  s1.ext[7] = (u64)(uintptr_t)cap_pq_scratch;
  u32 all_cpus = (1u << ncpu) - 1;
  for (;;) {
    s1.ext[6] = rdtsc();
    i64 act = kcap8_s1_boot_fsm((u8 *)&kcs, sizeof kcs, (u8 *)&s1, sizeof s1, (u8 *)s1.ctx,
                                sizeof s1.ctx);
    if (act == 99)
      continue;
    if (act == 1)
      boot_err_id((i64)s1.ctx[6]);
    else if (act == 2) {
      u64 fc[25] = {[22] = 2, [24] = 40};
      s1.ctx[5] = (u64)kcap5_misc_op(FLOOR_MMIO, G_FLOOR_MMIO_SIZE, (u8 *)&kcs, sizeof kcs,
                                     (u8 *)fc, sizeof fc);
    } else if (act == 3) {
      int ok = blk_kernel_read_timeout(s1.ctx[6], s1.ctx[7], 500) == 0;
      s1.ctx[5] = (u64)ok;
      if (ok && s1.ext[2] > 0)
        memcpy((u8 *)&s1 + s1.ext[0], pa_ptr(G_DMA_STAGE) + s1.ext[1], s1.ext[2]);
    } else if (act == 4) {
      s1.ctx[5] = s1.ext[0] ? (u64)cap_aosc_check(s1.aosc_buf + s1.ctx[6], 128)
                            : ((u64)(cap_aosc_valid(s1.aosc_buf, 128) != 0) |
                               ((u64)(cap_aosc_valid(s1.aosc_buf + 4096, 128) != 0) << 8));
    } else if (act == 5)
      s1.ctx[5] =
          (u64)(kcap_boot_s1_slot_all(s1.sec0, 512, s1.verify_buf, sizeof s1.verify_buf - 4,
                                      s1.aosu1_buf, sizeof s1.aosu1_buf) != 0 ||
                cap_aosslot1_frame_check(s1.aosu1_buf + 65544, 20, (i64)CAP_SLOT_A_CAP) < 0);
    else if (act == 7) {
      s1.ctx[5] = (u64)cap_aosslot1_frame_check(s1.aosu1_buf + 65544, 20, (i64)CAP_SLOT_A_CAP);
#if CAP_PQ_STAGE1_ACTIVE
      g_pq_verify_cycles = g_pq_verify_count = 0;
#endif
    } else if (act == 13)
      s1.ctx[5] = (u64)cap_sha256((u8 *)&s1 + s1.ext[0], (i64)s1.ext[1], (u8 *)&s1 + s1.ext[2], 32,
                                  cap_scratch, 512);
    else if (act == 8) {
      u64 ed = s1.ctx[6] == 1 ? (cap_ed25519_verify(s1.s1w + 232, 96, s1.s1w + 48, 40, cap_scratch,
                                                    sizeof cap_scratch) == 1)
                              : 0,
          pq = 0;
#if CAP_PQ_STAGE1_ACTIVE
      if (ed) {
        u64 t0 = cap_rdtsc_ser();
        i64 prc = cap_mldsa65_verify(CAP_AOST1_ML_PK, CAP_MLDSA65_PK_BYTES, s1.verify_buf, 3353,
                                     cap_pq_scratch, sizeof cap_pq_scratch);
        g_pq_verify_cycles += cap_rdtsc_ser() - t0;
        ++g_pq_verify_count;
        memset(s1.verify_buf, 0, 3353);
        pq = (prc == 0);
      }
#endif
      s1.ctx[5] = ed | (pq << 1);
    } else if (act == 9) {
      s1.ctx[5] = (u64)kkeystore_stage1_verify_sigs(
          1, s1.ctx[22], CAP_THR_RELEASE, (const u64 *)(s1.s1w + 328), CAP_PQ_STAGE1_ACTIVE);
      (void)cap_rdtsc_ser;
    } else if (act == 10 && (bi->flags & G_BOOT_INFO_FLAG_TPM)) {
#ifdef CAPSTONE_W1_TESTS
      if (bi->test_mode == 2106ull)
        boot_err_id(53);
#endif
      const char *te = "ERR_TPM_FAULT", *tr = "tpm_init";
      if (ktpm_stage1_init(s1.aosu1_hash, (u32)s1.ctx[20], (u8)CAP_PQ_STAGE1_ACTIVE, &te, &tr) != 0)
        boot_err(te, tr);
      s1.ba_out[10] = kcs.floor_svn = g_tpm_effective_svn;
      (void)kkeystore_op(3, (u32)s1.ctx[20], 0, 0);
#ifdef CAPSTONE_W1_TESTS
      i64 t10 = v21_drv(8, 0, bi->test_mode, (u64)g_v21_reg_id);
      if (t10 == 1)
        ktpm_run_w1_test(g_v21_fc[25], s1.aosu1_hash, (u32)s1.ctx[20]);
      else if (t10 == 2)
        kkeystore_run_v21_test(g_v21_fc[25], (u32)s1.ctx[20]);
#endif
    } else if (act == 11) {
      s1.ctx[5] = (u64)cap_ba_release_admit(s1.ba_out, 144);
      if (s1.ctx[5] == 1)
        afs_boot_verify_policy(s1.aosu1_buf + 131, s1.aosu1_buf + 163);
    } else if (act == 12)
      s1.ctx[5] = (u64)aosb1_merkle_cid((u8 *)&s1 + s1.ext[0], s1.ext[1], s1.s1w + 872);
    else if (act == 18) {
      const u8 *buf = (u8 *)&s1 + s1.ext[0];
      u64 nload = 0, len = s1.ext[1];
      s1.ctx[5] = (dom_elf_plan(buf, len, &nload) != 0 ||
                   k4_misc2((void *)buf, (i64)len, s1.s1w + 872, 32, 2,
                            (u64)elf_hdr_check(buf, (i64)len), 57) != 1)
                      ? 1
                      : (!cap_fsm(12u, s1.ext[3], len, 0, 0, buf) ? 2 : 0);
    } else if (act == 14) {
      i64 e14 = cap_fsm(16u, bi->flags, 0, 0, 0, 0);
      if (e14 < 0)
        panic("capstone obj");
      s1.ctx[5] = (u64)e14;
      if (e14 == 0 && g_wave3_mode)
        (void)netbroker_ctl(0, 0, 0, 0);
#if CAP_PQ_STAGE1_ACTIVE
      s1.ext[4] = g_pq_verify_cycles;
      s1.ext[5] = g_pq_verify_count;
#endif
    } else if (act == 21) {
#ifdef CAPSTONE_W1_TESTS
      static void (*const wt[5])(u64) = {capstone_run_w1_test, capstone_run_w2_test,
                                         capstone_run_w3_test, 0, capstone_run_afs_test};
      i64 tk = k4_test(0, 0, 0, 0, bi->test_mode, 0, 1);
      if (tk == 4)
        g_test_afs_picker_bump = 1;
      else if (tk >= 1 && tk <= 5)
        wt[tk - 1](bi->test_mode);
#else
      if (s1.ext[0])
        boot_err_id(40);
#endif
    } else if (act == 19) {
      if ((i64)s1.ext[0] > 0)
        uart_write((const char *)&s1, (size_t)s1.ext[0]);
    } else if (act == 20)
      poweroff(kcs.init_exit_code != 0);
    else if (act == 15) {
      kcs.b1_stage1_done_ns = clock_ns();
      i64 ih = spawn_from_snapshot(DOM_INIT, -1);
      if (ih < 0)
        boot_err_id(41);
      kcs.init_slot = (i64)((u64)ih >> 52);
      p64(st, ST_STOP, 0);
      if (ncpu > 1)
        sched_start_aps(all_cpus & ~1u, lapic_khz);
      (void)kc3_kern_lapic_op(LAPIC, LAPIC_LEN, (u8 *)percpu, sizeof percpu, 2, (i64)lapic_khz);
      s1.ext[4] = rdtsc();
      s1.ext[5] = 30000ull * tsc_khz;
      __asm__ volatile("cli" ::: "memory");
      (void)ipi_send(LAPIC, LAPIC_LEN, 0, 0x4000 | VEC_KICK);
    } else if (act == 16) {
      if (s1.ext[0]) {
        print("CAPSTONE_TIMEOUT\n");
        continue;
      }
      while (capstone_reaper_step() || (g_wave3_mode && netbroker_step())) {
      }
#ifdef CAPSTONE_W1_TESTS
      if (vt[0] >= 4 && vt[0] <= 6) {
        (void)v21_drv(7, 0, (u64)__atomic_load_n(&g_v21_init_saw_files_ready, __ATOMIC_ACQUIRE), 0);
        i64 va = kcap_test_all_op((u8 *)doms, sizeof doms, st, ST_LEN, (u8 *)vt, 13 * 8);
        u64 fake_f[24], r = vt[10];
        if (va == 1 || va == 2)
          v21_cut1_fault((unsigned)vt[10]);
        if (va == 2)
          capstone_reaper_step();
        else if (va == 3) {
          (void)k4_test(doms, sizeof doms, fake_f, sizeof fake_f, 1, 0, 6);
          r = (u64)sys_blk_io_cap((unsigned)vt[10], fake_f);
        }
        if (va == 2 || va == 3)
          (void)v21_drv(7, (u64)va, r, kkeystore_r3_inflight_count());
      }
#endif
      if (!__atomic_load_n(&kcs.init_done, __ATOMIC_ACQUIRE))
        __asm__ volatile("sti; hlt; cli" ::: "memory");
    } else if (act == 17) {
#ifdef CAPSTONE_W1_TESTS
      if (vt[0] >= 4 && vt[0] <= 6)
        v21_run_post_tests();
#endif
      __atomic_store_n((u64 *)(st + ST_STOP), 1, __ATOMIC_RELEASE);
      if (ncpu > 1)
        (void)sched_stop_aps(all_cpus & ~1u);
      while (capstone_reaper_step()) {
      }
#ifdef CAPSTONE_W1_TESTS
      if (bi->test_mode == 207) {
        i64 tn = v21_drv(4, 0, g_test_afs_picker_reqs, (u64)g_test_afs_picker_bump);
        if (tn > 0)
          uart_write((const char *)g_v21_fc, (size_t)tn);
      }
#endif
      s1.ext[4] = g_max_vcpu_tsc_skew_us;
      s1.ext[5] = g_max_vcpu_tsc_rtt_us;
    }
  }
}
