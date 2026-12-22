/* AlienOS Capstone Wave-1/2/3/V2.1 Kernel Core: policy tables, Stage-1 config, and ABI locks.
 * Boot Stage 1 verified loader, certified domain spawn, FloorPort anti-rollback, Dekker
 * SYS_SVC_READY, IpcDesc32 + ReplyTicket IPC with lazy U_MOVE, Two-Cut SMP Quiescence Reaper,
 * and shared Ring-0 .data/.bss state live in MIR-verified Typed Alien-S leaves and Pure-Alien
 * x64_kcap{,2,3}_emit.aln. */
#include "kcapstone.h"
#include "capstone_policy_tables.h"
#include "kkeystore.h"
#include "ktpm.h"
#if defined(CAPSTONE_PQ_STAGE1) && (CAPSTONE_PQ_STAGE1 != 0)
#include "cap_mldsa65_verify.h"
#define CAP_PQ_STAGE1_ACTIVE 1
#define CAP_PQ_FN ((const void *)cap_mldsa65_verify)
#define CAP_PQ_PK ((const void *)CAP_AOST1_ML_PK)
_Static_assert(CAP_MLDSA65_PK_BYTES == 1952u, "ML-DSA-65 PK size mismatch with x64_kcap2_emit.aln");
#else
#define CAP_PQ_STAGE1_ACTIVE 0
#define CAP_PQ_FN ((const void *)0)
#define CAP_PQ_PK ((const void *)0)
#endif
#if defined(CAPSTONE_V21_REQUIRE_TPM) && CAPSTONE_V21_REQUIRE_TPM
#define CAP_REQ_TPM 1ull
#else
#define CAP_REQ_TPM 0ull
#endif

static u64 g_space_mut_owner_gen[4];
extern u8 cap_scratch[8192];
extern struct consent_ticket g_consent_tickets[CONSENT_TICKET_CAP];

#define g_health_state (kcs.health_state)
#define g_svc_inval_epoch (kcs.svc_inval_epoch)
#define g_aosu1_svn (kcs.aosu1_svn)
#define g_multi_caller (kcs.multi_caller)
#define g_ev_m_gen (kcs.ev_m_gen)
#define g_next_consent_tid (kcs.next_consent_tid)
#define g_deferred_files_slot (kcs.deferred_files_slot)
#define g_blk_inflight_r3_write (kcs.blk_inflight_r3_write)
#define g_blk_inflight_r3_flush (kcs.blk_inflight_r3_flush)

#ifdef CAPSTONE_W1_TESTS
extern int g_test_svc_ready_kill_slot, g_test_svc_ready_post_store_kill_slot,
    g_test_revoke_before_step3, g_test_spawn_parked, g_test_spawn_cut1_kill_slot,
    g_test_spawn_saw_dying_before_inval;
static int g_test_afs_bump_writer, g_test_afs_expire_after_end;
extern u64 g_test_hst[6], g_test_recv_seq_map;
static u64 g_test_recv_seq_gate, g_test_recv_seq_fold;
#define g_test_files_cut_flush (g_test_hst[0])
#define g_test_files_fail_flush (g_test_hst[1])
#define g_test_files_cut_mask (g_test_hst[2])
#define g_test_v21_ks_cut_op (g_test_hst[4])
#define g_test_v21_ks_fail_op (g_test_hst[5])
extern u32 g_test_recv_held_bits;
extern volatile int g_test_afs_cut1_pause, g_test_afs_cut1_entered, g_test_afs_cut1_slot,
    g_test_recv_ser_slot, g_b3_pf_watch_slot;
