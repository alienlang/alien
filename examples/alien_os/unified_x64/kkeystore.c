/* AlienOS Capstone V2.1 Ring-0 KeystoreCap Broker & Encrypted AOSKBLK1 CoW (kkeystore.c).
 * Thin Ring-0 lock/hardware/crypto shell backed by MIR-verified freestanding Typed Alien-S
 * leaves in capstone_ks{,2,3,4,_aead,_test}_leaves.aln. */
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
extern i64 ks3_sys_step(u8 *ctx, i64 clen, u8 *st, i64 slen, u8 *wb, i64 wlen);
extern i64 ks3_preload_step(u8 *pctx, i64 plen, u8 *st, i64 slen, const u8 *dma, i64 dlen);
extern i64 ks4_op(u8 *a, i64 alen, u8 *b, i64 blen, u8 *c, i64 clen);
extern i64 ks4_fsm_step(u8 *st, i64 slen, u8 *ctx, i64 clen, u8 *vm, i64 vmlen);
extern i64 ks_aead_init(u8 *ws, i64 wlen);
extern i64 ks_aead_eval_tag(u8 *ws, i64 wlen, const u8 *aad, i64 alen, const u8 *msg, i64 mlen);
extern i64 ks_aead_ctr_run(u8 *ws, i64 wlen, const u8 *src, i64 slen, u8 *dst, i64 dlen);
extern i64 ks_aead_open_verify(u8 *ws, i64 wlen, const u8 *aad, i64 alen, u8 *pt, i64 plen);
#ifdef CAPSTONE_W1_TESTS
extern i64 ks_test_leaf_step(u8 *ctx, i64 clen, u8 *st, i64 slen, const u8 *caps, i64 caplen);
extern i64 ks_test_leaf_query(u8 *st, i64 slen, i64 op, i64 arg);
#endif

_Static_assert(AOSK_PEND_NONE == 0u && AOSK_PEND_STAGED == 2u && ST_ND == 16 &&
                   G_DMA_STAGE_LEN == 262144ULL && AOS_EPERM == -1 && AOS_EAGAIN == -11 &&
                   AOS_ENOMEM == -12 && AOS_EINVAL == -22 && AOS_ESTALE == -117 && AOS_EREVOKED == -118 &&
                   AOS_EAOSK_STALE == -121 && AOS_ETPM_FAULT == -119 && AOS_ETPM_TAMPER == -120 &&
                   AOS_EKEY_SEALED == -123 && KS_OP_MASK_R3 == 16352u,
               "kkeystore constant ABI mismatch with capstone_ks{,2,3,4,_test}_leaves.aln");

/* Contiguous leaf-owned state: KsR3State[52808]@0, KsWorkBuf[8320]@52808, KsAtomics[144]@61128, KsPreCtx[15680]@61272. */
static u8 g_ks[76952] __attribute__((aligned(8)));
static u8 g_ks_caps[1792] __attribute__((aligned(8)));
static u8 g_ks_sys_ctx[1312] __attribute__((aligned(8)));
static u8 g_aosk_r3_key[32];
static u64 g_aosu1_svn = 1;
#define g_ks_wb (g_ks + 52808)
#define g_ks_at (g_ks + 61128)
#define g_ks_pc (g_ks + 61272)

static i64 ks_call(void *a, i64 alen, void *b, i64 blen, u64 c0, u64 c1, u64 c2, u64 op) {
    u64 c[4] = {c0, c1, c2, op};
    return ks4_op((u8 *)a, alen, (u8 *)b, blen, (u8 *)c, sizeof c);
}
static void ks_zero(void *p, u64 n) {
    if (n > 0) (void)ks_call(p, (i64)n, 0, 0, n, 0, 0, 0);
}
static i64 ks_st_locked(i64 op, i64 a0) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    i64 r = ks_call(g_ks, 52808, g_ks_sys_ctx, sizeof g_ks_sys_ctx, (u64)op, (u64)a0, 0, 1);
    spin_unlock_irqrestore(&frame_lock, rf);
    return r;
}

