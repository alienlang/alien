/* AlienOS Capstone V2.1 Ring-0 KeystoreCap Broker & Encrypted AOSKBLK1 CoW (kkeystore.c).
 * Thin Ring-0 lock/hardware/crypto shell backed by MIR-verified freestanding Typed Alien-S
 * leaves in capstone_ks{,2,3,_aead,_test}_leaves.aln. */
#include "kkeystore.h"
#include "kcapstone.h"
#include "ktpm.h"

extern volatile u32 permit_lock;
extern int cap_dom_is_live_slot(unsigned s);
extern int cap_find_live_slot_by_dom_id(u32 dom_id);

/* Ring-0 bounce & PQ scratch buffers (zeroed on exit; DMA-protected). */
u8 g_ks_req_buf[4096] __attribute__((aligned(4096)));
u8 g_ks_rsp_buf[4096] __attribute__((aligned(4096)));
u8 cap_pq_scratch[65536] __attribute__((aligned(4096)));

/* --- Freestanding Typed Alien-S Keystore & AEAD Leaf Prototypes (capstone_ks{,2,3,_aead}_leaves.aln) --- */
extern i64 ks_zero_range(u8 *buf, i64 blen, i64 off, i64 n);
extern i64 ks_leaf_anchor_wellformed(const u8 *a, i64 alen);
extern i64 ks_leaf_seal_prep(const u8 *inb, i64 ilen, const u8 *pt, i64 ptlen, u8 *out, i64 olen);
extern i64 ks_leaf_unseal_prep(const u8 *sec, i64 slen, const u8 *uuid, i64 ulen, u8 *out, i64 olen);
extern i64 ks_leaf_cap_mint_direct(u8 *caps, i64 clen, const u8 *req, i64 rlen, i64 pinfo, i64 tgt_gen);
extern i64 ks_leaf_pack_sig_args(const u8 *ents, i64 elen, const u8 *hdr, i64 hlen, u8 *out, i64 olen);
extern i64 ks_leaf_aead_prep(u8 *ws, i64 wlen, const u8 *key, i64 klen, const u8 *nonce, i64 nlen);
extern i64 ks_leaf_check_user_range(i64 va, i64 blen, i64 u_lo, i64 u_hi);
extern i64 ks_leaf_r3_state_op(u8 *st, i64 slen, i64 op, i64 a0, i64 a1);
extern i64 ks3_atomic_op(u8 *at, i64 alen, i64 op, i64 a0, i64 a1);
extern i64 ks3_framelock_op(u8 *st, i64 slen, u8 *ctx, i64 clen, i64 op, i64 arg);
extern i64 ks3_r3_blk_write(u8 *st, i64 slen, const u8 *sec, i64 seclen, const u8 *meta, i64 mlen);
extern i64 ks3_sys_init(u8 *ctx, i64 clen, u8 *caps, i64 caplen, const u8 *args, i64 alen);
extern i64 ks3_cap_op(u8 *caps, i64 caplen, i64 op, i64 a0, i64 a1, i64 a2);
extern i64 ks3_dom_live_chk(const u8 *doms_p, i64 dlen, const u8 *at, i64 alen, i64 slot_dom, i64 gen);
extern i64 ks3_permit_op(u8 *caps, i64 caplen, u8 *ctx, i64 clen);
extern i64 ks3_sys_step(u8 *ctx, i64 clen, u8 *st, i64 slen, u8 *wb, i64 wlen);
extern i64 ks3_preload_step(u8 *pctx, i64 plen, u8 *st, i64 slen, const u8 *dma, i64 dlen);
#ifdef CAPSTONE_W1_TESTS
extern i64 ks_test_leaf_step(u8 *ctx, i64 clen, u8 *st, i64 slen, const u8 *caps, i64 caplen);
extern i64 ks_test_leaf_query(u8 *st, i64 slen, i64 op, i64 arg);
#endif
extern i64 ks_aead_init(u8 *ws, i64 wlen);
extern i64 ks_aead_eval_tag(u8 *ws, i64 wlen, const u8 *aad, i64 alen, const u8 *msg, i64 mlen);
extern i64 ks_aead_ctr_run(u8 *ws, i64 wlen, const u8 *src, i64 slen, u8 *dst, i64 dlen);
extern i64 ks_aead_open_verify(u8 *ws, i64 wlen, const u8 *aad, i64 alen, u8 *pt, i64 plen);

#define CAP_R3_MANIFEST_SLOT_A 8208ULL
#define CAP_R3_MANIFEST_SLOT_B 8216ULL