extern volatile u64 g_test_sched_lock_seq;
extern volatile u64 g_b3_pf_start_ns;
extern void test_spin_unlock(volatile u32 *l);
extern void test_spin_unlock_irqrestore(volatile u32 *l, u64 rf);
extern void floor_wr32(u32 off, u32 v);
extern void rebind_files_blk_cap_locked(unsigned blk_slot);
extern void kcap_s1_test_cb(u64 p, u64 a0, u64 a1, u64 a2);
extern void sys_floor_op(unsigned d, u64 *f);
extern void sys_ipc_send_cap(unsigned d, u64 *f);
extern u32 floor_rd32(u32 off);
extern u64 cap_ticket_ttl_ns(u64 d, u64 o);
extern i64 kcap_fsm_test_cb(u64 kind, u64 a0, u64 a1, u64 a2);
extern i64 sys_svc_ready(unsigned d, u64 ov, u64 sg);
extern i64 sys_mem_cap(unsigned d, u64 nr, u64 va, u64 n);
extern i64 sys_dma_cap(unsigned d, u64 sl, u64 va);
extern i64 sys_blk_io_cap(unsigned d, u64 *f);
extern i64 sys_cap32_op(unsigned d, u64 op, u64 arg, u64 aux);
extern i64 sys_gpu_commit(unsigned d, u64 gc, u64 bd, u64 xy, u64 wh, u64 va);
extern int ipc_wait_transition_sched_locked(unsigned d);
extern int sys_ipc_recv_cap(unsigned d, unsigned c, u64 *f, int w);
extern int sys_inp_recv(unsigned d, unsigned c, u64 *f);
#define spin_unlock(l) test_spin_unlock(l)
#define spin_unlock_irqrestore(l, rf) test_spin_unlock_irqrestore((l), (rf))
#define CAP_S1_TEST_CB ((const void *)kcap_s1_test_cb)
#define CAP_FSM_TEST_CB ((const void *)kcap_fsm_test_cb)
#define cut1_end_locked(d, w, c) ((void)cap_fsm(11u, (d), (u64)(i64)(w), (u64)(i64)(c), 0, 0))
#else
#define CAP_S1_TEST_CB ((const void *)0)
#define CAP_FSM_TEST_CB ((const void *)0)
#endif

extern i64 cap_fsm(u64 fid, u64 d, u64 a0, u64 a1, u64 *f, const u8 *ext);
extern _Noreturn void boot_err(const char *err, const char *reason);
static inline u8 *pa_ptr(u64 pa) { return (u8 *)(uintptr_t)pa; }
static inline u8 *caps_of(unsigned d) { return caps_all + d * CAPS_DOM; }
#define mem_eq cap_mem_eq
#define rd_u16 cap_rd_u16
#define dom_is_live_slot cap_dom_is_live_slot
#define find_live_slot_by_dom_id cap_find_live_slot_by_dom_id
#define spawn_from_snapshot(id, ps) cap_fsm(14u, (id), (u64)(i64)(ps), 0, 0, 0)

#include "kcapstone_afs.inc"

const void *const g_fspol_cfg[11] = CAP_FSPOL_CFG_INIT;

struct kern_ctl {
  volatile u64 deadline, cmd, count, prot_gen, timed_out, s1_gen, s1_done, tsc_cpu, tsc_ap,
      tsc_done;
  u64 ap_s1_seen[MAX_CPUS], req_op_a, req_arg;
};
struct cap_snapshot {
  u32 valid, dom_id;
  u64 len, nframes;
  u64 frames[64];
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
    sizeof(struct kern_ctl) == 128 && offsetof(struct kern_ctl, cmd) == 8 &&
        offsetof(struct kern_ctl, count) == 16 && offsetof(struct kern_ctl, prot_gen) == 24 &&
        offsetof(struct kern_ctl, s1_gen) == 40 && offsetof(struct kern_ctl, s1_done) == 48 &&
        offsetof(struct kern_ctl, ap_s1_seen) == 80 && offsetof(struct kern_ctl, req_op_a) == 112 &&
        offsetof(struct kern_ctl, req_arg) == 120 && sizeof(struct s1_ws) == 398248 &&
        offsetof(struct s1_ws, ext) == 398184 && offsetof(struct s1_ws, aosc_buf) == 65608 &&
        offsetof(struct s1_ws, sec0) == 73800 && offsetof(struct s1_ws, aosc_rel) == 74312 &&
        offsetof(struct s1_ws, aosu1_hash) == 74344 && offsetof(struct s1_ws, aost_k) == 74376 &&
        offsetof(struct s1_ws, s1w) == 74856 && offsetof(struct s1_ws, ba_out) == 75824 &&
        offsetof(struct s1_ws, bh) == 76040 && offsetof(struct s1_ws, ctx) == 76256 &&
        offsetof(struct s1_ws, sig_buf) == 76640 && offsetof(struct s1_ws, verify_buf) == 131936 &&
        sizeof(struct cap_snapshot) == 536 && offsetof(struct cap_snapshot, len) == 8 &&
        offsetof(struct cap_snapshot, nframes) == 16 &&
        offsetof(struct cap_snapshot, frames) == 24 && sizeof(struct reaper_item) == 16,
    "kern_ctl/s1_ws/cap_snapshot/reaper_item ABI mismatch with x64_{kern,kcap3}_emit.aln");