/* --- Constant-Time AES-256-GCM-SIV + POLYVAL via Freestanding Typed Alien-S Leaves --- */
static int ks_aead_run(const u8 key[32], const u8 nonce[12], const u8 *aad, u64 aad_len,
                       const u8 *src, u64 len, u8 *dst, u8 *tag, int is_open) {
    if (!key || !nonce || !tag || (aad_len && !aad) || (len && (!src || !dst))) return -1;
    u8 ws[2048];
    u64 cfg[7] = {[3] = (u64)(u32)is_open << 32, [4] = len, [5] = aad_len, [6] = 6};
    memcpy(cfg, nonce, 12);
    if (is_open) memcpy((u8 *)cfg + 12, tag, 16);
    int rc = -1;
    if (ks4_op(ws, sizeof ws, (u8 *)key, 32, (u8 *)cfg, sizeof cfg) == 0 && ks_aead_init(ws, sizeof ws) == 0) {
        const u8 *ap = aad_len ? aad : ws, *sp = len ? src : ws;
        u8 *dp = len ? dst : ws;
        if (is_open) {
            if (ks_aead_ctr_run(ws, sizeof ws, sp, (i64)len, dp, (i64)len) == 0)
                return (int)ks_aead_open_verify(ws, sizeof ws, ap, (i64)aad_len, dp, (i64)len);
        } else if (ks_aead_eval_tag(ws, sizeof ws, ap, (i64)aad_len, sp, (i64)len) == 0 &&
                   ks_aead_ctr_run(ws, sizeof ws, sp, (i64)len, dp, (i64)len) == 0) {
            memcpy(tag, ws + 1008, 16);
            rc = 0;
        }
    }
    ks_zero(ws, sizeof ws);
    return rc;
}

static i64 aosk_sector_aead(int is_open, u64 gen, u32 bseq, u32 wctr, u16 flags, u32 plen,
                            const u8 *inb, u8 *outb, u8 *hdr_out) {
    u8 prep[4150];
    u64 meta[8] = {0, 0, gen, gen, (u64)bseq | ((u64)wctr << 32), (u64)plen | ((u64)flags << 32), (u64)is_open, 7};
    int rc = -1;
    if (ks4_op(prep, is_open ? 104 : (i64)sizeof prep, (u8 *)(inb ? inb : (const u8 *)meta),
               is_open ? 4096 : (i64)plen, (u8 *)meta, sizeof meta) == 0) {
        if (!is_open) memcpy(outb, prep + 70, 48);
        rc = ks_aead_run(g_aosk_r3_key, prep, prep + 12, 58u, is_open ? (inb + 0x40) : (prep + 118), 4032u,
                         is_open ? outb : (outb + 0x40), is_open ? (u8 *)(inb + 0x30) : (outb + 0x30), is_open);
        if (rc == 0 && is_open && hdr_out) memcpy(hdr_out, prep + 72, 32);
    }
    ks_zero(prep, is_open ? 104u : sizeof prep);
    return rc == 0 ? 0 : AOS_EAOSK_STALE;
}

