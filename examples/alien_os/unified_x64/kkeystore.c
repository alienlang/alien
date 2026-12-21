/* AlienOS Capstone V2.1 Ring-0 KeystoreCap Broker & Encrypted AOSKBLK1 CoW (kkeystore.c).
 * Thin Ring-0 lock/hardware/crypto shell backed by MIR-verified freestanding Typed Alien-S
 * leaves in capstone_ks{,2,3,4,5,_aead,_test}_leaves.aln. */
#include "kkeystore.h"
#include "kcapstone.h"
#include "ktpm.h"

/* Ring-0 bounce & PQ scratch buffers (zeroed on exit; DMA-protected). */
static u8 g_ks_req_buf[4096] __attribute__((aligned(4096)));
static u8 g_ks_rsp_buf[4096] __attribute__((aligned(4096)));
u8 cap_pq_scratch[65536] __attribute__((aligned(4096)));

/* --- Freestanding Typed Alien-S Keystore, V2.1 Decision & AEAD Leaf Prototypes --- */
extern i64 cap_ks_op_admit(const u8 *args, u64 len);
extern i64 cap_aosk_fresh_admit(const u8 *args, u64 len);
extern i64 cap_hybrid_sig_count(const u8 *args, u64 len);
extern i64 cap_classical_sig_count(const u8 *args, u64 len);
extern i64 ks5_op(u8 *a, i64 alen, u8 *b, i64 blen, u8 *c, i64 clen);
extern i64 ks5_fsm_step(u8 *st, i64 slen, u8 *ctx, i64 clen, u8 *vm, i64 vmlen);
extern i64 ks_aead_run2(u8 *ws, i64 wlen, const u8 *a, i64 alen, u8 *b, i64 blen);
#ifdef CAPSTONE_W1_TESTS
extern i64 ks_test_leaf_step(u8 *ctx, i64 clen, u8 *st, i64 slen, const u8 *caps, i64 caplen);
extern i64 ks_test_leaf_query(u8 *st, i64 slen, i64 op, i64 arg);
#endif

_Static_assert(AOSK_PEND_NONE == 0u && AOSK_PEND_STAGED == 2u && ST_ND == 16 &&
                   G_DMA_STAGE_LEN == 262144ULL && AOS_EPERM == -1 && AOS_EAGAIN == -11 &&
                   AOS_ENOMEM == -12 && AOS_EINVAL == -22 && AOS_ESTALE == -117 &&
                   AOS_EREVOKED == -118 && AOS_EAOSK_STALE == -121 && AOS_ETPM_FAULT == -119 &&
                   AOS_ETPM_TAMPER == -120 && AOS_EKEY_SEALED == -123 && KS_OP_MASK_R3 == 16352u &&
                   KS_OP_MASK_ALL == 16382u,
               "kkeystore constant ABI mismatch with capstone_ks{,2,3,4,5,_test}_leaves.aln");

/* Contiguous leaf-owned state: KsR3State[52808]@0, KsWorkBuf[8320]@52808, KsAtomics[144]@61128,
 * KsPreCtx[15680]@61272, r3_key[32]@76952, aosu1_svn@76984, aead_ws[2048]@76992, prep[4152]@79040.
 */
static u8 g_ks[83200] __attribute__((aligned(8)));
static u8 g_ks_caps[1792] __attribute__((aligned(8)));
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