_Static_assert(
    sizeof doms == 20096 && sizeof caps_all == 16384 && sizeof objs == 1024 &&
        sizeof g_tickets == 13312 && sizeof g_ticket_slot_ep == 512 && sizeof frame_owner == 4096 &&
        sizeof dma_owner == 768 && sizeof kcs == 336 && sizeof g_cap32_tbl == 1024 &&
        sizeof g_consent_bind == 3584 && sizeof g_consent_tickets == 2560 &&
        sizeof CAP_SVC_TABLE == 280 && sizeof CAP_POLICY_C5_SUMMARY == 72 &&
        sizeof(struct cap_c5_policy_row) == 12 && sizeof percpu == 1024 &&
        sizeof(struct percpu) == 256 && offsetof(struct percpu, kstack) == 16 &&
        offsetof(struct percpu, uscratch) == 24 && offsetof(struct percpu, apic) == 32 &&
        offsetof(struct percpu, cr3) == 40 && offsetof(struct percpu, timer_on) == 56 &&
        offsetof(struct percpu, stopped) == 64 && offsetof(struct percpu, gs_ok) == 72 &&
        offsetof(struct percpu, prot_ok) == 80 && offsetof(struct percpu, seen_cmd) == 88 &&
        offsetof(struct percpu, cr0) == 112 && offsetof(struct percpu, tick_cycles) == 168 &&
        offsetof(struct percpu, shoot_ipis) == 184 && offsetof(struct percpu, syscalls) == 208 &&
        offsetof(struct percpu, sysret_fast) == 216 &&
        offsetof(struct percpu, sysret_slow) == 224 &&
        offsetof(struct percpu, dirty_faults) == 232 && offsetof(struct dom, pml4) == 0 &&
        offsetof(struct dom, pt) == 24 && offsetof(struct dom, cr3) == 32 &&
        offsetof(struct dom, used) == 72 && offsetof(struct dom, ipc_wait) == 92 &&
        offsetof(struct dom, move_slots) == 108 && offsetof(struct dom, svc_ready) == 392 &&
        sizeof(struct afs_fold) == 48 && offsetof(struct afs_fold, queue) == 40 &&
        offsetof(struct afs_resv, prov_broken) == 3 && CTX_BYTES == 176 && F_RAX == 14 &&
        F_RDX == 11 && G_DMA_USER_FRAMES == 768u && G_DMA_USER == 0x2044000ull &&
        G_FLOOR_MMIO == 0xd0004000u && G_FLOOR_MMIO_SIZE == 256u && G_PVH_INFO == 0x6000ull &&
        G_AP_TRAMP == 0x8000ull && G_PVH_END == 28672 && NX_BIT == (1ull << 63) && P_CR2 == 40 &&
        ST_STOP == 6144 && U_LO == 0x40000000ull && U_HI == 0x40200000ull &&
        U_SHARED == 0x401a0000ull && USEL_CODE == 0x33 && USEL_DATA == 0x2b && VEC_TIMER == 48 &&
        VEC_SHOOT == 64 && VEC_KICK == 65 && VEC_SPURIOUS == 255 && DOM_INIT == 2u &&
        DOM_ALIEN_PIC == 6u && DOM_BLK_DRV == 40u && END_EXIT == 1 && CAP_SLOTS == 32 &&
        DS_BLOCKED == 4 && CAP_THR_RELEASE == 1u && CAP_TRUST_EPOCH == 1u &&
        CAP_DEVICE_CLASS == 0x43415031u && CAP_TIER == 6u && CAP_GPU == 11 && CAP_INP == 12 &&
        CAP_KEYSTORE == 14,
    "kcapstone/percpu/dom ABI mismatch with Pure-Alien emitters & Typed Alien-S leaves");