/* --- Ring-3 safe copy-in and pinned physical copyout (C2, V2.1 Section 2.3) --- */
static int ks_copy_user(unsigned caller_slot, u32 caller_dom, u64 caller_gen,
                        u64 buf_va, void *kbuf, u64 len, int to_user) {
    if (!buf_va) return 0;
    if (caller_slot >= ST_ND) {
        memcpy(to_user ? (void *)buf_va : kbuf, to_user ? kbuf : (const void *)buf_va, len);
        return 1;
    }
    u64 segs[6], uc[5] = {buf_va, len, U_LO, U_HI, 22};
    i64 np = ks4_op((u8 *)segs, sizeof segs, 0, 0, (u8 *)uc, sizeof uc);
    if (np <= 0) return 0;
    u64 frf = spin_lock_irqsave(&frame_lock), prf = spin_lock_irqsave(&permit_lock), srf = spin_lock_irqsave(&sched_lock);
    int ok = cap_dom_is_live_slot(caller_slot) &&
             ks_call(doms, sizeof doms, g_ks_at, 144, ((u64)caller_slot << 32) | caller_dom, caller_gen, 0, 11) == 1;
    i64 pa0 = ok ? upt_lookup(dom_pt(caller_slot), PG, (i64)segs[0], to_user) : -1;
    i64 pa1 = (ok && pa0 >= 0 && np == 2) ? upt_lookup(dom_pt(caller_slot), PG, (i64)segs[3], to_user) : 0;
    ok = ok && pa0 >= 0 && pa1 >= 0;
    if (ok) {
        u8 *u0 = (u8 *)(u64)pa0 + segs[1], *u1 = (u8 *)(u64)pa1;
        memcpy(to_user ? u0 : (u8 *)kbuf, to_user ? (const u8 *)kbuf : u0, segs[2]);
        if (np == 2) memcpy(to_user ? u1 : ((u8 *)kbuf + segs[2]), to_user ? ((const u8 *)kbuf + segs[2]) : u1, segs[5]);
    }
    spin_unlock_irqrestore(&sched_lock, srf);
    spin_unlock_irqrestore(&permit_lock, prf);
    spin_unlock_irqrestore(&frame_lock, frf);
    if (!ok && !to_user) ks_zero(kbuf, len);
    return ok;
}

