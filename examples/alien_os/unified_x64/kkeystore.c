/* AlienOS Capstone V2.1 Ring-0 KeystoreCap Broker & Encrypted AOSKBLK1 CoW (kkeystore.c).
 * Thin Ring-0 lock/hardware/crypto shell backed by MIR-verified freestanding Typed Alien-S
 * leaves in capstone_ks{,2,3,4,5,_aead,_test}_leaves.aln. */
#include "kkeystore.h"
#include "kcapstone.h"
#include "ktpm.h"

static u8 g_ks_req_buf[4096] __attribute__((aligned(4096)));
static u8 g_ks_rsp_buf[4096] __attribute__((aligned(4096)));
u8 cap_pq_scratch[65536] __attribute__((aligned(4096)));

extern i64 cap_ks_op_admit(const u8 *, u64), cap_aosk_fresh_admit(const u8 *, u64),
    ks5_op(u8 *, i64, u8 *, i64, u8 *, i64), ks5_fsm_step(u8 *, i64, u8 *, i64, u8 *, i64),
    ks_aead_run2(u8 *, i64, const u8 *, i64, u8 *, i64);

_Static_assert(AOSK_PEND_NONE == 0u && AOSK_PEND_STAGED == 2u && ST_ND == 16 &&
                   G_DMA_STAGE_LEN == 262144ULL && BOOT_ERR_CLEAN == 1 && AOS_EPERM == -1 &&
                   AOS_EAGAIN == -11 && AOS_ENOMEM == -12 && AOS_EINVAL == -22 &&
                   AOS_ESTALE == -117 && AOS_EREVOKED == -118 && AOS_EAOSK_STALE == -121 &&
                   AOS_ETPM_FAULT == -119 && AOS_ETPM_TAMPER == -120 && AOS_EKEY_SEALED == -123 &&
                   KS_OP_MASK_R3 == 16352u && KS_OP_MASK_ALL == 16382u,
               "kkeystore constant ABI mismatch with capstone_ks{,2,3,4,5,_test}_leaves.aln");

u8 g_ks[83200] __attribute__((aligned(8))), g_ks_caps[1792] __attribute__((aligned(8)));
static u8 g_ks_sys_ctx[1312] __attribute__((aligned(8)));

static inline u8 *ks_bp(const u8 *ext, u64 *vm, u64 b, u64 off) {
  static u8 *const base[10] = {g_ks,
                               g_ks_caps,
                               g_ks_sys_ctx,
                               g_ks_req_buf,
                               g_ks_rsp_buf,
                               (u8 *)doms,
                               0,
                               0,
                               (u8 *)(uintptr_t)G_DMA_STAGE,
                               (u8 *)"AOSK-GEN1-EMPTY-V1"};
  return b == 6 ? ((u8 *)ext + off) : b == 7 ? ((u8 *)vm + off) : (base[b] + off);
}