struct irqline {
  u32 pin, vec;
  volatile int owner, masked;
  volatile u64 pending;
};
struct kdev_state {
  u64 blk_closed_gen, blk_owner_gen, blk_cur_tok, blk_cur_resv, blk_cur_op, rx_user_pa, rx_user_len;
  i64 blk_busy, rx_busy, tx_busy;
  u32 blk_up, net_up, gpu_up, inp_up, dma_quarantined, blk_saw_needs_reset, blk_saw_cfg_irq, res;
  volatile u64 gpu_busy_flag, display_quarantined, blk_kdone, gpu_kdone, inp_kdone, blk_kcpu;
  i64 inp_waiter_slot;
  u64 inp_cap_armed, irq_count[4], irq_spurious, io_cmd, io_a0, io_a1, io_a2, gpu_io[4];
};
struct inp_mev {
  u32 op, head, tail, res;
  u64 seq, overflow;
  u8 ev[32];
};
struct kdev_priv {
  struct kdev_state ks;
  struct irqline lines[4];
  struct inp_mev inp_st;
  struct cap_inp_event inp_ring[32];
};
_Static_assert(sizeof(struct kdev_priv) == 1464 && offsetof(struct kdev_priv, ks) == 0 &&
                   offsetof(struct kdev_state, inp_waiter_slot) == 160 &&
                   offsetof(struct kdev_priv, lines) == 280 && sizeof(struct irqline) == 24 &&
                   offsetof(struct irqline, owner) == 8 &&
                   offsetof(struct kdev_priv, inp_st) == 376 &&
                   offsetof(struct kdev_priv, inp_ring) == 440 &&
                   offsetof(struct kdev_state, dma_quarantined) == 96 &&
                   offsetof(struct kdev_state, blk_saw_needs_reset) == 100 &&
                   offsetof(struct kdev_state, blk_saw_cfg_irq) == 104 &&
                   G_DMA_BLKQ == 33554432ull && G_DMA_NETRX == 36978688ull && GSI_BLK == 16 &&
                   GSI_NET == 17 && GSI_GPU == 18 && GSI_INP == 19 && VEC_BLK == 80 &&
                   VEC_NET == 81 && VEC_GPU == 82 && VEC_INP == 83 &&
                   sizeof(struct cap_inp_event) == 32,
               "kdev_priv/DMA/IRQ/input ABI mismatch with x64_kdev_emit.aln & leaves");
_Static_assert(
    G_TPM_CRB_MMIO == 0xd0005000ull && G_TPM_CRB_SIZE == 4096u &&
        TPM_CRB_DATA_BUFFER_SIZE == 3968u && TPM_H_SRK == 2164367792u &&
        TPM_H_SEED == 2164367793u && TPM_H_CTR_SVN == 27373582u && TPM_H_FRESH == 27373587u &&
        TPM_H_MARKER == 27373576u && AOS_EAOSK_STALE == -121 && AOS_EKEY_SEALED == -123 &&
        AOS_ETPM_FAULT == -119 && AOS_ETPM_TAMPER == -120 && sizeof(struct tpm_pub) == 128 &&
        offsetof(struct tpm_pub, svn_base) == 64 && offsetof(struct tpm_pub, frozen) == 88 &&
        offsetof(struct tpm_pub, last_rc) == 96 && offsetof(struct tpm_pub, settled) == 100 &&
        offsetof(struct tpm_pub, op_mode) == 104,
    "ktpm MMIO/constant/pub ABI mismatch with x64_kshim_emit.aln & capstone_tpm*_leaves.aln");