/* --- Unified Ring-0 Keystore FSM Trampoline (driven by ks4_fsm_step) --- */
static i64 ks_run_fsm(u64 fid, u64 vm[36], const u8 *ext_buf) {
    static volatile u32 *const locks[3] = {&frame_lock, &permit_lock, &sched_lock};
    u8 *const tabs[14] = {g_ks, g_ks_at, g_ks_caps, g_ks_sys_ctx, g_ks_wb, g_ks_req_buf, g_ks_rsp_buf, g_ks_pc,
                          (u8 *)doms, (u8 *)(uintptr_t)G_DMA_STAGE, (u8 *)ext_buf, g_ks_sys_ctx + 960,
                          (u8 *)"AOSK-GEN1-EMPTY-V1", (u8 *)vm};
    static const i64 tlens[14] = {sizeof g_ks, 144, sizeof g_ks_caps, sizeof g_ks_sys_ctx, 8320, 4096, 4096, 15680,
                                  sizeof doms, (i64)G_DMA_STAGE_LEN, 4096, 32, 18, 288};
    u64 lrf[3] = {0}, rf_irq = 0;
    int prev_tmr = 0;
    vm[0] = fid;
    vm[19] = g_tpm_frozen ? 1ULL : 0ULL;
    for (i64 act; (act = ks4_fsm_step(g_ks, sizeof g_ks, g_ks_sys_ctx, sizeof g_ks_sys_ctx, (u8 *)vm, 36 * 8)),
                  (vm[19] ? (g_tpm_frozen = 1) : 0), act != 0;) {
        if (act == 99) continue;
        u64 a0 = vm[4], a1 = vm[5], a2 = vm[6], a3 = vm[7], a4 = vm[8], a5 = vm[9];
        if (act == 1) lrf[a0] = spin_lock_irqsave(locks[a0]);
        else if (act == 2) spin_unlock_irqrestore(locks[a0], lrf[a0]);
        else if (act == 3)
            vm[2] = (u64)(a2 == 0 ? ks3_sys_step(g_ks_sys_ctx, sizeof g_ks_sys_ctx, g_ks, 52808, g_ks_wb, 8320)
                        : a2 == 9 ? ks3_preload_step(g_ks_pc, 15680, g_ks, 52808, tabs[9], tlens[9])
                                  : ks4_op(tabs[a0], tlens[a0], tabs[a1], tlens[a1], (u8 *)vm + a2, (i64)a3));
        else if (act == 4)
            vm[2] = (u64)ks_copy_user((unsigned)vm[11], (u32)vm[12], vm[13], vm[14],
                                      a2 ? (a0 ? g_ks_rsp_buf : g_ks_req_buf) : (g_ks_sys_ctx + (a0 ? 1024 : 960)),
                                      a1, (int)a0);
        else if (act == 5) {
            if (a0 == 0) vm[2] = (u64)cap_ks_op_admit(g_ks_sys_ctx, 184);
            else if (a0 == 1) vm[2] = (u64)cap_aosk_fresh_admit(g_ks_sys_ctx + 704, 80);
            else if (a0 == 2) vm[2] = (u64)cap_health_begin_advance();
            else if (a0 == 3) { cap_health_finish_advance((int)a1); vm[2] = 0; }
            else if (a0 == 4) {
                int ts = cap_find_live_slot_by_dom_id((u32)a1);
                vm[2] = (u64)(i64)ts;
                vm[6] = ts >= 0 ? doms[(unsigned)ts].dom_gen : 1ULL;
            } else __asm__ volatile("pause");
        } else if (act == 6) {
            int s = 0;
            if (a0 == 4) ktpm_hkdf_sha256_pub(g_tpm_kek_root, 32, "AOSK-R3-DATA-V1", g_aosk_r3_key);
            else if (a0 == 10) {
#ifdef CAPSTONE_W1_TESTS
                if (__atomic_load_n(&g_lifecycle_lock_owner, __ATOMIC_ACQUIRE) == (int)cpu_id())
                    panic("M-3: lifecycle_lock held across TPM CRB abort");
#endif
                __asm__ volatile("pushfq; pop %0" : "=r"(rf_irq));
                prev_tmr = __atomic_exchange_n(&percpu[cpu_id()].timer_on, 0, __ATOMIC_ACQ_REL);
                if (!(rf_irq & 0x200ull)) __asm__ volatile("sti" ::: "memory");
            } else if (a0 == 11) {
                if (!(rf_irq & 0x200ull)) __asm__ volatile("cli" ::: "memory");
                __atomic_store_n(&percpu[cpu_id()].timer_on, prev_tmr, __ATOMIC_RELEASE);
            } else {
                i64 rc = (a0 == 0 || a0 == 5) ? ktpm_fresh_read(g_ks_sys_ctx + 240)
                       : (a0 == 1) ? (ktpm_fresh_write_settled(g_ks_sys_ctx + (a1 ? 352 : 240), g_ks_sys_ctx + (a1 ? 464 : 352), &s) == 0)
                       : (a0 == 2) ? ktpm_ctr_svn_increment()
                                   : (ktpm_sha256_pub("AOSK-GEN1-EMPTY-V1", 18, g_ks_sys_ctx + 576), 0);
                if (a0 == 2 && rc == 0) g_tpm_effective_svn++;
                vm[2] = (u64)rc;
            }
        } else if (act == 8) {
            u8 sc[512];
            vm[2] = (u64)cap_sha256(tabs[a0] + a1, (i64)a2, tabs[a3] + a4, 32, sc, sizeof sc);
            ks_zero(sc, sizeof sc);
        } else if (act == 9)
            vm[2] = (u64)aosk_sector_aead((int)(a0 & 1u), a1, (u32)(a0 >> 1), (u32)(a0 >> 33), (u16)a2, (u32)(a2 >> 16),
                                          tabs[a3 & 255] + (a3 >> 8), tabs[a4 & 255] + (a4 >> 8),
                                          (a5 & 255) == 255 ? NULL : (tabs[a5 & 255] + (a5 >> 8)));
        else if (act == 10)
            vm[2] = (u64)(a0 == 0 ? blk_kernel_read_timeout(a1, a2, 500) : blk_kernel_rw4k_timeout(a1, tabs[a2] + a3, (int)a4, 500));
    }
    return (i64)vm[3];
}