/* --- Unified Ring-0 Keystore FSM Trampoline (driven by ks5_fsm_step) --- */
static i64 ks_run_fsm(u64 fid, u64 vm[64], const u8 *ext_buf) {
  static volatile u32 *const locks[3] = {&frame_lock, &permit_lock, &sched_lock};
  u64 lrf[3] = {0}, rf_irq = 0;
  int prev_tmr = 0;
  vm[0] = fid;
  vm[19] = g_tpm_frozen ? 1ULL : 0ULL;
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
        if ((vm[2] = (u64)(p0 >= 0 && p1 >= 0))) {
          u8 *u0 = (u8 *)(u64)p0 + vm[57], *u1 = (u8 *)(u64)p1;
          memcpy(tu ? u0 : kb, tu ? kb : u0, vm[58]);
          if (vm[50] == 2)
            memcpy(tu ? u1 : (kb + vm[58]), tu ? (kb + vm[58]) : u1, vm[61]);
        }
      }
    } else if (act == 5) {
      if (a0 == 0 || a0 == 1)
        vm[2] = (u64)(a0 ? cap_aosk_fresh_admit(g_ks_sys_ctx + 704, 80)
                         : cap_ks_op_admit(g_ks_sys_ctx, 184));
      else if (a0 == 2 || a0 == 3)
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

/* --- Public Ring-0 Keystore Entrypoints --- */
i64 kkeystore_op(u64 kind, u64 a0, u64 a1, const u8 *buf) {
  if (kind == 4 && !buf)
    return 0;
  u64 vm[64] = {0};
  vm[10] = a0;
  vm[11] = a1;
  i64 r = ks_run_fsm(kind == 0 ? 17 : kind, vm, buf);
  if (buf)
    memset(vm, 0, sizeof vm);
  return r;
}
i64 kkeystore_stage1_verify_sigs(int frame_ok, u64 n_entries, u64 thr_release,
                                 const u64 *entries_5x, int pq_mode) {
  if (n_entries > 16ULL)
    return 0;
  u8 args[24 + 16 * 40 + 8];
  u64 hdr[3] = {frame_ok ? 1ULL : 0ULL, n_entries, thr_release};
  p64(args, sizeof args - 8, 8);
  i64 len =
      ks5_op((u8 *)entries_5x, (i64)(n_entries * 40ULL), (u8 *)hdr, sizeof hdr, args, sizeof args);
  return len < 0 ? 0
                 : (pq_mode ? cap_hybrid_sig_count(args, (u64)len)
                            : cap_classical_sig_count(args, (u64)len));
}
i64 kkeystore_syscall(unsigned caller_slot, u32 caller_dom, u64 caller_gen, u64 ks_cap, u64 op,
                      u64 arg1, u64 arg2, u64 buf_va, u64 buf_len, u64 *rdx_out) {
  u64 vm[64] = {0};
  u64 a[12] = {op,
               caller_slot,
               caller_dom,
               caller_gen,
               buf_va,
               buf_len,
               ks_cap,
               0,
               g_tpm_effective_svn,
               0,
               BOOT_ERR_CLEAN,
               (arg1 | arg2) ? 1ULL : 0ULL};
  memcpy(vm + 10, a, sizeof a);
  i64 rc = ks_run_fsm(0, vm, 0);
  if (rdx_out)
    *rdx_out = vm[20];
  return rc;
}

#ifdef CAPSTONE_W1_TESTS
static inline u64 ks_rdtsc_ser(void) {
  u32 lo = 0, hi = 0;
  __asm__ volatile("lfence\n\trdtsc\n\tlfence" : "=a"(lo), "=d"(hi)::"memory");
  return ((u64)hi << 32) | (u64)lo;
}
void kkeystore_run_v21_test(u64 mode, u64 rel_svn) {
  static u8 ctx[38144] __attribute__((aligned(8)));
  kkeystore_op(3, rel_svn, 0, 0);
  memset(ctx, 0, sizeof ctx);
  p64(ctx, 0, mode);
  p64(ctx, 32, rel_svn);
  for (;;) {
    p64(ctx, 40, g_tpm_effective_svn);
    p64(ctx, 48, g_tpm_nv_write_count);
    i64 act = ks_test_leaf_step(ctx, sizeof ctx, g_ks, 52808, g_ks_caps, sizeof g_ks_caps);
    if (act <= 0) {
      print(act == 0 ? "CAPSTONE_V21_TEST PASS " : "CAPSTONE_V21_TEST FAIL ");
      print(act == 0 || ctx[224] ? (const char *)(ctx + 224) : "ks_script_fail");
      print("\n");
      poweroff(act != 0);
    }
    u64 a0 = g64(ctx, 56), a1 = g64(ctx, 64), a2 = g64(ctx, 72), a3 = g64(ctx, 80),
        a4 = g64(ctx, 88);
    u8 *io = ctx + 256, *aux = ctx + 4352;
    i64 rc = 0;
    if (act == 1) {
      u64 rdx = 0, va = a4 == 0   ? (u64)io
                        : a4 == 1 ? (u64)(g_ks + 76952)
                        : a4 == 2 ? (u64)(aux + 128)
                                  : a4;
      rc = kkeystore_syscall((unsigned)a0, (u32)(a1 >> 32), 1ULL, a2, a1 & 0xFFFFFFFFULL, 0, 0, va,
                             a3, &rdx);
      p64(ctx, 24, rdx);
    } else if (act == 2)
      rc = ks_aead_run2(ctx + 24576, 2048, ctx + a0, (i64)a1, ctx + a2, (i64)a3);
    else if (act == 4)
      rc = blk_kernel_rw4k_timeout(a0, io, (int)a1, 500);
    else if (act == 5) {
      u64 vm[64] = {0};
      memcpy(vm + 10, ctx + 184, 40);
      rc = ks_run_fsm(a0, vm, ctx);
    } else if (act == 6)
      rc = ktpm_op((int)a0, aux, 0, 0);
    else if (act == 9)
      rc = (i64)cap_test_set_health_state((u32)a0);
    else if (act == 11)
      rc = kkeystore_stage1_verify_sigs((int)a0, a1, a2, (const u64 *)io, (int)a3);
    else if (act == 16)
      rc = cap_sha256(aux + a0, (i64)a1, aux + a2, 32, aux, 512);
    else if (act == 17)
      rc = (i64)ks_rdtsc_ser();
    else if (act == 18)
      print((const char *)io);
    p64(ctx, 16, (u64)rc);
  }
}
u64 kkeystore_test_q(i64 op, i64 arg) {
  if (op == 6)
    return (u64)kkeystore_op(14, 7, 0, 0);
  if (op == 2 || op == 4)
    return (u64)ks_test_leaf_query(g_ks, 52808, op, arg);
  u64 rf = spin_lock_irqsave(&frame_lock);
  u64 v = (u64)ks_test_leaf_query(g_ks, 52808, op, arg);
  spin_unlock_irqrestore(&frame_lock, rf);
  return v;
}
u64 kkeystore_test_mint_files_cap(u64 fgen) { return (u64)kkeystore_op(16, fgen, 0, 0); }
#endif