_Static_assert(AOSK_PEND_NONE == 0u && AOSK_PEND_STAGED == 2u && ST_ND == 16 &&
                   G_DMA_STAGE_LEN == 262144ULL && CAP_R3_MANIFEST_SLOT_A == 8208ULL &&
                   CAP_R3_MANIFEST_SLOT_B == 8216ULL && AOS_EAOSK_STALE == -121 &&
                   AOS_ETPM_FAULT == -119 && AOS_ETPM_TAMPER == -120 && AOS_EKEY_SEALED == -123,
               "kkeystore constant ABI mismatch with capstone_ks{,2,3,_test}_leaves.aln");

/* Leaf-owned aligned state backing buffers (layouts verified in capstone_ks{,2,3}_leaves.aln). */
static u8 g_ks_at[144] __attribute__((aligned(8)));
static u8 g_ks_caps[1792] __attribute__((aligned(8)));
static u8 g_ks[52808] __attribute__((aligned(8)));
static u8 g_ks_sys_ctx[1312] __attribute__((aligned(8)));
static u8 g_ks_wb[8320] __attribute__((aligned(8)));
static u64 g_aosu1_svn = 1;
static const u8 STORE_REGION3[16] = { 'A','O','S','K','R','E','G','I','O','N','3',0,0,0,0,1 };
static u8 g_aosk_r3_key[32];

static void ks_zero(void *p, u64 n) {
    if (n > 0) (void)ks_zero_range((u8 *)p, (i64)n, 0, (i64)n);
}

static inline u32 ks_le32(const u8 *p) { u32 v; __builtin_memcpy(&v, p, 4); return v; }
static inline u64 ks_le64(const u8 *p) { u64 v; __builtin_memcpy(&v, p, 8); return v; }
static inline void ks_wr_le32(u8 *p, u32 v) { __builtin_memcpy(p, &v, 4); }
static inline void ks_wr_le64(u8 *p, u64 v) { __builtin_memcpy(p, &v, 8); }
static i64 ks_st_op(i64 op, i64 a0, i64 a1) { return ks_leaf_r3_state_op(g_ks, sizeof g_ks, op, a0, a1); }
static i64 ks_at_op(i64 op, i64 a0, i64 a1) { return ks3_atomic_op(g_ks_at, sizeof g_ks_at, op, a0, a1); }

static i64 ks_st_locked(i64 op, i64 a0) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    i64 r = ks_st_op(op, a0, 0);
    spin_unlock_irqrestore(&frame_lock, rf);
    return r;
}

static i64 ks_fl_op(i64 op, i64 arg) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    i64 r = ks3_framelock_op(g_ks, sizeof g_ks, g_ks_sys_ctx, sizeof g_ks_sys_ctx, op, arg);
    spin_unlock_irqrestore(&frame_lock, rf);
    return r;
}

int aosk_anchor_wellformed(const u8 a[112]) { return ks_leaf_anchor_wellformed(a, 112) == 1; }