i64 ks_run_fsm(u64 fid, u64 vm[64], const u8 *ext_buf) {
  static volatile u32 *const locks[3] = {&frame_lock, &permit_lock, &sched_lock};
  u64 lrf[3] = {0}, rf_irq = 0;
  int prev_tmr = 0;
  vm[0] = fid;
  vm[19] = g_tpm_frozen != 0;
  for (i64 act;
       (act = ks5_fsm_step(g_ks, sizeof g_ks, g_ks_sys_ctx, sizeof g_ks_sys_ctx, (u8 *)vm, 64 * 8)),
       (vm[19] ? (g_tpm_frozen = 1) : 0), act != 0;) {
    if (act == 99)
      continue;
    u64 a0 = vm[4], a1 = vm[5], a2 = vm[6];
    if (act == 1 || act == 2)
      act == 1 ? (void)(lrf[a0] = spin_lock_irqsave(locks[a0]))
               : spin_unlock_irqrestore(locks[a0], lrf[a0]);
    else if (act == 3 || act == 7) {
      u8 *p0 = ks_bp(ext_buf, vm, vm[36], vm[37]), *p1 = ks_bp(ext_buf, vm, vm[39], vm[40]),
         *p2 = ks_bp(ext_buf, vm, vm[42], vm[43]);
      vm[2] = (u64)(act == 3 ? ks5_op(p0, (i64)vm[38], p1, (i64)vm[41], p2, (i64)vm[44])
                             : ks_aead_run2(p0, (i64)vm[38], p1, (i64)vm[41], p2, (i64)vm[44]));
    } else if (act == 4) {
      int tu = (int)(a0 & 1u);
      u8 *kb = a2 ? (tu ? g_ks_rsp_buf : g_ks_req_buf) : (g_ks_sys_ctx + (tu ? 1024 : 960));
      if (a0 & 2u) {
        memcpy(tu ? (void *)vm[14] : kb, tu ? kb : (const void *)vm[14], a1);
        vm[2] = 1;
      } else {
        unsigned sl = (unsigned)vm[11];
        i64 p0 = cap_dom_is_live_slot(sl) ? upt_lookup(dom_pt(sl), PG, (i64)vm[56], tu) : -1;
        i64 p1 = (p0 >= 0 && vm[50] == 2) ? upt_lookup(dom_pt(sl), PG, (i64)vm[59], tu) : 0;
        vm[2] = (p0 >= 0 && p1 >= 0)
                    ? (u64)fs_copy_2page(kb, (void *)(u64)p0, (i64)vm[57], (i64)vm[58],
                                         (void *)(u64)p1, vm[50] == 2 ? (i64)vm[61] : 0, tu)
                    : 0;
      }
    } else if (act == 5) {
      if (a0 <= 1)
        vm[2] = (u64)(a0 ? cap_aosk_fresh_admit(g_ks_sys_ctx + 704, 80)
                         : cap_ks_op_admit(g_ks_sys_ctx, 184));
      else if (a0 <= 3)
        vm[2] = a0 == 2 ? (u64)cap_health_begin_advance() : (cap_health_finish_advance((int)a1), 0);
      else if (a0 == 4) {
        int ts = cap_find_live_slot_by_dom_id((u32)a1);
        vm[2] = (u64)(i64)ts;
        vm[6] = ts >= 0 ? doms[(unsigned)ts].dom_gen : 1ULL;
      } else
        __asm__ volatile("pause");
    } else if (act == 6) {
      int s = 0;
      if (a0 == 4)
        ktpm_hkdf_sha256_pub(g_tpm_kek_root, 32, "AOSK-R3-DATA-V1", g_ks + 76952);
      else if (a0 == 10) {
#ifdef CAPSTONE_W1_TESTS
        if (__atomic_load_n(&g_lifecycle_lock_owner, __ATOMIC_ACQUIRE) == (int)cpu_id())
          panic("M-3: lifecycle_lock held across TPM CRB abort");
#endif
        __asm__ volatile("pushfq; pop %0" : "=r"(rf_irq));
        prev_tmr = __atomic_exchange_n(&percpu[cpu_id()].timer_on, 0, __ATOMIC_ACQ_REL);
        if (!(rf_irq & 0x200ull))
          __asm__ volatile("sti" ::: "memory");
      } else if (a0 == 11) {
        if (!(rf_irq & 0x200ull))
          __asm__ volatile("cli" ::: "memory");
        __atomic_store_n(&percpu[cpu_id()].timer_on, prev_tmr, __ATOMIC_RELEASE);
      } else {
        i64 rc = (a0 == 0 || a0 == 5) ? ktpm_op(0, g_ks_sys_ctx + 240, NULL, NULL)
                 : (a0 == 1)          ? (ktpm_op(1, g_ks_sys_ctx + (a1 ? 464 : 352),
                                                 g_ks_sys_ctx + (a1 ? 352 : 240), &s) == 0)
                                      : ktpm_op(3, NULL, NULL, NULL);
        if (a0 == 2 && rc == 0)
          g_tpm_effective_svn++;
        vm[2] = (u64)rc;
      }
    } else if (act == 8) {
      u8 sc[512];
      vm[2] = (u64)cap_sha256(ks_bp(ext_buf, vm, vm[36], vm[37]), (i64)a2,
                              ks_bp(ext_buf, vm, vm[39], vm[40]), 32, sc, sizeof sc);
      memset(sc, 0, sizeof sc);
    } else if (act == 10)
      vm[2] = (u64)(a0 == 0 ? blk_kernel_read_timeout(a1, a2, 500)
                            : blk_kernel_rw4k_timeout(a1, ks_bp(ext_buf, vm, vm[36], vm[37]),
                                                      (int)vm[8], 500));
  }
  return (i64)vm[3];
}