/* --- Public Ring-0 Keystore Entrypoints --- */
static i64 ks_fsm1(u64 fid, u64 a10, u64 a11, const u8 *ext) {
    u64 vm[36] = {[10] = a10, [11] = a11};
    i64 r = ks_run_fsm(fid, vm, ext);
    if (ext) ks_zero(vm, sizeof vm);
    return r;
}
void kkeystore_bind_init_gen(u64 init_gen) { p32(g_ks_caps, 12, (u32)init_gen); }
void kkeystore_stage1_preload_r3(void) { (void)ks_fsm1(1, 0, 0, 0); }
void kkeystore_r3_on_blk_write(u32 rel_lba, const u8 sec4k[4096]) { if (sec4k) (void)ks_fsm1(4, rel_lba, 0, sec4k); }
void kkeystore_r3_on_blk_flush(void) { (void)ks_st_locked(7, 0); }
void kkeystore_r3_invalidate_lba_locked(u32 rel_lba) { (void)ks_call(g_ks, 52808, 0, 0, 8, rel_lba, 0, 1); }
int kkeystore_r3_write_admit_locked(u32 lba) { return (int)ks_call(g_ks, 52808, 0, 0, 5, lba, 0, 1); }
void kkeystore_r3_write_done_locked(void) { (void)ks_call(g_ks, 52808, 0, 0, 6, 0, 0, 1); }
u32 kkeystore_r3_inflight_count(void) { return (u32)ks_st_locked(13, 0); }
void kkeystore_init_root(u64 aosu1_svn) { g_aosu1_svn = aosu1_svn; (void)ks_fsm1(3, KS_OP_MASK_ALL, 0, 0); }
void kkeystore_on_dom_cut1(u32 dom, u64 dying_gen) { (void)ks_call(g_ks_at, 144, 0, 0, 3, dom, dying_gen, 2); }
int kkeystore_on_dom_cut2(u32 dom, u64 dying_gen) { return (int)ks_fsm1(5, dom, dying_gen, 0); }
int kkeystore_reap_step(void) { return (int)ks_fsm1(2, 0, 0, 0); }
i64 kkeystore_stage1_verify_sigs(int frame_ok, u64 n_entries, u64 thr_release, const u64 *entries_5x, int pq_mode) {
    if (n_entries > 16ULL) return 0;
    u8 args[24 + 16 * 40 + 8];
    u64 hdr[3] = {frame_ok ? 1ULL : 0ULL, n_entries, thr_release};
    p64(args, sizeof args - 8, 8);
    i64 len = ks4_op((u8 *)entries_5x, (i64)(n_entries * 40ULL), (u8 *)hdr, sizeof hdr, args, sizeof args);
    return len < 0 ? 0 : (pq_mode ? cap_hybrid_sig_count(args, (u64)len) : cap_classical_sig_count(args, (u64)len));
}
i64 kkeystore_syscall(unsigned caller_slot, u32 caller_dom, u64 caller_gen, u64 ks_cap, u64 op, u64 arg1, u64 arg2,
                      u64 buf_va, u64 buf_len, u64 *rdx_out) {
    u64 vm[36] = {[10] = op,       [11] = caller_slot, [12] = caller_dom,      [13] = caller_gen,
                  [14] = buf_va,   [15] = buf_len,     [16] = ks_cap,          [17] = g_aosu1_svn,
                  [18] = g_tpm_effective_svn,          [20] = BOOT_ERR_CLEAN,  [21] = (arg1 | arg2) ? 1ULL : 0ULL};
    i64 rc = ks_run_fsm(0, vm, 0);
    if (rdx_out) *rdx_out = vm[20];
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
    kkeystore_init_root(rel_svn);
    ks_zero(ctx, sizeof ctx);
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
        u64 a0 = g64(ctx, 56), a1 = g64(ctx, 64), a2 = g64(ctx, 72), a3 = g64(ctx, 80), a4 = g64(ctx, 88);
        u8 *io = ctx + 256, *aux = ctx + 4352;
        i64 rc = 0;
        if (act == 1) {
            u64 rdx = 0, va = a4 == 0 ? (u64)io : (a4 == 1 ? (u64)g_aosk_r3_key : a4);
            rc = kkeystore_syscall((unsigned)a0, (u32)(a1 >> 32), 1ULL, a2, a1 & 0xFFFFFFFFULL, 0, 0, va, a3, &rdx);
            p64(ctx, 24, rdx);
        } else if (act == 2 || act == 3)
            rc = ks_aead_run(aux + 512, aux + 544, a0 ? aux + 560 : NULL, a0, aux + (act == 2 ? 624 : 752), a1,
                             aux + (act == 2 ? 752 : 896), aux + 880, act == 3);
        else if (act == 4) rc = blk_kernel_rw4k_timeout(a0, io, (int)a1, 500);
        else if (act == 5 || act == 15) {
            rc = ks_st_locked(act == 5 ? 5 : 2, (i64)a0);
            if (act == 5 && a1 && rc) (void)ks_st_locked(6, 0);
        } else if (act == 6) rc = ktpm_try_unseal_post_stage1();
        else if (act == 7) {
            rc = kkeystore_on_dom_cut2((u32)a0, a1);
            p64(ctx, 24, (u64)kkeystore_reap_step());
        } else if (act == 8 || act == 10)
            (void)ks_call(g_ks_at, 144, 0, 0, act == 8 ? 3 : 8, a0, act == 8 ? a1 : 0, 2);
        else if (act == 9) rc = (i64)cap_test_set_health_state((u32)a0);
        else if (act == 11) rc = kkeystore_stage1_verify_sigs((int)a0, a1, a2, (const u64 *)io, (int)a3);
        else if (act == 12 || act == 13)
            rc = aosk_sector_aead(act == 13, a0, (u32)a1, (u32)a2, 0u, (u32)a3, act == 12 ? io : (ctx + 34048),
                                  act == 12 ? (ctx + 34048) : io, NULL);
        else if (act == 14) rc = ks_call(io, 112, 0, 0, 0, 0, 0, 4) == 1;
        else if (act == 16) rc = cap_sha256(aux + a0, (i64)a1, aux + a2, 32, aux, 512);
        else if (act == 17) {
            if (a0 == 0) rc = ktpm_fresh_read(aux);
            else if (a0 == 4) { (void)ks_test_leaf_query(ctx, sizeof ctx, 8, 0); print((const char *)io); }
            else {
                u64 t0 = ks_rdtsc_ser(), tmp = 0;
                i64 r = (a0 == 1) ? kkeystore_syscall(ST_ND, 2u, 1ULL, (1ULL << 32), KS_OP_COUNTER_READ, 0, 0, (u64)aux + 128, 8, &tmp)
                      : (a0 == 2) ? aosk_sector_aead(0, 1ULL, (u32)a1, (u32)a1, 0u, 4032u, io, ctx + 5376, NULL)
                                  : ktpm_fresh_write(aux);
                rc = (r == 0) ? (i64)(ks_rdtsc_ser() - t0) : -1;
            }
        }
        p64(ctx, 16, (u64)rc);
    }
}
u64 kkeystore_test_q(i64 op, i64 arg) {
    if (op == 6) return (u64)ks_call(g_ks_at, 144, 0, 0, 7, 0, 0, 2);
    if (op == 2 || op == 4) return (u64)ks_test_leaf_query(g_ks, 52808, op, arg);
    u64 rf = spin_lock_irqsave(&frame_lock);
    u64 v = (u64)ks_test_leaf_query(g_ks, 52808, op, arg);
    spin_unlock_irqrestore(&frame_lock, rf);
    return v;
}
u64 kkeystore_test_mint_files_cap(u64 fgen) {
    u8 req[32];
    (void)ks_test_leaf_query(req, sizeof req, 7, 0);
    u64 prf = spin_lock_irqsave(&permit_lock);
    i64 c = ks_call(g_ks_caps, sizeof g_ks_caps, req, sizeof req, 0xFFFFFFFFULL << 32, fgen, 0, 12);
    spin_unlock_irqrestore(&permit_lock, prf);
    return c >= 0 ? (u64)c : 0ULL;
}
#endif