/* --- Constant-Time AES-256-GCM-SIV + POLYVAL via Freestanding Typed Alien-S Leaves --- */
static int ks_aead_run(const u8 key[32], const u8 nonce[12], const u8 *aad, u64 aad_len,
                       const u8 *src, u64 len, u8 *dst, u8 *tag, int is_open) {
    if (!key || !nonce || !tag || len > (1ULL << 36) || aad_len > (1ULL << 36)) return -1;
    if ((aad_len > 0 && !aad) || (len > 0 && (!src || !dst))) return -1;
    u8 ws[2048];
    if (ks_leaf_aead_prep(ws, sizeof ws, key, 32, nonce, 12) != 0) return -1;
    if (is_open) memcpy(ws + 48, tag, 16);
    const u8 *ap = aad_len ? aad : ws;
    const u8 *sp = len ? src : ws;
    u8 *dp = len ? dst : ws;
    int rc = -1;
    if (ks_aead_init(ws, sizeof ws) == 0) {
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

int cap_aes256_gcm_siv_seal(const u8 key[32], const u8 nonce[12], const u8 *aad, u64 aad_len,
                            const u8 *pt, u64 pt_len, u8 *ct_out, u8 tag_out[16]) {
    return ks_aead_run(key, nonce, aad, aad_len, pt, pt_len, ct_out, tag_out, 0);
}

int cap_aes256_gcm_siv_open(const u8 key[32], const u8 nonce[12], const u8 *aad, u64 aad_len,
                            const u8 *ct, u64 ct_len, const u8 tag[16], u8 *pt_out) {
    return ks_aead_run(key, nonce, aad, aad_len, ct, ct_len, pt_out, (u8 *)tag, 1);
}

static i64 aosk_sector_aead(int is_open, u64 gen, u32 bseq, u32 wctr, u16 flags, u32 plen,
                            const u8 *inb, u8 *outb, u8 *hdr_out) {
    u8 prep[4150];
    int rc = -1;
    if (is_open) {
        if (ks_leaf_unseal_prep(inb, 4096, STORE_REGION3, 16, prep, 104) == 0) {
            rc = ks_aead_run(g_aosk_r3_key, prep, prep + 12, 58u, inb + 0x40, 4032u, outb, (u8 *)(inb + 0x30), 1);
            if (rc == 0 && hdr_out) memcpy(hdr_out, prep + 72, 32);
        }
    } else {
        u64 meta[6] = { 0, 0, gen, gen, (u64)bseq | ((u64)wctr << 32), (u64)plen | ((u64)flags << 32) };
        u8 tag[16];
        memcpy(meta, STORE_REGION3, 16);
        if (ks_leaf_seal_prep((const u8 *)meta, 46, inb ? inb : (const u8 *)meta, (i64)plen, prep, sizeof prep) == 0) {
            memcpy(outb, prep + 70, 48);
            rc = ks_aead_run(g_aosk_r3_key, prep, prep + 12, 58u, prep + 118, 4032u, outb + 0x40, tag, 0);
            if (rc == 0) memcpy(outb + 0x30, tag, 16);
        }
        ks_zero(tag, sizeof tag);
    }
    ks_zero(prep, is_open ? 104u : sizeof prep);
    return rc == 0 ? 0 : AOS_EAOSK_STALE;
}

/* --- Stage-1 Preload, Region-3 Block Hooks & Initialization --- */
void kkeystore_bind_init_gen(u64 init_gen) { ks_wr_le32(g_ks_caps + 12, (u32)init_gen); }

void kkeystore_stage1_preload_r3(void) {
    static u8 pc[15680] __attribute__((aligned(8)));
    ks_zero(pc, sizeof pc);
    for (;;) {
        i64 act = ks3_preload_step(pc, sizeof pc, g_ks, sizeof g_ks,
                                   (const u8 *)(uintptr_t)G_DMA_STAGE, (i64)G_DMA_STAGE_LEN);
        if (act == 0) break;
        u64 a0 = ks_le64(pc + 64), a1 = ks_le64(pc + 72);
        i64 rc = (act == 1) ? blk_kernel_read_timeout(a0, a1, 500)
               : (act == 2) ? blk_kernel_rw4k_timeout(a0 == 0 ? CAP_R3_MANIFEST_SLOT_A : CAP_R3_MANIFEST_SLOT_B,
                                                      g_ks + 44616 + a0 * 4096, 0, 500)
               : (act == 3) ? aosk_sector_aead(1, 0, 0, 0, 0, 0, g_ks + 44616 + a0 * 4096, pc + 11648, pc + 80)
               : (act == 5) ? blk_kernel_rw4k_timeout(a0, pc + 7552, 0, 500)
                            : aosk_sector_aead(1, 0, 0, 0, 0, 0, pc + 7552, pc + 11648, NULL);
        ks_wr_le64(pc + 56, (u64)rc);
    }
    ks_zero(pc, sizeof pc);
}

void kkeystore_r3_on_blk_write(u32 rel_lba, const u8 sec4k[4096]) {
    if (rel_lba >= 256u || !sec4k) return;
    u8 meta[40];
    u8 sc[512];
    ks_zero(meta, sizeof meta);
    u32 hsha = (cap_sha256(sec4k, 4096, meta, 32, sc, sizeof sc) == 0) ? 1u : 0u;
    ks_wr_le32(meta + 32, rel_lba);
    ks_wr_le32(meta + 36, hsha);
    u64 rf = spin_lock_irqsave(&frame_lock);
    (void)ks3_r3_blk_write(g_ks, sizeof g_ks, sec4k, 4096, meta, sizeof meta);
    spin_unlock_irqrestore(&frame_lock, rf);
    ks_zero(meta, sizeof meta);
    ks_zero(sc, sizeof sc);
}

void kkeystore_r3_on_blk_flush(void) { (void)ks_st_locked(7, 0); }
void kkeystore_r3_invalidate_lba_locked(u32 rel_lba) { (void)ks_st_op(8, (i64)rel_lba, 0); }
int kkeystore_r3_write_admit_locked(u32 lba) { return (int)ks_st_op(5, (i64)lba, 0); }
void kkeystore_r3_write_done_locked(void) { (void)ks_st_op(6, 0, 0); }
int kkeystore_r3_write_admit(u32 lba) { return (int)ks_st_locked(5, (i64)lba); }
void kkeystore_r3_write_done(void) { (void)ks_st_locked(6, 0); }

u32 kkeystore_r3_inflight_count(void) { return (u32)ks_fl_op(8, 0); }

void kkeystore_init_root(u64 aosu1_svn) {
    u64 prf = spin_lock_irqsave(&permit_lock);
    (void)ks3_cap_op(g_ks_caps, sizeof g_ks_caps, 0, KS_OP_MASK_ALL, 0, 0);
    (void)ks_at_op(9, 0, 0);
    g_aosu1_svn = aosu1_svn;
    spin_unlock_irqrestore(&permit_lock, prf);
    (void)ks_st_locked(0, 0);
    (void)ks_st_op(12, 0, 1);
    ktpm_hkdf_sha256_pub(g_tpm_kek_root, 32, "AOSK-R3-DATA-V1", g_aosk_r3_key);
}

/* --- Pending-Transaction Abort & Domain Retirement Hooks --- */
static i64 aosk_internal_abort_pending(void) {
    u8 *cur = g_ks_sys_ctx + 240;
    u8 *nxt = g_ks_sys_ctx + 352;
    i64 mode = ks3_framelock_op(g_ks, sizeof g_ks, g_ks_sys_ctx, sizeof g_ks_sys_ctx, 7, ktpm_fresh_read(cur));
    if (mode == 2) {
        int settled = 0;
        if (ktpm_fresh_write_settled(cur, nxt, &settled) != 0) mode = 0;
    }
    if (mode == 0) g_tpm_frozen = 1;
    return ks_fl_op(6, mode);
}

void kkeystore_on_dom_cut1(u32 dom, u64 dying_gen) { (void)ks_at_op(3, (i64)dom, (i64)dying_gen); }

int kkeystore_on_dom_cut2(u32 dom, u64 dying_gen) {
    u64 prf = spin_lock_irqsave(&permit_lock);
    (void)ks3_cap_op(g_ks_caps, sizeof g_ks_caps, 2, (i64)dom, (i64)dying_gen, 0);
    spin_unlock_irqrestore(&permit_lock, prf);
    if (dom == 3u) {
        (void)ks_at_op(4, (i64)dying_gen, 0);
        return 0;
    }
    return 1;
}

int kkeystore_reap_step(void) {
    i64 pend = ks_at_op(5, 0, 0);
    if (pend <= 0) return pend < 0 ? 1 : 0;
    i64 pre = ks_fl_op(4, pend);
    int done = 0;
    if (pre != 0) {
        if (pre == 1) {
#ifdef CAPSTONE_W1_TESTS
            if (__atomic_load_n(&g_lifecycle_lock_owner, __ATOMIC_ACQUIRE) == (int)cpu_id())
                panic("M-3: lifecycle_lock held across TPM CRB abort");
#endif
            u64 rf_irq;
            __asm__ volatile("pushfq; pop %0" : "=r"(rf_irq));
            unsigned c0 = cpu_id();
            int prev_tmr = __atomic_exchange_n(&percpu[c0].timer_on, 0, __ATOMIC_ACQ_REL);
            if (!(rf_irq & 0x200ull)) __asm__ volatile("sti" ::: "memory");
            (void)aosk_internal_abort_pending();
            if (!(rf_irq & 0x200ull)) __asm__ volatile("cli" ::: "memory");
            __atomic_store_n(&percpu[c0].timer_on, prev_tmr, __ATOMIC_RELEASE);
        }
        done = (int)ks_fl_op(5, g_tpm_frozen ? 1 : 0);
    }
    return (int)ks_at_op(6, pend, done);
}

/* --- Ring-3 safe copy-in and pinned physical copyout (C2, V2.1 §2.3) --- */
static int ks_copy_user(unsigned caller_slot, u32 caller_dom, u64 caller_gen,
                        u64 buf_va, void *kbuf, u64 len, int to_user) {
    if (buf_va == 0) return 0;
    if (caller_slot >= ST_ND) {
        if (to_user) memcpy((void *)buf_va, kbuf, (size_t)len);
        else memcpy(kbuf, (const void *)buf_va, (size_t)len);
        return 1;
    }
    if (ks_leaf_check_user_range((i64)buf_va, (i64)len, (i64)U_LO, (i64)U_HI) != 1) return 0;
    u64 frf = spin_lock_irqsave(&frame_lock), prf = spin_lock_irqsave(&permit_lock), srf = spin_lock_irqsave(&sched_lock);
    int ok = cap_dom_is_live_slot(caller_slot) &&
             ks3_dom_live_chk((const u8 *)doms, sizeof doms, g_ks_at, sizeof g_ks_at,
                              (i64)(((u64)caller_slot << 32) | caller_dom), (i64)caller_gen) == 1;
    u8 *pt = ok ? dom_pt(caller_slot) : 0;
    for (int pass = to_user ? 0 : 1; pass < 2 && ok; pass++) {
        for (u64 done = 0; ok && done < len;) {
            u64 cur_va = buf_va + done, off = cur_va & (PG - 1ULL);
            u64 chunk = (PG - off < len - done) ? (PG - off) : (len - done);
            i64 pa = upt_lookup(pt, PG, (i64)(cur_va & ~(PG - 1ULL)), to_user);
            if (pa < 0) { ok = 0; break; }
            if (pass == 1)
                memcpy(to_user ? ((u8 *)(u64)pa + off) : ((u8 *)kbuf + done),
                       to_user ? ((const u8 *)kbuf + done) : ((const u8 *)(u64)pa + off), (size_t)chunk);
            done += chunk;
        }
    }
    spin_unlock_irqrestore(&sched_lock, srf);
    spin_unlock_irqrestore(&permit_lock, prf);
    spin_unlock_irqrestore(&frame_lock, frf);
    if (!ok && !to_user) ks_zero(kbuf, len);
    return ok;
}

/* --- Stage-1 Signature Conjunction & Syscall Helpers --- */
i64 kkeystore_stage1_verify_sigs(int frame_ok, u64 n_entries, u64 thr_release,
                                 const u64 *entries_5x, int pq_mode) {
    if (n_entries > 16ULL) return 0;
    u8 args[24 + 16 * 40];
    u64 hdr[3] = { frame_ok ? 1ULL : 0ULL, n_entries, thr_release };
    i64 len = ks_leaf_pack_sig_args((const u8 *)entries_5x, (i64)(n_entries * 40ULL), (const u8 *)hdr, sizeof hdr,
                                    args, sizeof args);
    return len < 0 ? 0 : (pq_mode ? cap_hybrid_sig_count(args, (u64)len) : cap_classical_sig_count(args, (u64)len));
}

static i64 ks_freeze_and_drain_r3(void) {
    i64 st = ks_fl_op(1, 0);
    if (st < 0) return st;
    for (u32 spin = 0; st == 0 && spin < 100000u; spin++) {
        __asm__ volatile("pause");
        st = ks_fl_op(2, 0);
    }
    return st ? 0 : ks_fl_op(3, 0);
}

static i64 ks_exec_cap_mint(unsigned caller_slot, u32 tgt_dom, const u8 *c) {
    u64 srf = spin_lock_irqsave(&sched_lock);
    int tslot = cap_find_live_slot_by_dom_id(tgt_dom);
    u64 tgt_gen = (tslot >= 0) ? doms[(unsigned)tslot].dom_gen : 1ULL;
    spin_unlock_irqrestore(&sched_lock, srf);
    if (tslot < 0 && caller_slot < ST_ND) return AOS_ESTALE;
    i64 minted = -1;
    int tgt_dead = 0;
    u64 prf = spin_lock_irqsave(&permit_lock);
    if (caller_slot < ST_ND) {
        u64 srf2 = spin_lock_irqsave(&sched_lock);
        int t2 = cap_find_live_slot_by_dom_id(tgt_dom);
        tgt_dead = (t2 < 0 || !ks3_dom_live_chk((const u8 *)doms, sizeof doms, g_ks_at, sizeof g_ks_at,
                                                (i64)(((u64)(unsigned)t2 << 32) | tgt_dom), (i64)tgt_gen));
        spin_unlock_irqrestore(&sched_lock, srf2);
    } else {
        tgt_dead = (int)ks_at_op(2, (i64)tgt_dom, (i64)tgt_gen);
    }
    if (!tgt_dead)
        minted = ks_leaf_cap_mint_direct(g_ks_caps, sizeof g_ks_caps, c + 960, 32,
                                         (i64)((ks_le64(c + 1184) << 32) | (u64)ks_le32(c + 200)), (i64)tgt_gen);
    spin_unlock_irqrestore(&permit_lock, prf);
    return minted == -2 ? AOS_EREVOKED : (tgt_dead ? AOS_ESTALE : (minted < 0 ? AOS_ENOMEM : minted));
}

/* --- SYS_KEYSTORE_OP (27) Dispatcher (driven by ks3_sys_step) --- */
i64 kkeystore_syscall(unsigned caller_slot, u32 caller_dom, u64 caller_gen,
                      u64 ks_cap, u64 op, u64 arg1, u64 arg2,
                      u64 buf_va, u64 buf_len, u64 *rdx_out) {
    if (rdx_out) *rdx_out = BOOT_ERR_CLEAN;
    if (arg1 != 0 || arg2 != 0 || op < KS_OP_COUNTER_READ || op > KS_OP_AOSK_ATTACH_READ) return AOS_EINVAL;
    if (caller_dom != 2u && caller_dom != 3u) return AOS_EPERM;
    {
        u64 prf = spin_lock_irqsave(&permit_lock);
        i64 pre = ks3_cap_op(g_ks_caps, sizeof g_ks_caps, 1, (i64)ks_cap, (i64)caller_dom, (i64)caller_gen);
        spin_unlock_irqrestore(&permit_lock, prf);
        if (pre < 0) return (pre == -1) ? AOS_EREVOKED : AOS_EPERM;
    }
    if (!ks_at_op(0, 0, 0)) return AOS_EAGAIN;

    u8 *c = g_ks_sys_ctx;
    u8 *wb = g_ks_wb;
    u64 args[10] = {
        op, caller_slot, caller_dom, caller_gen, buf_va, buf_len, ks_cap,
        ks_at_op(2, (i64)caller_dom, (i64)caller_gen) ? 1ULL : 0ULL, g_aosu1_svn, g_tpm_effective_svn
    };
    ks_wr_le64(wb + 8256, 0);
    ks_wr_le64(wb + 8264, 0);
    int used_wb = 0;

    u64 prf = spin_lock_irqsave(&permit_lock);
    i64 auth_slot = ks3_sys_init(c, sizeof g_ks_sys_ctx, g_ks_caps, sizeof g_ks_caps, (const u8 *)args, sizeof args);
    spin_unlock_irqrestore(&permit_lock, prf);
    if (auth_slot < 0) {
        (void)ks_at_op(1, 0, 0);
        return (auth_slot == -1) ? AOS_EREVOKED : AOS_EPERM;
    }
    u64 rf = spin_lock_irqsave(&frame_lock);
    ks_wr_le64(c + 1144, g_ks[102] ? 1ULL : 0ULL);
    spin_unlock_irqrestore(&frame_lock, rf);

    for (;;) {
        ks_wr_le64(c + 1152, g_tpm_frozen ? 1ULL : 0ULL);
        i64 act = ks3_sys_step(c, sizeof g_ks_sys_ctx, g_ks, sizeof g_ks, wb, sizeof g_ks_wb);
        if (ks_le64(c + 1152)) g_tpm_frozen = 1;
        if (act == 0) {
            i64 rc = (i64)ks_le64(c + 1216);
            u64 rdx = ks_le64(c + 1224);
            if (ks_le64(c + 1200)) ks_zero(g_ks_req_buf, ks_le64(c + 1200));
            if (ks_le64(c + 1208)) ks_zero(g_ks_rsp_buf, ks_le64(c + 1208));
            if (used_wb) ks_zero(wb, sizeof g_ks_wb);
            if (op != KS_OP_COUNTER_READ) memset(c, 0, sizeof g_ks_sys_ctx);
            if (rdx_out && rdx != ~0ULL) *rdx_out = rdx;
            (void)ks_at_op(1, 0, 0);
            return rc;
        }
        u64 a0 = ks_le64(c + 1232), a1 = ks_le64(c + 1240), a2 = ks_le64(c + 1248), a3 = ks_le64(c + 1256);
        if (act == 1) {
            void *kb = a2 ? (a0 ? (void *)g_ks_rsp_buf : (void *)g_ks_req_buf)
                          : (a0 ? (void *)(c + 1024) : (void *)(c + 960));
            i64 ok = ks_copy_user(caller_slot, caller_dom, caller_gen, buf_va, kb, a1, (int)a0);
            ks_wr_le64(c + 1192, (u64)ok);
            if (!a0 && a2 && ok && a1 >= 24) memcpy(c + 960, g_ks_req_buf, 24);
        } else if (act == 2) {
            ks_wr_le64(c + 1192, (u64)((a0 == 0) ? cap_ks_op_admit(c, 184) : cap_aosk_fresh_admit(c + 704, 80)));
        } else if (act == 3) {
            int s = 0;
            i64 rc = (a0 == 0 || a0 == 5) ? ktpm_fresh_read(c + 240)
                   : (a0 == 1) ? (ktpm_fresh_write_settled(a1 ? (c + 352) : (c + 240), a1 ? (c + 464) : (c + 352), &s) == 0 ? 1 : 0)
                   : (a0 == 2) ? ktpm_ctr_svn_increment()
                   : (a0 == 3) ? (ktpm_sha256_pub("AOSK-GEN1-EMPTY-V1", 18, c + 576), 0)
                               : aosk_internal_abort_pending();
            if (a0 == 2 && rc == 0) g_tpm_effective_svn++;
            ks_wr_le64(c + 1192, (u64)rc);
        } else if (act == 4) {
            if (a3 == 4) ks_wr_le64(c + 1192, (u64)ks_freeze_and_drain_r3());
            else {
                if (a3 == 2) g_tpm_frozen = 1;
                (void)ks_fl_op(0, g_tpm_frozen ? 1 : 0);
            }
        } else if (act == 5) {
            if (a0 == 0) ks_wr_le64(c + 1192, (u64)cap_health_begin_advance());
            else if (a0 == 1) {
                cap_health_finish_advance((int)a1);
                ks_wr_le64(c + 1192, 0);
            } else if (a0 == 3) ks_wr_le64(c + 1192, (u64)ks_exec_cap_mint(caller_slot, (u32)a1, c));
            else {
                prf = spin_lock_irqsave(&permit_lock);
                (void)ks3_permit_op(g_ks_caps, sizeof g_ks_caps, c, sizeof g_ks_sys_ctx);
                spin_unlock_irqrestore(&permit_lock, prf);
            }
        } else {
            used_wb = 1;
            u64 p0 = ks_le64(wb + 8208), p1 = ks_le64(wb + 8216), p2 = ks_le64(wb + 8224);
            u64 p3 = ks_le64(wb + 8232), p4 = ks_le64(wb + 8240), p5 = ks_le64(wb + 8248);
            i64 rc = 0;
            if (act == 6) {
                u8 sc[512];
                const void *s = p0 == 0 ? (const void *)(wb + 4032) : p0 == 1 ? (const void *)g_ks_rsp_buf
                              : p0 == 2 ? (const void *)g_ks_req_buf : (const void *)"AOSK-GEN1-EMPTY-V1";
                u8 *d = p1 == 0 ? (wb + 8160) : p1 == 1 ? (c + 784) : p1 == 2 ? (c + 824)
                      : p1 == 3 ? (c + 608) : (c + 640);
                rc = cap_sha256(s, p0 == 3 ? 18 : 4096, d, 32, sc, sizeof sc);
                ks_zero(sc, sizeof sc);
            } else if (act == 7 || act == 8) {
                rc = aosk_sector_aead(act == 8, p0, (u32)p1, (u32)p2, (u16)p3, (u32)p4,
                                      act == 7 ? (p5 ? (g_ks_req_buf + 24) : wb) : (p0 == 1 ? g_ks_req_buf : (wb + 4032)),
                                      act == 7 ? (p5 ? g_ks_rsp_buf : (wb + 4032)) : (p0 == 1 ? (g_ks_rsp_buf + 32) : wb),
                                      act == 8 ? (p0 == 0 ? (wb + 8128) : (c + 672)) : NULL);
                if (rc == 0 && act == 7 && p5) memcpy(wb + 4032, g_ks_rsp_buf, 64);
                if (rc == 0 && act == 8 && p0 == 1) {
                    memcpy(c + 808, g_ks_req_buf + 0x30, 16);
                    memcpy(g_ks_rsp_buf, c + 672, 32);
                }
            } else if (act == 9) rc = blk_kernel_rw4k_timeout(p0, wb + 4032, (int)p1, 500);
            ks_wr_le64(wb + 8200, (u64)rc);
        }
    }
}

#ifdef CAPSTONE_W1_TESTS
static inline u64 ks_rdtsc_serialized(void) {
    u32 lo = 0, hi = 0;
    __asm__ volatile("lfence\n\trdtsc\n\tlfence" : "=a"(lo), "=d"(hi) :: "memory");
    return ((u64)hi << 32) | (u64)lo;
}

static void ks_run_script(u64 mode, u64 rel_svn) {
    static u8 ctx[38144] __attribute__((aligned(8)));
    kkeystore_init_root(rel_svn);
    ks_zero(ctx, sizeof ctx);
    ks_wr_le64(ctx, mode);
    ks_wr_le64(ctx + 32, rel_svn);
    for (;;) {
        ks_wr_le64(ctx + 40, g_tpm_effective_svn);
        ks_wr_le64(ctx + 48, g_tpm_nv_write_count);
        i64 act = ks_test_leaf_step(ctx, sizeof ctx, g_ks, sizeof g_ks, g_ks_caps, sizeof g_ks_caps);
        if (act <= 0) {
            print(act == 0 ? "CAPSTONE_V21_TEST PASS " : "CAPSTONE_V21_TEST FAIL ");
            print(act == 0 || ctx[224] ? (const char *)(ctx + 224) : "ks_script_fail");
            print("\n");
            __asm__ volatile("outw %0, %1" :: "a"((u16)0x2000), "Nd"((u16)G_SHUTDOWN_PORT));
            for (;;) __asm__ volatile("hlt");
        }
        u64 a0 = ks_le64(ctx + 56), a1 = ks_le64(ctx + 64), a2 = ks_le64(ctx + 72);
        u64 a3 = ks_le64(ctx + 80), a4 = ks_le64(ctx + 88);
        u8 *io = ctx + 256, *aux = ctx + 4352;
        i64 rc = 0;
        if (act == 1) {
            u64 rdx = 0;
            u64 va = (a4 == 0) ? (u64)io : (a4 == 1 ? (u64)g_aosk_r3_key : a4);
            rc = kkeystore_syscall((unsigned)a0, (u32)(a1 >> 32), 1ULL, a2, a1 & 0xFFFFFFFFULL, 0, 0, va, a3, &rdx);
            ks_wr_le64(ctx + 24, rdx);
        } else if (act == 2 || act == 3) {
            rc = ks_aead_run(aux + 512, aux + 544, a0 ? aux + 560 : NULL, a0,
                             aux + (act == 2 ? 624 : 752), a1, aux + (act == 2 ? 752 : 896), aux + 880, act == 3);
        } else if (act == 4) rc = blk_kernel_rw4k_timeout(a0, io, (int)a1, 500);
        else if (act == 5) {
            rc = kkeystore_r3_write_admit((u32)a0);
            if (a1 && rc) kkeystore_r3_write_done();
        } else if (act == 6) rc = ktpm_try_unseal_post_stage1();
        else if (act == 7) {
            rc = kkeystore_on_dom_cut2((u32)a0, a1);
            ks_wr_le64(ctx + 24, (u64)kkeystore_reap_step());
        } else if (act == 8) kkeystore_on_dom_cut1((u32)a0, a1);
        else if (act == 9) rc = (i64)cap_test_set_health_state((u32)a0);
        else if (act == 10) (void)ks_at_op(8, (i64)a0, 0);
        else if (act == 11) rc = kkeystore_stage1_verify_sigs((int)a0, a1, a2, (const u64 *)io, (int)a3);
        else if (act == 12 || act == 13)
            rc = aosk_sector_aead(act == 13, a0, (u32)a1, (u32)a2, 0u, (u32)a3,
                                  act == 12 ? io : (ctx + 34048), act == 12 ? (ctx + 34048) : io, NULL);
        else if (act == 14) rc = aosk_anchor_wellformed(io);
        else if (act == 15) rc = ks_st_locked(2, (i64)a0);
        else if (act == 16) rc = cap_sha256(aux + a0, (i64)a1, aux + a2, 32, aux, 512);
        else if (act == 17) {
            if (a0 == 0) rc = ktpm_fresh_read(aux);
            else if (a0 == 4) {
                print("CAP_B4_CYCLES ctr_read=");
                num(a1 / 15ULL);
                print(" seal_4k=");
                num(a2 / 15ULL);
                print(" fresh_commit=");
                num(a3 / 15ULL);
                print("\n");
            } else {
                u64 t0 = ks_rdtsc_serialized(), tmp = 0;
                i64 r = (a0 == 1) ? kkeystore_syscall(ST_ND, 2u, 1ULL, (1ULL << 32), KS_OP_COUNTER_READ, 0, 0, (u64)aux + 128, 8, &tmp)
                      : (a0 == 2) ? aosk_sector_aead(0, 1ULL, (u32)a1, (u32)a1, 0u, 4032u, io, ctx + 5376, NULL)
                                  : ktpm_fresh_write(aux);
                rc = (r == 0) ? (i64)(ks_rdtsc_serialized() - t0) : -1;
            }
        }
        ks_wr_le64(ctx + 16, (u64)rc);
    }
}

void kkeystore_run_v21_test(u64 test_mode, u64 rel_svn) { ks_run_script(test_mode, rel_svn); }
void kkeystore_run_v21_genesis_crash_setup(u64 rel_svn) { ks_run_script(200u, rel_svn); }
void kkeystore_run_v21_gen1_sb_crash_setup(u64 rel_svn) { ks_run_script(201u, rel_svn); }

static i64 ks_t_q_locked(i64 op, i64 arg) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    i64 v = ks_test_leaf_query(g_ks, sizeof g_ks, op, arg);
    spin_unlock_irqrestore(&frame_lock, rf);
    return v;
}

int kkeystore_test_r3_tx_write_valid(u32 rel_lba) { return (int)ks_t_q_locked(0, (i64)rel_lba); }
int kkeystore_test_r3_disk_slot_valid(u32 slot_idx) { return (int)ks_t_q_locked(1, (i64)slot_idx); }
u64 kkeystore_test_cur_gen(void) { return (u64)ks_test_leaf_query(g_ks, sizeof g_ks, 2, 0); }
void kkeystore_test_reset_bitmap_ready(void) { (void)ks_t_q_locked(3, 0); }
u64 kkeystore_test_tx_token(void) { return (u64)ks_test_leaf_query(g_ks, sizeof g_ks, 4, 0); }
int kkeystore_test_bitmap_ready(void) { return (int)ks_t_q_locked(5, 0); }
u64 kkeystore_test_reap_pending(void) { return (u64)ks_at_op(7, 0, 0); }

u64 kkeystore_test_mint_files_cap(u64 fgen) {
    static const u8 req[32] = {
        3, 0, 0, 0, (u8)(KS_OP_MASK_R3 & 0xffu), (u8)((KS_OP_MASK_R3 >> 8) & 0xffu), 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 'A','O','S','K','R','E','G','I','O','N','3',0,0,0,0,1
    };
    u64 prf = spin_lock_irqsave(&permit_lock);
    i64 c = ks_leaf_cap_mint_direct(g_ks_caps, sizeof g_ks_caps, req, sizeof req, (i64)(0xFFFFFFFFULL << 32), (i64)fgen);
    spin_unlock_irqrestore(&permit_lock, prf);
    return c >= 0 ? (u64)c : 0ULL;
}
#endif