_Static_assert(AOSK_PEND_NONE == 0u && AOSK_PEND_STAGED == 2u && ST_ND == 16 &&
                   G_DMA_STAGE_LEN == 262144ULL && BOOT_ERR_CLEAN == 1 && AOS_EPERM == -1 &&
                   AOS_EAGAIN == -11 && AOS_ENOMEM == -12 && AOS_EINVAL == -22 &&
                   AOS_ESTALE == -117 && AOS_EREVOKED == -118 && AOS_EAOSK_STALE == -121 &&
                   AOS_ETPM_FAULT == -119 && AOS_ETPM_TAMPER == -120 && AOS_EKEY_SEALED == -123 &&
                   KS_OP_MASK_R3 == 16352u && KS_OP_MASK_ALL == 16382u,
               "kkeystore constant ABI mismatch with capstone_ks{,2,3,4,5,_test}_leaves.aln");

static u32 cap_policy_capmask(u32 capmask, u32 dom_id) {
  u32 cm = capmask & ~(u32)((1u << CAP_GPU) | (1u << CAP_INP) | (1u << 20));
  if (capmask & (1u << CAP_GPU))
    cm |= (1u << CAP_GPU);
  if (capmask & (1u << CAP_INP))
    cm |= (1u << CAP_INP);
  for (u32 ci = 0; g_wave3_mode && ci < CAP_POLICY_C5_SUMMARY_LEN; ++ci)
    if (CAP_POLICY_C5_SUMMARY[ci].dom_id == dom_id &&
        (g_neg_probe_mode ? CAP_POLICY_C5_SUMMARY[ci].has_netbroker_neg
                          : CAP_POLICY_C5_SUMMARY[ci].has_netbroker_primary))
      cm |= (1u << 20);
  return cm;
}

const void *const g_kcap_fsm_cfg[4] = {CAP_FSM_TEST_CB, CAP_SVC_TABLE, CAP_POLICY_C5_SUMMARY,
                                       (const void *)cap_policy_capmask};

#ifdef CAPSTONE_W1_TESTS
/* clang-format off */
#include "kcapstone_w1_tests.inc"
#include "kcapstone_w2_tests.inc"
#include "kcapstone_w3_tests.inc"
#include "kcapstone_fs_tests.inc"
/* clang-format on */
#endif

const void *const g_kcap_s1_cfg[20] = {CAP_AOST1_ED_PK,
                                       CAP_AOST1_KEY_ID,
                                       CAP_AOST1_PLAT_KEY_ID,
                                       CAP_DIGEST_AOSP1,
                                       CAP_DIGEST_AOSBS1,
                                       CAP_DIGEST_AOSD1,
                                       CAP_DIGEST_AOSH1,
                                       CAP_DIGEST_AOSN1,
                                       CAP_DIGEST_AOSN1_NEG,
                                       CAP_DIGEST_AOSI1,
                                       CAP_DIGEST_AOSI1_NEG,
                                       CAP_DIGEST_AOSI1_W1,
                                       CAP_DIGEST_AOSI1_MC,
                                       CAP_DIGEST_AOSI1_W2,
                                       (const void *)(uintptr_t)CAP_REQ_TPM,
                                       (const void *)(uintptr_t)CAP_PQ_STAGE1_ACTIVE,
                                       CAP_PQ_FN,
                                       CAP_PQ_PK,
                                       (const void *)afs_boot_verify_policy,
                                       CAP_S1_TEST_CB};
