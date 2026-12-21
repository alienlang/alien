/* AlienOS Capstone Wave-1/2/3/V2.1 Kernel Core: Boot Stage 1 verified loader, certified domain spawn,
 * FloorPort anti-rollback, Dekker SYS_SVC_READY, IpcDesc32 + ReplyTicket IPC with lazy U_MOVE,
 * and Two-Cut SMP Quiescence Reaper around MIR-verified Typed Alien-S leaves. */
#include "kcapstone.h"
#include "ktpm.h"
#include "kkeystore.h"
#include "capstone_policy_tables.h"
#if defined(CAPSTONE_PQ_STAGE1) && (CAPSTONE_PQ_STAGE1 != 0)
#include "cap_mldsa65_verify.h"
#define CAP_PQ_STAGE1_ACTIVE 1
#else
#define CAP_PQ_STAGE1_ACTIVE 0
#endif

#define CAP_SLOT_A_SECTOR 16ull
#define CAP_SLOT_A_CAP 2097152ull
#define CAP_MAX_SNAPS 8u
#define CAP_MAX_SNAP_FRAMES 64u
#define CAP_MAX_ELF_BYTES (CAP_MAX_SNAP_FRAMES * PG)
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
struct kcap_state {
    volatile u64 health_state, health_dirty, svc_inval_epoch, next_dom_gen;
    u64 aosu1_svn, floor_svn, multi_caller, wave2_mode;
    volatile u64 last_pic_exit_status, init_done;
    volatile i64 init_exit_code;
    i64 init_slot;
    volatile i64 deferred_files_slot;
    volatile u64 deferred_files_requeue_gen;
    u64 b1_boot_ns, b1_stage1_done_ns;
    volatile u64 b1_spawn_done_ns, b1_seen_client, b1_logged;
    i64 b1_s1_us, b1_sp_us, b1_ff_us;
    u64 next_consent_tid, ev_m_gen;
    volatile u64 reaper_head, reaper_tail;
    u64 blk_inflight_r3_write, blk_inflight_r3_lba, blk_inflight_r3_phys, blk_inflight_r3_flush;
    u64 blk_probe_st[3];
};
struct s1_ws {
    u8 aosu1_buf[65608];
    u8 aosc_buf[8192];
    u8 sec0[512];
    u8 aosc_rel[32];
    u8 aosu1_hash[32];
    u8 aost_k[96];
    u8 pdigs[384];
    u8 s1w[968];
    u64 ba_out[27];
    u8 bh[216];
    u64 ctx[48];
    u8 sig_buf[55296];
    u8 verify_buf[266248];
};
_Static_assert(sizeof(struct kcap_state) == 264 && sizeof(struct s1_ws) == 398184 &&
                   offsetof(struct s1_ws, aosc_buf) == 65608 && offsetof(struct s1_ws, sec0) == 73800 &&
                   offsetof(struct s1_ws, aosc_rel) == 74312 && offsetof(struct s1_ws, aosu1_hash) == 74344 &&
                   offsetof(struct s1_ws, aost_k) == 74376 && offsetof(struct s1_ws, s1w) == 74856 &&
                   offsetof(struct s1_ws, ba_out) == 75824 && offsetof(struct s1_ws, bh) == 76040 &&
                   offsetof(struct s1_ws, ctx) == 76256 && offsetof(struct s1_ws, sig_buf) == 76640 &&
                   offsetof(struct s1_ws, verify_buf) == 131936,
               "kcap_state/s1_ws ABI mismatch with capstone_kcap4_leaves.aln");

/* ---- Capstone global state ---- */
volatile u32 lifecycle_lock, permit_lock, prov_lock, shoot_lock;
static _Alignas(8) struct kcap_state kcs = {
    .init_slot = -1, .deferred_files_slot = -1, .b1_s1_us = -1, .b1_sp_us = -1, .b1_ff_us = -1,
    .ev_m_gen = 1, .blk_probe_st = {0, (u64)-1, 0},
};
#define g_health_state (kcs.health_state)
#define g_svc_inval_epoch (kcs.svc_inval_epoch)
#define g_aosu1_svn (kcs.aosu1_svn)
#define g_multi_caller (kcs.multi_caller)
#define g_ev_m_gen (kcs.ev_m_gen)
#define g_next_consent_tid (kcs.next_consent_tid)
#define g_deferred_files_slot (kcs.deferred_files_slot)
#define g_blk_inflight_r3_write (kcs.blk_inflight_r3_write)
#define g_blk_inflight_r3_flush (kcs.blk_inflight_r3_flush)

u64 g_boot_id = 1, g_next_reply_tok, g_live_egress_epoch = 1;
int g_wave3_mode, g_neg_probe_mode;
u8 g_cap32_tbl[CAP32_LEN] __attribute__((aligned(64)));
struct consent_bind g_consent_bind[32];
static struct consent_ticket g_consent_tickets[CONSENT_TICKET_CAP];
u64 g_space_epoch[4] = {0, 2, 2, 2};
static u64 g_space_mut_owner_gen[4];
u8 g_space_needs_reconcile[4];
static struct cap_snapshot g_snaps[CAP_MAX_SNAPS];
struct reply_ticket g_tickets[REPLY_TICKET_CAP];
u64 g_ticket_slot_ep[REPLY_TICKET_CAP];
static struct reaper_item g_reaper_q[CAP_REAPER_Q_CAP];
static volatile u32 g_reaper_lock;
static _Alignas(8) struct s1_ws s1;
static u8 cap_scratch[8192];
#if CAP_PQ_STAGE1_ACTIVE
static u64 g_pq_verify_cycles, g_pq_verify_count;
#endif
static void capstone_blk_clear_r3_inflight_locked(int invalidate);

#ifdef CAPSTONE_W1_TESTS
static int g_test_svc_ready_kill_slot = -1, g_test_svc_ready_post_store_kill_slot = -1;
static int g_test_revoke_before_step3 = -1, g_test_spawn_parked, g_test_spawn_cut1_kill_slot = -1;
static u32 g_test_files_cut_flush, g_test_files_fail_flush, g_test_files_cut_mask;
static u32 g_test_v21_ks_cut_op, g_test_v21_ks_fail_op, g_test_afs_picker_reqs, g_test_recv_held_bits;
static int g_test_afs_bump_writer, g_test_afs_expire_after_end, g_test_afs_picker_bump;
static volatile int g_test_afs_cut1_pause, g_test_afs_cut1_entered, g_test_afs_cut1_slot = -1, g_test_recv_ser_slot = -1;
static volatile u64 g_test_sched_lock_seq;
static u64 g_test_recv_seq_gate, g_test_recv_seq_map, g_test_recv_seq_fold;
static int g_test_spawn_saw_dying_before_inval;
static volatile int g_b3_pf_watch_slot = -1, g_v21_init_saw_files_ready, g_test_force_tlb_fail;
static volatile u64 g_b3_pf_start_ns;
static i64 g_v21_reg_id;
volatile int g_lifecycle_lock_owner = -1;
static void cut1_end_locked(unsigned d, int why, int code);
static inline void test_spin_unlock(volatile u32 *l) {
    if (l == &sched_lock) __atomic_add_fetch(&g_test_sched_lock_seq, 1, __ATOMIC_RELAXED);
    spin_unlock(l);
}
static inline void test_spin_unlock_irqrestore(volatile u32 *l, u64 rf) {
    test_spin_unlock(l);
    if (rf & 0x200ull) __asm__ volatile("sti" ::: "memory");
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
    if (!__atomic_load_n(&g_test_afs_cut1_pause, __ATOMIC_ACQUIRE)) return;
    __atomic_add_fetch(&g_test_afs_cut1_entered, 1, __ATOMIC_SEQ_CST);
    int slot = __atomic_exchange_n(&g_test_afs_cut1_slot, -1, __ATOMIC_SEQ_CST);
    if (slot >= 0) {
        u64 srf = spin_lock_irqsave(&sched_lock);
        (void)k4_test(st, ST_LEN, 0, 0, (u64)slot, 0, 3);
        spin_unlock_irqrestore(&sched_lock, srf);
        for (unsigned k = 1; k < ncpu; ++k) kick_cpu(k);
    }
    u64 pt0 = rdtsc();
    while (__atomic_load_n(&g_test_afs_cut1_pause, __ATOMIC_ACQUIRE) && rdtsc() - pt0 < 2000ull * tsc_khz)
        __asm__ volatile("pause" ::: "memory");
}
static void capstone_read_reg_tag(void) {
    u8 tag[48] = {0};
    g_v21_reg_id = 0;
    if ((uk_in8(0x3fd) & 1) == 0 || (tag[0] = (u8)uk_in8(0x3f8)) != 'v') return;
    for (u32 n = 1; n + 1u < sizeof tag && (uk_in8(0x3fd) & 1) != 0;) {
        u8 ch = (u8)uk_in8(0x3f8);
        if (ch == '\n' || ch == '\r' || ch == '\0') break;
        tag[n++] = ch;
    }
    g_v21_reg_id = k4_test(tag, sizeof tag, 0, 0, 0, 0, 0);
}
#else
static inline void cap_lc_lock(void) { spin_lock(&lifecycle_lock); }
static inline void cap_lc_unlock(void) { spin_unlock(&lifecycle_lock); }
#endif

static i64 k4_misc(void *a, i64 alen, void *b, i64 blen, void *c, i64 clen) {
    return kcap4_misc_op((u8 *)a, alen, (u8 *)b, blen, (u8 *)c, clen);
}
static i64 k4_misc2(void *a, i64 alen, void *b, i64 blen, u64 x, u64 y, u64 op) {
    u64 c[3] = {x, y, op};
    return kcap4_misc_op((u8 *)a, alen, (u8 *)b, blen, (u8 *)c, sizeof c);
}
static i64 k4_s1sub(void *a, i64 alen, void *b, i64 blen, u64 x, u64 y, u64 op) {
    return k4_misc2(a, alen, b, blen, x, y, op + 50);
}
static inline u64 cap_rdtsc_ser(void) {
    __asm__ volatile("lfence" ::: "memory");
    u64 v = rdtsc();
    __asm__ volatile("lfence" ::: "memory");
    return v;
}
static void cap_emit_log(u64 mode, u64 a1, u64 a2, u64 a3, u64 a4, u64 a5, u64 a6) {
    u8 buf[256];
    u64 v[7] = {mode, a1, a2, a3, a4, a5, a6};
    memcpy(buf, v, sizeof v);
    i64 n = k4_s1sub(buf, sizeof buf, 0, 0, 0, 0, 11);
    if (n > 0) uart_write((const char *)buf, (size_t)n);
}
static inline u8 *pa_ptr(u64 pa) { return (u8 *)(uintptr_t)pa; }
static inline u8 *caps_of(unsigned d) { return caps_all + d * CAPS_DOM; }
static inline u32 floor_rd32(u32 off) { return *(volatile u32 *)(uintptr_t)(G_FLOOR_MMIO + off); }
static inline void floor_wr32(u32 off, u32 v) { *(volatile u32 *)(uintptr_t)(G_FLOOR_MMIO + off) = v; }
static _Noreturn void boot_err(const char *err, const char *reason) {
    const char *const p[5] = {"CAPSTONE_BOOT_ERR err=", err, " reason=", reason, "\n"};
    for (unsigned i = 0; i < 5; ++i) print(p[i]);
    poweroff(1);
}
static _Noreturn void boot_err_id(i64 eid) {
    u8 buf[128];
    i64 n = k4_s1sub(buf, sizeof buf, 0, 0, (u64)eid, 0, 10);
    if (n > 0) uart_write((const char *)buf, (size_t)n);
    poweroff(1);
}
int cap_mem_eq(const u8 *a, const u8 *b, u64 n) {
    return k4_misc2((void *)a, (i64)n, (void *)b, (i64)n, n, 0, 33) == 1;
}
u16 cap_rd_u16(const u8 *p, u64 off) { return (u16)(p[off] | ((u16)p[off + 1] << 8)); }
int cap_dom_is_live_slot(unsigned s) {
    return kcore_leaf_dom_table_op((u8 *)doms, sizeof doms, st, ST_LEN, 3, (i64)s) == 1;
}
int cap_find_live_slot_by_dom_id(u32 dom_id) {
    return (int)kcore_leaf_dom_table_op((u8 *)doms, sizeof doms, st, ST_LEN, 2, (i64)dom_id);
}
#define mem_eq cap_mem_eq
#define rd_u16 cap_rd_u16
#define dom_is_live_slot cap_dom_is_live_slot
#define find_live_slot_by_dom_id cap_find_live_slot_by_dom_id
static u64 cap_live_mask(void) { return (u64)kcore_leaf_dom_table_op((u8 *)doms, sizeof doms, st, ST_LEN, 6, 0); }

i64 cap_tlb_shoot_sync(u32 mask, u64 va) {
    u64 rfl;
    __asm__ volatile("pushfq; pop %0" : "=r"(rfl));
    __asm__ volatile("sti" ::: "memory");
    spin_lock(&shoot_lock);
    i64 seq = tlb_shoot(mbox, MBOX_LEN, LAPIC, LAPIC_LEN, (i64)mask, (i64)va), tw = -1;
    if (seq >= 0) {
        u64 dl = clock_ns() + CAP_SHOOT_TIMEOUT_NS;
        do {
            tw = tlb_wait(mbox, MBOX_LEN, (i64)mask, seq, 200000);
        } while (tw < 0 && clock_ns() < dl);
    }
    spin_unlock(&shoot_lock);
    if (!(rfl & 0x200ull)) __asm__ volatile("cli" ::: "memory");
    return tw;
}

#include "kcapstone_afs.inc"

void cap_merge_prov_locked(unsigned slot, u32 hwm, u32 fhwm, u32 sinks) {
    if (slot >= ST_ND) return;
    if (afs_writer_frozen_locked((int)slot, &doms[slot], hwm, fhwm, sinks & 63u)) g_afs_resv.prov_broken = 1;
    u64 c[4] = {slot, hwm | ((u64)fhwm << 32), sinks, 31};
    (void)k4_misc(doms, sizeof doms, 0, 0, c, sizeof c);
}
void cap_merge_ticket_pending_prov_locked(unsigned slot, const struct reply_ticket *t) {
    if (!t || slot >= ST_ND) return;
    u64 pv[6], op = 32;
    i64 m = k4_misc((void *)t, sizeof *t, pv, sizeof pv, &op, 8);
    if (m & 1) cap_merge_prov_locked(slot, (u32)pv[0], (u32)pv[1], (u32)pv[2]);
    if (m & 2) cap_merge_prov_locked(slot, (u32)pv[3], (u32)pv[4], (u32)pv[5]);
}

static i64 snap_op(void *a, i64 alen, void *b, i64 blen, u64 op, u64 x, u64 y, u64 z) {
    u64 m[5] = {op, x, y, z, 28};
    return k4_misc(a, alen, b, blen, m, sizeof m);
}
static struct cap_snapshot *find_snap(u32 dom_id) {
    i64 i = snap_op(g_snaps, sizeof g_snaps, 0, 0, 0, dom_id, 0, 0);
    return i >= 0 ? &g_snaps[i] : 0;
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
    if (len == 0) return cap_aosb1_leaf(buf, 0, out, 32, cap_scratch, 512) == 0;
    u64 nc = (len + 4095ull) / 4096ull;
    if (nc > 64) return 0;
    struct aosb1_par_ctx ctx = {buf, len, nc, cids, 0, 0};
    if (nc >= 16 && ncpu > 1) stage1_par_run(aosb1_merkle_worker, &ctx);
    else aosb1_merkle_worker(0, &ctx);
    if (ctx.err) return 0;
    if (nc == 1) {
        memcpy(out, cids[0], 32);
        return 1;
    }
    return cap_aosb1_node(cids, (i64)(nc * 32ull), out, 32, cap_scratch, 512) == 0;
}
static i64 cap_run_fsm(u64 fid, u64 vm[72], u64 *f);
static int store_snapshot(u32 dom_id, const u8 *img, u64 len) {
    i64 idx = snap_op(g_snaps, sizeof g_snaps, 0, 0, 1, 0, 0, 0);
    if (idx < 0) return 0;
    struct cap_snapshot *sn = &g_snaps[idx];
    i64 nf = snap_op(sn, sizeof *sn, 0, 0, 2, len, 0, 0);
    if (nf <= 0) return 0;
    for (u64 i = 0; i < (u64)nf; ++i) {
        u64 pa = frame_alloc_raw(SNAP_OWNER), tk = (u64)snap_op(sn, sizeof *sn, 0, 0, 4, len, i, 0);
        if (!pa) return 0;
        memcpy(pa_ptr(pa), img + i * PG, tk);
        if (tk < PG) memset(pa_ptr(pa) + tk, 0, PG - tk);
        sn->frames[i] = pa;
    }
    return snap_op(sn, sizeof *sn, 0, 0, 3, dom_id, len, (u64)nf) == 1;
}

/* ---- Readiness, memory reclamation & certified domain spawn ---- */
static int transitive_deps_ready(u32 dom_id) {
    return k4_misc2(doms, sizeof doms, (void *)CAP_SVC_TABLE, sizeof CAP_SVC_TABLE, dom_id, cap_live_mask(), 20) == 1;
}
static void invalidate_dependents_bfs(u32 dying_dom_id) {
    (void)k4_misc2(doms, sizeof doms, (void *)CAP_SVC_TABLE, sizeof CAP_SVC_TABLE, dying_dom_id, (u64)(i64)-1, 20);
    __atomic_thread_fence(__ATOMIC_SEQ_CST);
}
static void rebind_files_blk_cap_locked(unsigned blk_slot) {
    int ps = find_live_slot_by_dom_id(DOM_PROBE);
    if (ps >= 0)
        cap_mint(caps_of((unsigned)ps), CAPS_DOM, objs, OBJS_LEN,
                 (i64)(CAP_EP_BLK_DRV | ((u64)OBJ_DOM(blk_slot) << 32)), AOS_R_SEND);
}
static void cap_scrub_free_batch(const u64 *pas, i64 n, int is_dma) {
    if (n <= 0) return;
    for (i64 i = 0; i < n; ++i)
        if (pas[i]) memset(pa_ptr(pas[i]), 0, PG);
    u64 rf = spin_lock_irqsave(&frame_lock);
    for (i64 i = 0; i < n; ++i)
        if (pas[i]) is_dma ? dma_free_locked(pas[i]) : frame_free_locked(pas[i]);
    spin_unlock_irqrestore(&frame_lock, rf);
}
static void cap_reap_owner_pool(u8 *owners, i64 nf, u64 base, i64 wn, int is_dma) {
    for (u64 batch[65] = {0}; batch[0] < (u64)nf;) {
        u64 rf = spin_lock_irqsave(&frame_lock);
        i64 np = kcore_leaf_owner_detach_batch(owners, nf, (u8 *)batch, sizeof batch, (i64)base, wn);
        spin_unlock_irqrestore(&frame_lock, rf);
        if (np <= 0) break;
        cap_scrub_free_batch(batch + 1, np, is_dma);
    }
}
static void as_destroy_capstone(unsigned d, int dma_reset_acked) {
    u64 vm[72] = {0, 0, d, 0, 0, 0, 0, 0, 0, 0, (u64)dma_reset_acked};
    (void)cap_run_fsm(7u | (1u << 8), vm, 0);
}
static i64 dom_elf_map_snapshot(unsigned d, const struct cap_snapshot *sn) {
    if (sn->nframes == 0 || sn->len < 64) return AOS_EINVAL;
    u8 *hdr = pa_ptr(sn->frames[0]);
    u64 it[8] = {0, 0, 0, 0, 0, 0, 0, (u64)-1}, op29 = 29, op30 = 30;
    i64 ph = k4_misc(hdr, PG, it, sizeof it, &op29, 8) ? elf_hdr_check(hdr, (i64)PG) : -1;
    if (ph <= 0) {
        for (u64 i = 0; i < sn->nframes; ++i)
            memcpy(s1.verify_buf + i * PG, pa_ptr(sn->frames[i]), (u64)snap_op(0, 0, 0, 0, 4, sn->len, i, 0));
        return dom_elf_map(d, s1.verify_buf, sn->len);
    }
    it[7] = (u64)ph;
    while ((ph = k4_misc(hdr, PG, it, sizeof it, &op29, 8)) == 1) {
        u64 pg = it[1] - PG, fl = it[2], lo = it[3], hi = it[4], fo = it[5], va = it[6];
        u64 pa = (hi > lo) ? frame_alloc_raw((u8)(d + 1)) : frame_alloc((u8)(d + 1));
        if (!pa) return -13;
        if (hi > lo) {
            u64 cp[6] = {lo - pg, hi - lo, fo + (lo - va), lo - pg};
            for (i64 fi; (fi = k4_misc(cp, sizeof cp, 0, 0, &op30, 8)) >= 0;)
                (void)snap_op(pa_ptr(sn->frames[fi]), PG, pa_ptr(pa), PG, 5, cp[3], cp[4], cp[5]);
        }
        if (upt_map(dom_pt(d), PG, (i64)pg, (i64)pa, (i64)fl) != 0) {
            frame_free(pa);
            return -2;
        }
        __atomic_add_fetch(&doms[d].pages, 1, __ATOMIC_RELAXED);
    }
    return ph < 0 ? ph : 0;
}

static void kick_idle_cpus(void) {
    unsigned me = cpu_id();
    for (unsigned c = 0; c < ncpu; ++c)
        if (c != me && (i64)g64(st, ST_CPU(c) + P_CUR) < 0) kick_cpu(c);
}
static i64 spawn_slot_op(u64 op, u64 a1, u64 a2, u64 a3, u64 a4, u64 a5, u64 a6, u64 a7, u64 a8, u64 a9) {
    u64 c[13] = {op, a1, a2, a3, a4, a5, a6, a7, a8, a9, 0, 0, 44};
    return k4_misc(doms, sizeof doms, st, ST_LEN, c, sizeof c);
}
static void cap_release_spawn_slot(unsigned slot) {
    as_destroy_capstone(slot, 0);
    u64 rf = spin_lock_irqsave(&sched_lock);
    doms[slot].used = 0;
    spin_unlock_irqrestore(&sched_lock, rf);
}

static i64 spawn_from_snapshot(u32 dom_id, int parent_slot) {
    if (!find_snap(dom_id)) return AOS_EINVAL;
    const struct boot_info_cap *bi = (const struct boot_info_cap *)(uintptr_t)G_BOOT_INFO;
    u64 mb = (kcs.multi_caller ? 1ull : 0ull) | (kcs.wave2_mode ? 2ull : 0ull) | (g_wave3_mode ? 4ull : 0ull) |
             (g_neg_probe_mode ? 8ull : 0ull) | ((bi->flags & G_BOOT_INFO_FLAG_TPM) ? 16ull : 0ull);
    u64 hw = ((xcr0_val & 4) ? AOS_HW_AVX : 0) | (xsave_mode ? AOS_HW_XSAVE : 0);
#ifdef CAPSTONE_W1_TESTS
    u32 pub_state = g_test_spawn_parked ? DS_BLOCKED : DS_RUNNABLE;
#else
    u32 pub_state = DS_RUNNABLE;
#endif
    u64 vm[72] = {0,
                  0,
                  dom_id,
                  0,
                  0,
                  0,
                  0,
                  0,
                  0,
                  0,
                  (u64)(i64)parent_slot,
                  mb,
                  (u64)g_wave3_mode,
                  (u64)g_neg_probe_mode,
                  hw,
                  (1u << ncpu) - 1u,
                  pub_state};
    return cap_run_fsm(8u, vm, 0);
}

/* ---- ReplyTicket TTL, wakes & timer tick ---- */
u64 cap_ticket_ttl_ns(u32 dst_dom_id, u16 opcode) {
    return (u64)k4_misc2(0, 0, 0, 0, dst_dom_id, opcode, 34);
}
static i64 inp_wake_call(u64 op, u64 a0, u64 a1) {
    u64 c[4] = {op, a0, a1, 46};
    return k4_misc(doms, sizeof doms, st, ST_LEN, c, sizeof c);
}
static void cap_wake_slot_op(unsigned s, unsigned op) {
    if (s >= ST_ND) return;
    u64 srf = spin_lock_irqsave(&sched_lock);
    if (inp_wake_call(4, s, op)) {
        sched_wake(st, ST_LEN, s);
        kick_idle_cpus();
    }
    spin_unlock_irqrestore(&sched_lock, srf);
}
void cap_wake_slot_under_framelock(unsigned s) { cap_wake_slot_op(s, 3u); }
void capstone_inp_wake_slot(unsigned slot) { cap_wake_slot_op(slot, 4u); }
static void cap_wake_mask(u64 wm, unsigned op) {
    for (unsigned s = 0; s < ST_ND; ++s)
        if (wm & (1ull << s)) cap_wake_slot_op(s, op);
}

void capstone_timer_tick(void) {
    u64 vm[72] = {0};
    (void)cap_run_fsm(10u, vm, 0);
}

/* ---- Two-Cut SMP Quiescence Reaper ---- */
static void enqueue_reaper(unsigned slot, u64 dom_gen) {
    u64 rf = spin_lock_irqsave(&g_reaper_lock);
    i64 rc = k4_misc2(&kcs, sizeof kcs, g_reaper_q, sizeof g_reaper_q, (u64)slot << 8, dom_gen, 14);
    spin_unlock_irqrestore(&g_reaper_lock, rf);
    if (rc != 0) panic("capstone reaper queue overflow");
    kick_cpu(0);
}
static void cut1_end_locked(unsigned d, int why, int code) {
    u32 ds = (d < ST_ND) ? *(const u32 *)(st + d * 256u) : 0u;
    if (d < ST_ND && doms[d].used && doms[d].dom_id == DOM_ALIEN_PIC && ds != 0u && ds != 5u && ds != 6u)
        __atomic_store_n(&kcs.last_pic_exit_status, why == END_EXIT ? 1u : 2u, __ATOMIC_RELEASE);
    u64 cm[7] = {d, (u64)(u32)why, (u64)(u32)code, (u64)kcs.init_slot, 0, 0, 43};
    if (!k4_misc(doms, sizeof doms, st, ST_LEN, cm, sizeof cm)) return;
    u32 did = (u32)cm[0], fl = (u32)cm[1];
    if (((const struct boot_info_cap *)(uintptr_t)G_BOOT_INFO)->flags & G_BOOT_INFO_FLAG_TPM)
        kkeystore_on_dom_cut1(did, doms[d].dom_gen);
    invalidate_dependents_bfs(did);
    afs_cut1_halt(d, did);
    i64 stop_init = k4_misc2(&kcs, sizeof kcs, st, ST_LEN, fl | ((u64)(i64)(int)cm[2] << 8), cm[3], 17);
    enqueue_reaper(d, doms[d].dom_gen);
    if (fl & 2u) cap_emit_log(5, did, (u64)why, (u64)code, 0, 0, 0);
    if (stop_init)
        for (unsigned k = 0; k < ncpu; ++k)
            kick_cpu(k);
}
void capstone_cut1_fault(u64 *f, unsigned c, u64 vec) {
#ifdef CAPSTONE_W1_TESTS
    u64 pfc[5] = {cap_rdtsc_ser(), (u64)((c < MAX_CPUS) ? g_ap_tsc_offset_cyc[c] : 0), boot_tsc, tsc_khz, 2};
    u64 pf_ns = (u64)kcap_test_all_op(0, 0, 0, 0, (u8 *)pfc, sizeof pfc);
#endif
    u64 rf = spin_lock_irqsave(&sched_lock);
    i64 d = (i64)g64(st, ST_CPU(c) + P_CUR);
    if (d >= 0) {
        u64 cr2 = 0;
        __asm__ volatile("mov %%cr2, %0" : "=r"(cr2));
        u64 fm[5] = {(u64)d | (1ull << 63), vec, cr2, f[F_RIP], 5};
        (void)kc4_core_op((u8 *)doms, sizeof doms, dom_pt((unsigned)d), PG, (u8 *)fm, sizeof fm);
#ifdef CAPSTONE_W1_TESTS
        if ((int)d == __atomic_load_n(&g_b3_pf_watch_slot, __ATOMIC_ACQUIRE) &&
            !__atomic_load_n(&g_b3_pf_start_ns, __ATOMIC_RELAXED))
            __atomic_store_n(&g_b3_pf_start_ns, pf_ns, __ATOMIC_RELEASE);
#endif
        cut1_end_locked((unsigned)d, END_FAULT, -1);
    }
    fault_resched_locked(f, c, vec);
    spin_unlock_irqrestore(&sched_lock, rf);
    stop_if_idle_now(c);
}

static u32 cap_slot_on_cpu_mask(unsigned slot, u64 dying_cr3, int kick) {
    u32 mask = (u32)k4_misc2(st, ST_LEN, percpu, sizeof percpu, slot, dying_cr3, 27) & ((1u << ncpu) - 1u);
    if (kick)
        for (unsigned c = 0; c < ncpu; ++c)
            if (mask & (1u << c)) kick_cpu(c);
    return mask;
}
static void cap_free_slot_schedlocked(unsigned slot) {
    u64 srf = spin_lock_irqsave(&sched_lock);
    (void)spawn_slot_op(3, slot, 0, 0, 0, 0, 0, 0, 0, 0);
    spin_unlock_irqrestore(&sched_lock, srf);
}
static void cap_afs_fence_death_locked(unsigned slot, u32 dying_id, u64 dying_gen) {
    if (dying_id != DOM_FILES && dying_id != DOM_BLK_DRV) return;
    int fs = find_live_slot_by_dom_id(DOM_FILES);
    afs_fence_latch_locked(dying_id == DOM_FILES ? dying_gen : (fs >= 0 ? doms[fs].dom_gen : 0));
    afs_cut1_latched_locked(slot);
}
static int cap_slot_is_quiescent(unsigned slot, u64 dying_cr3, int kick) {
    return cap_slot_on_cpu_mask(slot, dying_cr3, kick) == 0 &&
           !__atomic_load_n(&doms[slot].active_syscalls, __ATOMIC_SEQ_CST) &&
           !__atomic_load_n(&doms[slot].ipc_in_flight, __ATOMIC_SEQ_CST);
}
static i64 def_files_lclocked(i64 op, u64 *rgen_out) {
    cap_lc_lock();
    i64 r = k4_misc2(&kcs, sizeof kcs, doms, sizeof doms, (u64)op, 0, 15);
    if (rgen_out) *rgen_out = __atomic_load_n(&kcs.deferred_files_requeue_gen, __ATOMIC_ACQUIRE);
    if ((op & 15) == 1 && r >= 0) enqueue_reaper((unsigned)(((u64)op >> 8) & 255u), (u64)r);
    if ((op & 15) == 2 && r >= 0) cap_free_slot_schedlocked((unsigned)r);
    cap_lc_unlock();
    return r;
}
static int capstone_try_finish_deferred_files(void) {
    u64 rgen = 0;
    i64 df = def_files_lclocked(0, &rgen);
    if (df >= 0)
        return cap_slot_is_quiescent((unsigned)df, doms[(unsigned)df].cr3, 1) &&
                       def_files_lclocked((i64)(1ull | ((u64)df << 8) | (rgen << 16)), 0) >= 0
                   ? 2
                   : 0;
    int ks_did = kkeystore_reap_step();
    if (ks_did == 2) (void)def_files_lclocked(2, 0);
    return ks_did;
}
static void reaper_expire_callee_framelocked(u32 dying_id, u64 dying_gen) {
    u64 meta[4] = {dying_id, dying_gen, cap_live_mask(), 35};
    cap_wake_mask((u64)k4_misc(g_tickets, sizeof g_tickets, doms, sizeof doms, meta, sizeof meta), 3u);
}
static int cap_reaper_reset_blk(int force_quar, u32 dying_id, u64 dying_gen) {
    int ok = (capstone_blk_reset_sync(500) == 0);
    u64 rf = spin_lock_irqsave(&frame_lock);
    if (ok) capstone_blk_clear_r3_inflight_locked(1);
    if (force_quar || !ok) capstone_blk_quarantine_latch_locked();
    if (force_quar) reaper_expire_callee_framelocked(dying_id, dying_gen);
    spin_unlock_irqrestore(&frame_lock, rf);
    return ok;
}
static int reaper_wait_quiesce(unsigned slot, int *tlb_failed) {
    u64 dcr3 = doms[slot].cr3, t0 = rdtsc(), lim = 500ull * tsc_khz;
    (void)cap_slot_on_cpu_mask(slot, dcr3, 1);
    while (!cap_slot_is_quiescent(slot, dcr3, 0)) {
        if (rdtsc() - t0 > lim) return 0;
        __asm__ volatile("pause" ::: "memory");
    }
#ifdef CAPSTONE_W1_TESTS
    if (__atomic_exchange_n(&g_test_force_tlb_fail, 0, __ATOMIC_ACQ_REL)) {
        *tlb_failed = 1;
        return 0;
    }
#endif
    if (ncpu > 1) {
        unsigned c0 = cpu_id();
        int pt = __atomic_exchange_n(&percpu[c0].timer_on, 0, __ATOMIC_ACQ_REL);
        i64 tw = cap_tlb_shoot_sync(((1u << ncpu) - 1u) & ~(1u << c0), U_LO);
        __atomic_store_n(&percpu[c0].timer_on, pt, __ATOMIC_RELEASE);
        if (tw < 0) {
            print("CAPSTONE_TLB_WAIT_TIMEOUT tlb_wait\n");
            *tlb_failed = 1;
            return 0;
        }
    }
    return 1;
}
int capstone_reaper_step(void) {
    u64 vm[72] = {0};
    return (int)cap_run_fsm(7u, vm, 0);
}

/* ---- Certified Layer-0 Syscalls ---- */
static i64 cap_sys_perm(unsigned d, u64 nr, u64 slot, u64 arg) {
    u64 cs = slot < CAP_SLOTS ? slot : 255ull, prf = spin_lock_irqsave(&permit_lock);
    i64 r = k4_misc2(caps_all, sizeof caps_all, objs, OBJS_LEN,
                     d | (nr << 8) | (cs << 16) | ((u64)doms[d].dom_id << 24), arg, 26);
    spin_unlock_irqrestore(&permit_lock, prf);
    return r;
}
static i64 cap_obj_permit(unsigned d, u64 slot, i64 rights) { return cap_sys_perm(d, 255, slot, (u64)rights); }
static i64 blk_op(u8 *own_or_pg, i64 olen, u64 op, u64 d, u64 a1, u64 phys, u64 a3, u64 did, u64 *out_phys) {
    u64 c[7] = {op, d, a1, phys, a3, did, 47};
    i64 r = k4_misc(&kcs, sizeof kcs, own_or_pg, olen, c, sizeof c);
    if (out_phys) *out_phys = c[3];
    return r;
}
static void capstone_blk_clear_r3_inflight_locked(int invalidate) {
    i64 r = blk_op(dma_owner, sizeof dma_owner, 2, 0, 0, 0, 0, 0, 0);
    if (r & 1) {
        if (invalidate) kkeystore_r3_invalidate_lba_locked((u32)((u64)r >> 8));
        kkeystore_r3_write_done_locked();
    }
}
static void blk_r3_finish_write(int ok, u32 rel_lba) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    if (blk_op(dma_owner, sizeof dma_owner, 3, 0, 0, 0, 0, 0, 0) == 1) {
        if (!ok) kkeystore_r3_invalidate_lba_locked(rel_lba);
        kkeystore_r3_write_done_locked();
    }
    spin_unlock_irqrestore(&frame_lock, rf);
    (void)capstone_try_finish_deferred_files();
    kick_cpu(0);
}
static int cap_resched_unlock_sched(u64 *f, unsigned c, u64 srf) {
    resched_locked(f, c);
    spin_unlock_irqrestore(&sched_lock, srf);
    stop_if_idle_now(c);
    return 1;
}
#ifdef CAPSTONE_W1_TESTS
static void cap_test_kill_under_permit(int *slot_var, u64 *prf) {
    if (*slot_var < 0) return;
    unsigned ks = (unsigned)*slot_var;
    *slot_var = -1;
    spin_unlock_irqrestore(&permit_lock, *prf);
    u64 srf = spin_lock_irqsave(&sched_lock);
    cut1_end_locked(ks, END_FAULT, -1);
    spin_unlock_irqrestore(&sched_lock, srf);
    *prf = spin_lock_irqsave(&permit_lock);
}
#endif
static void cap_ipc_abort_locked(int dst_slot, u64 dst_gen, int move_k, u64 moved_pa) {
    u64 am[5] = {(u64)(i64)dst_slot, dst_gen, (u64)(i64)move_k, moved_pa, 5};
    (void)k4_misc(doms, sizeof doms, frame_owner, sizeof frame_owner, am, sizeof am);
}
static int ipc_wait_transition_sched_locked(unsigned d) {
    if (!dom_is_live_slot(d)) return 0;
    doms[d].ipc_wait = 1;
    sched_set(st, ST_LEN, d, DS_BLOCKED);
    return 1;
}

static int cap_end_and_resched(unsigned d, unsigned c, u64 *f, int why, int code);
static int cap_sys_sub(u64 rt, unsigned d, unsigned c, u64 *f);
static int cap_ks_sub(unsigned d, unsigned c, u64 *f, i64 kerr, u64 rsi);
static i64 cap_run_fsm(u64 fid, u64 vm[72], u64 *f) {
    static volatile u32 *const locks[7] = {&sched_lock,     &frame_lock, &permit_lock,  &prov_lock,
                                           &lifecycle_lock, &print_lock, &g_reaper_lock};
    u64 lrf[6] = {0};
    vm[0] = fid;
    for (i64 act; (act = kcap4_fsm_step((u8 *)&kcs, sizeof kcs, (u8 *)doms, sizeof doms, (u8 *)vm, 72 * 8)) != 0;) {
        u64 a0 = vm[4], a1 = vm[5], a2 = vm[6], a3 = vm[7], a4 = vm[8], a5 = vm[9];
        if (act == 1) {
            if (a0 == 4)
                cap_lc_lock();
            else if (a1)
                lrf[a2] = spin_lock_irqsave(locks[a0]);
            else
                spin_lock(locks[a0]);
        } else if (act == 2) {
            if (a0 == 4)
                cap_lc_unlock();
            else if (a1)
                spin_unlock_irqrestore(locks[a0], lrf[a2]);
            else
                spin_unlock(locks[a0]);
        } else if (act == 3) {
            u8 *const tabs[20] = {0,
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
                                  FLOOR_MMIO,
                                  (a1 == 19 || a2 == 19) ? dom_pt((unsigned)a5) : 0};
            static const i64 tlens[20] = {0,
                                          sizeof doms,
                                          ST_LEN,
                                          sizeof caps_all,
                                          OBJS_LEN,
                                          sizeof g_tickets,
                                          sizeof g_ticket_slot_ep,
                                          sizeof frame_owner,
                                          sizeof dma_owner,
                                          sizeof kcs,
                                          CAP32_LEN,
                                          sizeof g_consent_bind,
                                          sizeof g_consent_tickets,
                                          sizeof g_reaper_q,
                                          sizeof g_snaps,
                                          sizeof CAP_SVC_TABLE,
                                          sizeof CAP_POLICY_C5_SUMMARY,
                                          sizeof percpu,
                                          G_FLOOR_MMIO_SIZE,
                                          PG};
            u8 *pa = a1 < 20 ? tabs[a1] : ((u8 *)vm + a5), *pb = a2 < 20 ? tabs[a2] : ((u8 *)vm + a5);
            i64 la = a1 < 20 ? tlens[a1] : 120, lb = a2 < 20 ? tlens[a2] : 120;
            u8 *pc = (u8 *)vm + a3;
            if (a0 == 3 || a0 == 4 || a0 == 7 || a0 == 8) {
                u64 wb[38];
                memcpy(wb, pc, a4);
                wb[a4 / 8] = a0 == 3 ? 47 : a0 == 4 ? 48 : a0 == 7 ? 41 : 42;
                vm[3] = (u64)k4_misc(pa, la, pb, lb, wb, (i64)a4 + 8);
                memcpy(pc, wb, a4);
            } else if (a0 == 1) {
                p64(pc, a4 - 8, g64(pc, a4 - 8) + 70);
                vm[3] = (u64)kcap4_misc_op(pa, la, pb, lb, pc, (i64)a4);
            } else
                vm[3] = (u64)(a0 == 0   ? kcap4_misc_op(pa, la, pb, lb, pc, (i64)a4)
                              : a0 == 9 ? kc4_core_op(pa, la, pb, lb, pc, (i64)a4)
                                        : -22);
        } else if (act == 4) {
            vm[3] = (u64)(a0 ? dom_copy_to_user((unsigned)a1, a2, (u8 *)vm + a3, a4)
                             : dom_copy_from_user((unsigned)a1, (u8 *)vm + a3, a2, a4));
        } else if (act == 5)
            vm[3] = clock_ns();
        else if (act == 6) {
            if (a0 == 0)
                invlpg(a1);
            else if (a0 == 2)
                vm[3] = (u64)upt_lookup(dom_pt((unsigned)a1), PG, (i64)a2, (i64)a3);
            else if (a0 == 3)
                vm[3] = (u64)upt_map(dom_pt((unsigned)a1), PG, (i64)a2, (i64)a3, (i64)a4);
            else if (a0 == 4)
                vm[3] = (u64)kcore_leaf_upt_range_ok(dom_pt((unsigned)a1), PG, (i64)a2, (i64)a3, (i64)a4);
            else if (a0 == 5)
                vm[3] = (u64)dom_map_fresh((unsigned)a1, a2, (i64)a3);
            else if (a0 == 6)
                vm[3] = dma_alloc((unsigned)a1);
            else if (a0 == 7)
                dma_free(a1);
            else if (a0 == 8)
                cap_scrub_free_batch((const u64 *)((u8 *)vm + a1), (i64)a2, (int)a3);
        } else if (act == 7) {
            if (a0 == 0)
                sched_set(st, ST_LEN, (unsigned)a1, (i64)a2);
            else if (a0 == 4) {
                if (a2) f[F_RIP] -= 2;
                (void)cap_resched_unlock_sched(f, (unsigned)a1, lrf[0]);
            }
        } else if (act == 8) {
            if (a0 == 1)
                vm[3] = (u64)capstone_consent_mint_admit((u8 *)vm + a1, 288);
            else if (a0 == 2)
                vm[3] = (u64)cap_egress_allowed((u8 *)vm + a1, 152);
        } else if (act == 9) {
            if (a0 == 10)
                vm[3] = (u64)(a2 == CAP32_OP_STORE_FENCE   ? afs_store_fence_op((unsigned)a1)
                              : a2 == CAP32_OP_TICKET_PROV ? afs_ticket_prov((unsigned)a1, a3, a4)
                              : a2 == CAP32_OP_POLICY_INFO ? afs_policy_info((unsigned)a1, a3)
                                                           : afs_space_op((unsigned)a1, a2, a3, a4));
            else if (a0 == 11)
                memset(&g_consent_bind[a1], 0, sizeof g_consent_bind[0]);
            else if (a0 == 12) {
                u64 sid = a1 <= 3 ? a1 : 0;
                int rs = find_live_slot_by_dom_id((u32)a2), os = find_live_slot_by_dom_id((u32)a3);
                u64 c8[8] = {g_space_epoch[sid],
                             g_space_needs_reconcile[sid],
                             (u64)capstone_afs_halt_serialized() | (os < 0 ? (1ull << 63) : 0ull),
                             g_live_egress_epoch,
                             kcs.ev_m_gen,
                             rs >= 0 ? doms[rs].dom_gen : 0ull,
                             a4,
                             os >= 0 ? doms[os].dom_gen : 0ull};
                memcpy((u8 *)vm + a5, c8, sizeof c8);
            } else if (a0 == 14) {
                u64 sp_ep = a1 < 4 ? g_space_epoch[a1] : 0;
                vm[3] =
                    a1 < 4 ? ((sp_ep & 1ull) | g_space_needs_reconcile[a1] | (u64)capstone_afs_halt_serialized()) : 0;
                vm[6] = sp_ep;
                vm[7] = g_live_egress_epoch;
                vm[8] = g_boot_id;
                vm[9] = a1 < 4 && capstone_display_quarantined() ? 1ull : 0ull;
            } else if (a0 == 16)
                vm[3] = (u64)capstone_afs_halted_schedlocked();
            else if (a0 == 19)
                vm[3] = (u64)cap_sys_perm((unsigned)a1, a2, a3, a4);
            else if (a0 == 20)
                vm[3] = (u64)cap_obj_permit((unsigned)a1, a2, (i64)a3);
            else if (a0 == 21)
                vm[3] = (u64)netbroker_sys_net_idx((unsigned)a1, a2, a3, a4);
            else if (a0 == 22) {
                i64 rc = capstone_blk_init(a1);
                if (rc == 0) {
                    u64 rf = spin_lock_irqsave(&frame_lock);
                    capstone_blk_clear_r3_inflight_locked(1);
                    spin_unlock_irqrestore(&frame_lock, rf);
                    (void)capstone_try_finish_deferred_files();
                    kick_cpu(0);
                }
                vm[3] = (u64)rc;
            } else if (a0 == 23) {
                if (a1 == 0) {
                    int ok = kkeystore_r3_write_admit_locked((u32)a2);
                    if (ok) memcpy(pa_ptr(G_DMA_R3_BOUNCE), pa_ptr(a3), PG);
                    vm[3] = (u64)ok;
                } else if (a1 == 1)
                    vm[3] = (u64)capstone_blk_io((unsigned)a2, doms[a2].dom_gen, a3, a4, a5, vm[14]);
                else if (a1 == 2)
                    blk_r3_finish_write((int)a2, (u32)a3);
                else if (a1 == 3)
                    (void)blk_op(pa_ptr(a2), PG, 10, 0, 0, 0, a3, 0, 0);
                else if (a1 == 4) {
                    if (a2 & 1) {
                        if (a3) kkeystore_r3_on_blk_write((u32)(a2 >> 8), (const u8 *)pa_ptr(a4));
                        blk_r3_finish_write((int)a3, (u32)(a2 >> 8));
                    }
                    if ((a2 & 2) && a3) kkeystore_r3_on_blk_flush();
                }
            } else if (a0 == 25)
                uart_write((const char *)vm + a1, a2);
            else if (a0 == 26)
                vm[3] = (u64)capstone_display_quarantined();
            else if (a0 == 27) {
                const u64 *gp = (const u64 *)((u8 *)vm + a3);
                vm[3] = (u64)capstone_gpu_commit_user((unsigned)a1, (u32)a2, (u32)gp[0], (u32)gp[1], (u32)gp[2],
                                                      (u32)gp[3], a4, 500);
            } else if (a0 == 28) {
                u64 dm[5] = {a1, g_boot_id, (kcs.wave2_mode ? 1ull : 0ull) | (g_wave3_mode ? 2ull : 0ull),
                             __atomic_load_n(&kcs.last_pic_exit_status, __ATOMIC_ACQUIRE), cap_live_mask()};
                memcpy((u8 *)vm + a2, dm, sizeof dm);
                u8 sv[sizeof CAP_SVC_TABLE + 8];
                memcpy(sv, CAP_SVC_TABLE, sizeof CAP_SVC_TABLE);
                p64(sv, sizeof CAP_SVC_TABLE, 24);
                i64 sf = k4_misc((u8 *)vm + a2, sizeof(struct dom_ident_out), doms, sizeof doms, sv, sizeof sv);
#ifdef CAPSTONE_W1_TESTS
                if (sf == 1) __atomic_store_n(&g_v21_init_saw_files_ready, 1, __ATOMIC_RELEASE);
#else
                (void)sf;
#endif
            } else if (a0 == 29)
                vm[3] = dom_is_live_slot((unsigned)a1) ? (u64)irq_take((unsigned)a2, (unsigned)a1) : (u64)(i64)-999;
            else if (a0 == 30)
                vm[3] = (u64)capstone_inp_try_pop((u8 *)vm + a1);
            else if (a0 == 31)
                capstone_inp_clear_waiter((unsigned)a1);
            else if (a0 == 32) {
                u64 srf = 0;
                if (!capstone_inp_arm_wait((unsigned)a1, (u8 *)vm + a2, &srf)) {
                    if (dom_is_live_slot((unsigned)a1)) {
                        (void)inp_wake_call(2, a1, 0);
                        f[F_RIP] -= 2;
                    }
                    (void)cap_resched_unlock_sched(f, (unsigned)a3, srf);
                    vm[3] = 0;
                } else
                    vm[3] = 1;
            } else if (a0 == 33)
                vm[3] = (u64)afs_ready_commit_locked((unsigned)a1, a2, (u8 *)vm + a3);
            else if (a0 == 34)
                rebind_files_blk_cap_locked((unsigned)a1);
            else if (a0 == 40) {
                f[F_RAX] = a1;
                if (a2) f[F_RDX] = a2;
            } else if (a0 == 41) {
                if (dom_is_live_slot((unsigned)a1)) cap_merge_ticket_pending_prov_locked((unsigned)a1, &g_tickets[a2]);
            } else if (a0 == 42)
                (void)k4_misc2(f, CTX_BYTES, (u8 *)vm + a1, 32, a2, a3, 0);
            else if (a0 == 43) {
                int fti = -1;
                vm[3] = afs_recv_gate_prov_framelocked((unsigned)a1, (u8 *)vm + a2, &fti);
                vm[7] = (u64)(i64)fti;
            } else if (a0 == 45)
                afs_recv_fold_prov_framelocked((unsigned)a1, (int)a2, a3);
            else if (a0 == 46) {
                if (ipc_wait_transition_sched_locked((unsigned)a1)) f[F_RIP] -= 2;
                resched_locked(f, (unsigned)a2);
                spin_unlock_irqrestore(&sched_lock, lrf[1]);
                spin_unlock_irqrestore(&frame_lock, lrf[0]);
                spin_unlock(&prov_lock);
                stop_if_idle_now((unsigned)a2);
            } else if (a0 == 50)
                netbroker_handle_send_from_user((unsigned)a1, f, a2, a3, a4);
            else if (a0 == 51)
                vm[3] =
                    a2 ? 0 : (u64)afs_request_gate_locked((unsigned)a1, &doms[a3], (u16)(a4 & 0xffffu), a4, a5, 0, 0);
            else if (a0 == 52)
                vm[3] = cap_live_mask();
            else if (a0 == 53) {
                i64 kg = doms[a1].dom_id == DOM_FILES ? afs_kernel_reply_gate_locked((unsigned)a1, a3) : 0;
                spin_unlock_irqrestore(&frame_lock, lrf[0]);
                if (kg != 0)
                    f[F_RAX] = (u64)kg;
                else
                    netbroker_handle_reply_from_files((unsigned)a1, f, a3, a4, a5, (int)a2);
            } else if (a0 == 54)
                g_ticket_slot_ep[a1]++;
            else if (a0 == 55) {
                u64 rf = spin_lock_irqsave(&frame_lock);
                cap_ipc_abort_locked((int)a1, a2, (int)(i64)a3, 0);
                spin_unlock_irqrestore(&frame_lock, rf);
            } else if (a0 == 56) {
                u32 mask = ncpu > 1 ? __atomic_load_n(&doms[a1].loaded_cpu_mask, __ATOMIC_ACQUIRE) &
                                          ((1u << ncpu) - 1u) & ~(1u << cpu_id())
                                    : 0;
                if (mask != 0 && cap_tlb_shoot_sync(mask, a2) < 0) {
                    print("CAPSTONE_TLB_WAIT_TIMEOUT tlb_wait\n");
                    u64 rf = spin_lock_irqsave(&frame_lock);
                    cap_ipc_abort_locked((int)a3, a4, (int)(i64)a5, 0);
                    spin_unlock_irqrestore(&frame_lock, rf);
                    doms[a1].quarantined = 1;
                    f[F_RAX] = (u64)AOS_EIO;
                    unsigned cc = cpu_id();
                    u64 srf = spin_lock_irqsave(&sched_lock);
                    cut1_end_locked((unsigned)a1, END_FAULT, -1);
                    resched_locked(f, cc);
                    spin_unlock_irqrestore(&sched_lock, srf);
                    stop_if_idle_now(cc);
                    vm[3] = (u64)(i64)-1;
                } else
                    vm[3] = 0;
            } else if (a0 == 57) {
                unsigned d0 = (unsigned)a1;
                int ir = (int)a2, ds = (int)a3, ati = (int)(a4 & 255), ch = (int)((a4 >> 8) & 1), ti = (int)(i64)vm[19];
                u32 ss = (u32)(a4 >> 16);
                u64 mpa = vm[59], msg0 = vm[11], va0 = vm[12], rtok0 = vm[13];
                u16 op16 = (u16)(msg0 & 0xffffu);
                struct dom *dst = &doms[ds];
                struct afs_fold fo = {0};
                i64 err = ir ? afs_reply_gate_locked(d0, ds, dst, &g_tickets[ti], msg0, vm[14], mpa, &fo)
                             : afs_request_gate_locked(d0, dst, op16, msg0, va0, mpa, 1);
                if (err == 0 &&
                    ((dst->dom_id != DOM_FILES && capstone_afs_writer_reserved_locked(d0)) ||
                     (ch && afs_writer_frozen_locked(ds, dst, doms[d0].dom_hwm & 7u, doms[d0].dom_fhwm & 7u, ss))))
                    err = AOS_EAGAIN;
                if (err == 0) {
                    u64 otok = ir ? rtok0 : ++g_next_reply_tok;
                    u64 tm[37] = {(u64)ir | (fo.queue ? 2ull : 0ull),
                                  (u64)(ir ? ti : ati),
                                  (u64)op16 | (((msg0 >> 48) & 0x3fffu) << 16),
                                  (u64)d0 | ((u64)ds << 8),
                                  g_boot_id,
                                  otok,
                                  ir ? 0ull : ++g_ticket_slot_ep[ati],
                                  a5};
                    tm[22] = 2;
                    tm[36] = 42;
                    if (k4_misc(doms, sizeof doms, g_tickets, sizeof g_tickets, tm, sizeof tm) == 1)
                        g_ticket_slot_ep[ti]++;
                    if (!ir) afs_ticket_admit_locked(&g_tickets[ati], d0, dst, mpa, msg0, op16);
                    afs_commit_locked(ir && fo.queue ? &g_tickets[ti] : 0, &fo);
                    if (ch) cap_merge_prov_locked((unsigned)ds, doms[d0].dom_hwm & 7u, doms[d0].dom_fhwm & 7u, ss);
                    vm[6] = otok;
                }
                vm[3] = (u64)err;
            } else if (a0 == 58) {
                u64 *sc = (u64 *)((u8 *)vm + a3);
                sc[3] = g_boot_id;
                if (a1) sc[7] = g_ticket_slot_ep[a2];
            } else if (a0 == 59)
                cap_wake_slot_under_framelock((unsigned)a1);
            else if (a0 == 60) {
                for (u64 batch[65] = {0}; a2 && batch[0] < 512;) {
                    batch[1] = a1 + 1u;
                    batch[2] = KERNEL_RECLAIM;
                    u64 rf = spin_lock_irqsave(&frame_lock);
                    i64 np = kcore_leaf_pt_detach_pool(pa_ptr(a2), PG, frame_owner, sizeof frame_owner, (u8 *)batch,
                                                       sizeof batch);
                    if (np > 0)
                        __atomic_store_n(&doms[a1].pages, doms[a1].pages >= (u64)np ? doms[a1].pages - (u64)np : 0,
                                         __ATOMIC_RELAXED);
                    spin_unlock_irqrestore(&frame_lock, rf);
                    cap_scrub_free_batch(batch + 1, np, 0);
                }
                i64 wn = (i64)((a1 + 1u) | ((u32)KERNEL_RECLAIM << 8));
                cap_reap_owner_pool(frame_owner, sizeof frame_owner, G_POOL, wn, 0);
                if (a3 && !capstone_dma_quarantined())
                    cap_reap_owner_pool(dma_owner, sizeof dma_owner, G_DMA_USER, wn, 1);
                cap_scrub_free_batch((const u64 *)((u8 *)vm + a4), 4, 0);
            } else if (a0 == 61)
                vm[3] = (u64)capstone_try_finish_deferred_files();
            else if (a0 == 62) {
                vm[6] = g_reaper_q[a1].slot;
                vm[7] = g_reaper_q[a1].dom_gen;
            } else if (a0 == 63) {
                if (a1 == 0) {
                    const u8 *rb = (const u8 *)vm + 160;
                    for (i64 k = 0; k < (i64)a2; ++k) {
                        unsigned i = rb[k];
                        if (!afs_reap_ticket_framelocked(&g_tickets[i], (u32)a3)) {
                            g_tickets[i].state = TICKET_FREE;
                            g_ticket_slot_ep[i]++;
                        }
                    }
                    if (a3 == DOM_BLK_DRV) {
                        afs_blk_reset_framelocked(a4);
                        capstone_blk_close_locked(a4);
                    }
                    if (a3 == DOM_NIC_DRV) netbroker_nic_close_locked(a4);
                } else {
                    int tf = 0, q = reaper_wait_quiesce((unsigned)a2, &tf);
                    vm[3] = ((const struct boot_info_cap *)(uintptr_t)G_BOOT_INFO)->flags | ((u64)(q ? 1u : 0u) << 32);
                    vm[8] = (u64)tf;
                }
            } else if (a0 == 64) {
                if (a1 == 0)
                    cap_afs_fence_death_locked((unsigned)a2, (u32)a3, a4);
                else if (a1 == 1) {
                    u64 pf = a5 & 255, tf = a5 >> 8;
                    if (pf & 4) {
                        if (pf & 32) (void)kkeystore_on_dom_cut2(DOM_FILES, a4);
                        u64 rf = spin_lock_irqsave(&frame_lock);
                        reaper_expire_callee_framelocked((u32)a3, a4);
                        spin_unlock_irqrestore(&frame_lock, rf);
                        if (!tf) (void)def_files_lclocked(3 | ((i64)a2 << 8), 0);
                    }
                    if (pf & 2) netbroker_nic_cut2_post((unsigned)a2, a4, 0);
                    if (pf & 1) (void)cap_reaper_reset_blk(1, (u32)a3, a4);
                } else if (a1 == 2) {
                    fpu_scrub((unsigned)a2);
                    invalidate_dependents_bfs((u32)a3);
                    cap_afs_fence_death_locked((unsigned)a2, (u32)a3, a4);
                } else if (a1 == 3)
                    cap_free_slot_schedlocked((unsigned)a2);
            } else if (a0 == 65) {
                int dack =
                    (a4 & 1) ? (capstone_blk_clear_owner((unsigned)a1), cap_reaper_reset_blk(0, (u32)a2, a3)) : 0;
                if (a4 & 2) netbroker_nic_cut2_post((unsigned)a1, a3, 1);
                capstone_inp_clear_waiter((unsigned)a1);
                if (a4 & 8) (void)capstone_gpu_emergency_takeover(500);
                int ksd = (a4 & 32) ? kkeystore_on_dom_cut2((u32)a2, a3) : 1;
                u64 rf = spin_lock_irqsave(&frame_lock), rh[3] = {a1, a2, a3};
                u8 rb[536];
                reaper_expire_callee_framelocked((u32)a2, a3);
                p64(rb, 528, 12);
                for (i64 rr; memcpy(rb, rh, sizeof rh),
                             (rr = k4_misc(doms, sizeof doms, frame_owner, sizeof frame_owner, rb, sizeof rb)),
                             (rr & 0xffff) > 0;) {
                    for (i64 i = 0; i < (rr & 0xffff); ++i)
                        afs_unread_request_retired_framelocked((u32)a2, a3, g64(rb, (u64)i * 8));
                    spin_unlock_irqrestore(&frame_lock, rf);
                    cap_scrub_free_batch((const u64 *)(rb + 256), rr >> 16, 0);
                    rf = spin_lock_irqsave(&frame_lock);
                }
                memcpy(rb, rh, sizeof rh);
                p64(rb, 528, 13);
                i64 n_own = k4_misc(doms, sizeof doms, frame_owner, sizeof frame_owner, rb, sizeof rb);
                spin_unlock_irqrestore(&frame_lock, rf);
                cap_scrub_free_batch((const u64 *)rb, n_own, 0);
                as_destroy_capstone((unsigned)a1, dack);
                vm[3] = (u64)ksd;
            } else if (a0 == 70)
                vm[3] = (u64)transitive_deps_ready((u32)a1);
            else if (a0 == 71) {
                if (a1 == 0)
                    vm[3] = (u64)spawn_slot_op(0, a2, a3, 0, 0, 0, 0, 0, 0, 0);
                else if (a1 == 1) {
                    (void)spawn_slot_op(1, a2, a3, a4, vm[21], kcs.aosu1_svn, vm[22], vm[23], a5, vm[29]);
                    fpu_scrub((unsigned)a2);
                } else
                    (void)spawn_slot_op(2, a2, a3, a4, a5, 0, 0, 0, 0, 0);
            } else if (a0 == 72) {
                struct cap_snapshot *sn = find_snap((u32)a2);
                i64 rc =
                    (sn && dom_as_create((unsigned)a1) && dom_elf_map_snapshot((unsigned)a1, sn) == 0) ? 0 : AOS_ENOMEM;
                for (u64 va = U_STACK_LO; rc == 0 && va < U_STACK_TOP; va += PG)
                    if (dom_map_fresh((unsigned)a1, va, 1) != 0) rc = AOS_ENOMEM;
                vm[3] = rc == 0 ? g64(pa_ptr(sn->frames[0]), 24) : (u64)rc;
            } else if (a0 == 73)
                cap_release_spawn_slot((unsigned)a1);
            else if (a0 == 74) {
                if ((vm[20] & (1u << CAP_KEYSTORE)) && a2 == DOM_INIT) kkeystore_bind_init_gen(a3);
                u64 mops[70] = {0, 0, 0, a1, a2, vm[20], a4, vm[24], vm[25]};
                mops[69] = 22;
                i64 nm = k4_misc(doms, sizeof doms, st, ST_LEN, mops + 3, sizeof mops - 24);
                mops[0] = (a1 << 4) | ((u64)nm << 8);
                mops[69] = 23;
                if (k4_misc(caps_all, sizeof caps_all, objs, OBJS_LEN, mops, sizeof mops) != 0)
                    panic("capstone dom obj");
            } else if (a0 == 75)
                netbroker_nic_set_owner_locked(a1);
            else if (a0 == 76) {
#ifdef CAPSTONE_W1_TESTS
                int tks = g_test_spawn_cut1_kill_slot;
                g_test_spawn_cut1_kill_slot = -1;
                i64 tpst = tks >= 0 ? k4_test(doms, sizeof doms, st, ST_LEN, (u64)tks, 0, 10) : 0;
#endif
                int ok = (a2 == DOM_INIT || transitive_deps_ready((u32)a2));
#ifdef CAPSTONE_W1_TESTS
                if (!ok && tks >= 0) {
                    if (k4_test(doms, sizeof doms, st, ST_LEN, (u64)tks, (u64)(1 | (tpst << 8) | ((i64)a1 << 16)), 10))
                        g_test_spawn_saw_dying_before_inval = 1;
                    cut1_end_locked((unsigned)tks, END_FAULT, -1);
                }
#endif
                vm[3] = (u64)ok;
            } else if (a0 == 77)
                kick_idle_cpus();
            else if (a0 == 78) {
                u64 fc[25] = {0};
                if (a1 != 3) memcpy(fc, f, CTX_BYTES);
                fc[22] = a1;
                fc[24] = 40;
                i64 r = k4_misc(FLOOR_MMIO, G_FLOOR_MMIO_SIZE, &kcs, sizeof kcs, fc, sizeof fc);
                if (a1 != 3) memcpy(f, fc, CTX_BYTES);
                vm[3] = a1 == 3 ? (u64)r : 0;
            } else if (a0 == 80) {
                if (a1 && g_wave3_mode) (void)netbroker_step();
                u64 rc[25];
                memcpy(rc, f, CTX_BYTES);
                rc[22] = a1;
                rc[23] = a2 | (a3 << 8);
                rc[24] = 45;
                i64 r = k4_misc(doms, sizeof doms, st, ST_LEN, rc, sizeof rc);
                if (!a1 && r >= 0) memcpy(f, rc, CTX_BYTES);
                if (a1) {
                    if (r)
                        ++percpu[a3 & 255].sysret_fast;
                    else
                        ++percpu[a3 & 255].sysret_slow;
                }
                vm[3] = (u64)r;
            } else if (a0 == 81) {
                (void)cap_end_and_resched((unsigned)a2, (unsigned)a3, f, END_NONE, 0);
                ++percpu[a3].sysret_slow;
            } else if (a0 == 82)
                vm[3] = (u64)cap_sys_sub(a1, (unsigned)a2, (unsigned)a3, f);
            else if (a0 == 83) {
                if (!dom_is_live_slot((unsigned)a1)) {
                    f[F_RAX] = (u64)AOS_ESTALE;
                    vm[3] = 0;
                } else {
                    cut1_end_locked((unsigned)a1, END_KILLED, -1);
                    if (a1 == a2) {
                        resched_locked(f, (unsigned)a3);
                        vm[3] = 1;
                    } else {
                        (void)cap_slot_on_cpu_mask((unsigned)a1, 0, 1);
                        f[F_RAX] = 0;
                        vm[3] = 0;
                    }
                }
            } else if (a0 == 84)
                vm[3] = (u64)(a1 == 0   ? capstone_blk_irq_gate(0, (unsigned)a2, doms[a2].dom_gen, (int)a3)
                              : a1 == 1 ? capstone_net_irq_gate((unsigned)a2, doms[a2].dom_gen, (int)a3)
                                        : AOS_EPERM);
            else if (a0 == 85)
                vm[3] = (u64)cap_ks_sub((unsigned)a1, (unsigned)a2, f, (i64)a3, a4);
            else if (a0 == 86) {
                if (a1) g_afs_frontier_poison = 1;
                if ((i64)a2 > 0) {
                    u8 *sc = (u8 *)vm + a3;
                    for (i64 k = 0; k < (i64)a2; ++k)
                        afs_ticket_expired_framelocked(&g_tickets[sc[8 + k]]);
                    p64(sc, 0, a2 | (cap_live_mask() << 16));
                    p64(sc, 72, 10);
                    cap_wake_mask((u64)k4_misc(g_tickets, sizeof g_tickets, doms, sizeof doms, sc, 80), 3u);
                }
            } else if (a0 == 87) {
                if (g_wave3_mode) netbroker_timer_tick(a1);
                cap_wake_mask((u64)inp_wake_call(3, a1, 0), 4u);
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
                if (__atomic_load_n(&sched_lock, __ATOMIC_RELAXED)) g_test_recv_held_bits |= 2u;
                if (!capstone_afs_halted_schedlocked()) g_test_recv_held_bits |= 8u;
                g_test_recv_seq_map = __atomic_load_n(&g_test_sched_lock_seq, __ATOMIC_RELAXED);
            } else if (a0 == 4 && g_test_revoke_before_step3 >= 0) {
                u64 rprf = spin_lock_irqsave(&permit_lock);
                obj_revoke_all(objs, OBJS_LEN, g_test_revoke_before_step3);
                g_test_revoke_before_step3 = -1;
                spin_unlock_irqrestore(&permit_lock, rprf);
            } else if (a0 == 5)
                cap_test_kill_under_permit(&g_test_svc_ready_kill_slot, &lrf[1]);
            else if (a0 == 6)
                cap_test_kill_under_permit(&g_test_svc_ready_post_store_kill_slot, &lrf[1]);
#endif
        }
    }
    return (i64)vm[3];
}
static i64 sys_dom_ident(unsigned d, u64 out_va) {
    u64 vm[72] = {0, 0, d, 0, 0, 0, 0, 0, 0, 0, out_va};
    return cap_run_fsm(3u, vm, 0);
}

int cap_health_begin_advance(void) {
    spin_lock(&lifecycle_lock);
    int ok = (int)k4_misc2(&kcs, sizeof kcs, doms, sizeof doms, 1u | (cap_live_mask() << 8), 0, 18);
    spin_unlock(&lifecycle_lock);
    return ok;
}
void cap_health_finish_advance(int ok) {
    spin_lock(&lifecycle_lock);
    (void)k4_misc2(&kcs, sizeof kcs, doms, sizeof doms, 2u | ((u64)(ok ? 1u : 0u) << 24), 0, 18);
    spin_unlock(&lifecycle_lock);
}
#ifdef CAPSTONE_W1_TESTS
u32 cap_test_set_health_state(u32 state) {
    return (u32)k4_misc2(&kcs, sizeof kcs, doms, sizeof doms, 4u | ((u64)state << 24), 0, 18);
}
#endif

static void sys_floor_op(unsigned d, u64 *f) {
    f[F_RDX] = OUTCOME_CLEAN_NONE;
    u64 vm[72] = {0, 0, d, 0, 0, 0, 0, 0, 0, 0, f[F_RDI], f[F_RSI]};
    i64 rc = cap_run_fsm(8u | (1u << 8), vm, f);
    if (rc < 0) f[F_RAX] = (u64)rc;
}
static i64 sys_spawn_cert(unsigned d, u64 cap, u64 dom_id) {
    if (cap_sys_perm(d, SYS_DOMAIN_SPAWN_CERT, cap, 0) < 0) return AOS_EPERM;
    if (dom_id == DOM_FILES && __atomic_load_n(&kcs.deferred_files_slot, __ATOMIC_ACQUIRE) >= 0)
        (void)capstone_try_finish_deferred_files();
    spin_lock(&lifecycle_lock);
    i64 rc = spawn_from_snapshot((u32)dom_id, (int)d);
    spin_unlock(&lifecycle_lock);
    return rc;
}
static i64 sys_svc_ready(unsigned d, u64 obs_va, u64 store_gen) {
    u64 vm[72] = {0, 0, d, 0, 0, 0, 0, 0, 0, 0, obs_va, store_gen};
    return cap_run_fsm(4u, vm, 0);
}
static void sys_ipc_send_cap(unsigned d, u64 *f) {
    u64 va = f[F_RDX], afs_dw = (doms[d].dom_id == DOM_FILES) ? f[F_R8] : 0;
    f[F_RDX] = 0;
    u64 vm[72] = {0, 0, d, 0, 0, 0, 0, 0, 0, 0, f[F_RDI], f[F_RSI], va, f[F_R10], afs_dw};
    i64 rc = cap_run_fsm(6u, vm, f);
    if (rc < 0 && rc != -999) f[F_RAX] = (u64)rc;
}
static int sys_ipc_recv_cap(unsigned d, unsigned c, u64 *f, int wait) {
    u64 vm[72] = {0, 0, d, 0, 0, 0, 0, 0, 0, 0, f[F_RDI], (u64)wait, c};
    return (int)cap_run_fsm(5u, vm, f);
}
static i64 sys_mem_cap(unsigned d, u64 nr, u64 va, u64 n) {
    u64 vm[72] = {0, 0, d, 0, 0, 0, 0, 0, 0, 0, nr, va, n};
    return cap_run_fsm(2u | (5u << 8), vm, 0);
}
static i64 sys_dma_cap(unsigned d, u64 slot, u64 va) {
    u64 vm[72] = {0, 0, d, 0, 0, 0, 0, 0, 0, 0, slot, va};
    return cap_run_fsm(2u, vm, 0);
}
static i64 sys_blk_io_cap(unsigned d, u64 *f) {
    u64 tpm = (((const struct boot_info_cap *)(uintptr_t)G_BOOT_INFO)->flags & G_BOOT_INFO_FLAG_TPM) ? 1ull : 0ull;
    u64 vm[72] = {0, 0, d, 0, 0, 0, 0, 0, 0, 0, f[F_RDI], f[F_RSI], f[F_RDX], f[F_R10], f[F_R8], tpm};
    return cap_run_fsm(1u, vm, f);
}
static int sys_irq_wait_cap(unsigned d, unsigned c, u64 *f) {
    u64 vm[72] = {0, 0, d, 0, 0, 0, 0, 0, 0, 0, f[F_RDI], c};
    int sw = (int)cap_run_fsm(3u | (2u << 8), vm, f);
    if (!sw) f[F_RAX] = vm[20];
    return sw;
}
static i64 sys_console_cap(unsigned d, u64 slot, u64 va, u64 n) {
    u64 vm[72] = {0, 0, d, 0, 0, 0, 0, 0, 0, 0, slot, va, n};
    return cap_run_fsm(2u | (1u << 8), vm, 0);
}
static i64 sys_cap32_op(unsigned d, u64 op, u64 arg, u64 aux) {
    u64 vm[72] = {0, 0, d, 0, 0, 0, 0, 0, 0, 0, op, arg, aux};
    return cap_run_fsm(0u, vm, 0);
}
static i64 sys_gpu_commit(unsigned d, u64 gc, u64 band, u64 xy, u64 wh, u64 va) {
    u64 vm[72] = {0, 0, d, 0, 0, 0, 0, 0, 0, 0, gc, band, xy, wh, va};
    return cap_run_fsm(2u | (3u << 8), vm, 0);
}
static int sys_inp_recv(unsigned d, unsigned c, u64 *f) {
    u64 vm[72] = {0, 0, d, 0, 0, 0, 0, 0, 0, 0, f[F_RDI], f[F_RSI], f[F_RDX], c};
    int sw = (int)cap_run_fsm(3u | (3u << 8), vm, f);
    if (!sw) f[F_RAX] = vm[20];
    return sw;
}

static int cap_end_and_resched(unsigned d, unsigned c, u64 *f, int why, int code) {
    u64 srf = spin_lock_irqsave(&sched_lock);
    if (why != END_NONE) cut1_end_locked(d, why, code);
    resched_locked(f, c);
    spin_unlock_irqrestore(&sched_lock, srf);
    return 1;
}

#ifdef CAPSTONE_W1_TESTS
static int cap_test_apply_sys_hook(unsigned d, unsigned c, u64 *f, i64 kind, int *sw) {
    u64 hst[6] = {g_test_files_cut_flush, g_test_files_fail_flush, g_test_files_cut_mask,
                  (u64)g_test_afs_picker_bump, g_test_v21_ks_cut_op, g_test_v21_ks_fail_op};
    i64 ha = k4_test(hst, sizeof hst, f, CTX_BYTES, doms[d].dom_id, (u64)kind, 4);
    g_test_files_cut_flush = (u32)hst[0];
    g_test_files_fail_flush = (u32)hst[1];
    g_test_v21_ks_cut_op = (u32)hst[4];
    g_test_v21_ks_fail_op = (u32)hst[5];
    if (kind == 0 && ha == 1 && g_test_files_cut_mask) {
        __asm__ volatile("outw %0, %1" ::"a"((u16)g_test_files_cut_mask), "d"((u16)0x5f0));
        g_test_files_cut_mask = 0;
    }
    if (kind == 0 && ha == 3) {
        u8 pq[24];
        g_test_afs_picker_reqs++;
        if (dom_copy_from_user(d, pq, f[F_RDX] + 72, sizeof pq) && g64(pq, 8) != 0 && g_test_afs_picker_bump == 1) {
            u64 prf = spin_lock_irqsave(&permit_lock);
            g_space_epoch[2] += 2;
            spin_unlock_irqrestore(&permit_lock, prf);
            g_test_afs_picker_bump = 2;
        }
    }
    if (ha == 1) {
        *sw = cap_end_and_resched(d, c, f, END_FAULT, -1);
        return 1;
    }
    if (ha == 2) {
        f[F_RAX] = (u64)AOS_EIO;
        if (kind == 1) f[F_RDX] = BOOT_ERR_INDET;
        return 1;
    }
    return 0;
}
#endif

static int cap_sys_sub(u64 rt, unsigned d, unsigned c, u64 *f) {
    int sw = 0;
    if (rt == 1 || rt == 2) return cap_end_and_resched(d, c, f, rt == 1 ? END_NONE : END_EXIT, (int)f[F_RDI]);
    if (rt == 3) {
#ifdef CAPSTONE_W1_TESTS
        if (!cap_test_apply_sys_hook(d, c, f, 0, &sw)) sys_ipc_send_cap(d, f);
#else
        sys_ipc_send_cap(d, f);
#endif
        return sw;
    }
    if (rt == 4 || rt == 5) return sys_ipc_recv_cap(d, c, f, rt == 5);
    if (rt == 6) return sys_irq_wait_cap(d, c, f);
    if (rt == 18) return sys_inp_recv(d, c, f);
    if (rt == 20) {
        sys_floor_op(d, f);
        return 0;
    }
    f[F_RAX] = (u64)(rt == 7    ? sys_mem_cap(d, f[F_RAX], f[F_RDI], f[F_RSI])
                     : rt == 8  ? sys_dma_cap(d, f[F_RDI], f[F_RSI])
                     : rt == 14 ? sys_console_cap(d, f[F_RDI], f[F_RSI], f[F_RDX])
                     : rt == 15 ? sys_blk_io_cap(d, f)
                     : rt == 16 ? sys_cap32_op(d, f[F_RDI], f[F_RSI], f[F_RDX])
                     : rt == 17 ? sys_gpu_commit(d, f[F_RDI], f[F_RSI], f[F_RDX], f[F_R10], f[F_R8])
                     : rt == 19 ? sys_dom_ident(d, f[F_RDI])
                     : rt == 21 ? sys_spawn_cert(d, f[F_RDI], f[F_RSI])
                                : sys_svc_ready(d, f[F_RDI], f[F_RSI]));
    return 0;
}
static int cap_ks_sub(unsigned d, unsigned c, u64 *f, i64 kerr, u64 rsi) {
    u64 rdx_out = BOOT_ERR_CLEAN;
    if (kerr == 0 && doms[d].dom_id == DOM_FILES) kerr = afs_keystore_gate(d, rsi);
    if (kerr != 0) {
        f[F_RAX] = (u64)kerr;
        f[F_RDX] = BOOT_ERR_CLEAN;
        return 0;
    }
#ifdef CAPSTONE_W1_TESTS
    int sw = 0;
    if (cap_test_apply_sys_hook(d, c, f, 1, &sw)) return sw;
#else
    (void)c;
#endif
    __asm__ volatile("sti" ::: "memory");
    f[F_RAX] = (u64)kkeystore_syscall(d, doms[d].dom_id, doms[d].dom_gen, f[F_RDI], f[F_RSI], f[F_RDX], f[F_R10],
                                      f[F_R8], f[F_R9], &rdx_out);
    __asm__ volatile("cli" ::: "memory");
    f[F_RDX] = rdx_out;
    return 0;
}
int capstone_syscall_dispatch(unsigned d, unsigned c, u64 *f) {
    u64 vm[72] = {0, 0, d, 0, 0, 0, 0, 0, 0, 0, c, f[F_RAX], f[F_RDI], f[F_RSI]};
    return (int)cap_run_fsm(9u, vm, f);
}

#ifdef CAPSTONE_W1_TESTS
#include "kcapstone_w1_tests.inc"
#include "kcapstone_w2_tests.inc"
#include "kcapstone_w3_tests.inc"
#include "kcapstone_fs_tests.inc"
#endif

#ifdef CAPSTONE_W1_TESTS
static void v21_cut1_fault(unsigned slot) {
    u64 srf = spin_lock_irqsave(&sched_lock);
    cut1_end_locked(slot, END_FAULT, -1);
    spin_unlock_irqrestore(&sched_lock, srf);
}
static void v21_emit_fmt(const void *hdr, size_t n) {
    u8 pb[256];
    memcpy(pb, hdr, n);
    i64 tn = k4_test(pb, sizeof pb, 0, 0, 0, 0, 7);
    if (tn > 0) uart_write((const char *)pb, (size_t)tn);
}
static i64 v21_ks_call(unsigned fs, unsigned call_d, u64 op, u64 va, u64 len, u64 *rdx) {
    u64 fgen = doms[fs].dom_gen, fcap = kkeystore_test_mint_files_cap(fgen);
    return fcap ? kkeystore_syscall(call_d, DOM_FILES, fgen, fcap, op, 0, 0, va, len, rdx) : -1;
}
static void v21_post_exec(u64 fc[22], u64 op) {
    fc[20] = op;
    fc[21] = 9;
    (void)kcap_test_all_op((u8 *)&kcs, sizeof kcs, (u8 *)doms, sizeof doms, (u8 *)fc, 22 * 8);
}
static i64 v21_eval(u64 k, u64 x0, u64 x1, u64 x2, u64 x3, u64 x4) {
    u64 c[7] = {k, x0, x1, x2, x3, x4, 11};
    return kcap_test_all_op(0, 0, 0, 0, (u8 *)c, sizeof c);
}
static void v21_loop_hook(u64 vt[13]) {
    vt[1] = (u64)__atomic_load_n(&g_v21_init_saw_files_ready, __ATOMIC_ACQUIRE);
    vt[2] = __atomic_load_n(&kcs.blk_inflight_r3_write, __ATOMIC_ACQUIRE);
    vt[12] = 5;
    i64 va = kcap_test_all_op((u8 *)doms, sizeof doms, st, ST_LEN, (u8 *)vt, 13 * 8);
    if (va == 1 || va == 2) {
        v21_cut1_fault((unsigned)vt[10]);
        if (va == 2 && (capstone_reaper_step(),
                        __atomic_load_n(&kcs.deferred_files_slot, __ATOMIC_ACQUIRE) == (i64)vt[10] &&
                            kkeystore_r3_inflight_count() == 1u))
            vt[7] = 1;
    } else if (va == 3) {
        u64 fake_f[24];
        (void)k4_test(doms, sizeof doms, fake_f, sizeof fake_f, 1, 0, 6);
        if (sys_blk_io_cap((unsigned)vt[10], fake_f) == AOS_EIO &&
            __atomic_load_n(&kcs.blk_inflight_r3_write, __ATOMIC_ACQUIRE) != 0 && kkeystore_r3_inflight_count() == 1u)
            vt[9] = 1;
    }
}
static void v21_run_post_tests(const u64 vt[13]) {
    static u8 fake_sec[4096];
    u8 tbuf[256];
    u64 fc[22] = {vt[0], 0,     0,     0,    (u64)kcs.init_exit_code, g_tpm_effective_svn, vt[3], vt[4],
                  vt[5], vt[6], vt[7], vt[9]};
    for (;;) {
        v21_post_exec(fc, 0);
        fc[14] = kkeystore_r3_inflight_count();
        fc[15] = kkeystore_test_tx_token();
        fc[16] = kkeystore_test_reap_pending();
        fc[17] = (u64)kkeystore_test_bitmap_ready();
        fc[20] = 8;
        i64 act = kcap_test_all_op((u8 *)doms, sizeof doms, st, ST_LEN, (u8 *)fc, 21 * 8);
        if (act == 0) break;
        unsigned fs = (unsigned)fc[2];
        if (act == 1 || act == 5) {
            if (act == 5) {
                v21_post_exec(fc, 1);
                u64 tl0 = kcs.reaper_tail & 31u;
                int fin = capstone_try_finish_deferred_files();
                if (fin != 2 || kcs.reaper_tail != ((tl0 + 1u) & 31u) ||
                    g_reaper_q[tl0].slot != fs || g_reaper_q[tl0].dom_gen != doms[fs].dom_gen)
                    fc[19] = 99;
            }
            while (capstone_reaper_step()) {}
            if (act == 1) fc[18] = kcs.blk_inflight_r3_write;
        } else if (act == 2) (void)capstone_reaper_step();
        else if (act == 3) v21_cut1_fault((unsigned)fc[18]);
        else if (act == 4) {
            u64 rdx = 0;
            (void)k4_test(doms, sizeof doms, tbuf, 24, 0, kkeystore_test_cur_gen(), 6);
            i64 r = v21_ks_call(fs, ST_ND, KS_OP_AOSK_RESERVE, (u64)tbuf, 24u, &rdx);
            if (r == 0 && kkeystore_test_tx_token() != 0ULL) __atomic_add_fetch(&doms[fs].active_syscalls, 1u, __ATOMIC_SEQ_CST);
            fc[19] = (u64)r;
        } else if (act == 6) {
            spin_lock(&lifecycle_lock);
            i64 sp = spawn_from_snapshot(DOM_FILES, -1);
            spin_unlock(&lifecycle_lock);
            int fs3 = find_live_slot_by_dom_id(DOM_FILES);
            u64 fva = U_HEAP + 120ull * PG, r3 = 0;
            i64 mrc = (sp >= 0 && fs3 >= 0) ? sys_mem_cap((unsigned)fs3, SYS_MEM_ALLOC_PAGES, fva, 1) : -1;
            i64 krc = mrc == 1 ? v21_ks_call((unsigned)fs3, (unsigned)fs3, KS_OP_AOSK_RECONCILE, fva, 56u, &r3) : -1;
            fc[19] = (u64)v21_eval(6, (u64)sp, (u64)(i64)fs3, (u64)mrc, (u64)krc, (u64)kkeystore_test_bitmap_ready());
            if (sp >= 0 && fs3 >= 0) fc[2] = (u64)fs3;
        } else if (act == 7) {
            u64 rf = spin_lock_irqsave(&frame_lock);
            int adm = kkeystore_r3_write_admit_locked((u32)(fc[18] & 0xffffu));
            if (adm) {
                v21_post_exec(fc, 4);
                if (fc[18] >> 16) capstone_blk_clear_r3_inflight_locked(1);
            }
            spin_unlock_irqrestore(&frame_lock, rf);
            fc[19] = (u64)adm;
        } else if (act == 8) {
            u64 tgen = doms[fs].dom_gen + 100ull;
            (void)k4_test(doms, sizeof doms, tbuf, sizeof tbuf, 2 | ((u64)fs << 8), tgen, 6);
            __atomic_store_n(&g_test_force_tlb_fail, 1, __ATOMIC_RELEASE);
            enqueue_reaper(fs, tgen);
            (void)capstone_reaper_step();
        } else if (act == 9) fc[19] = (u64)capstone_try_finish_deferred_files();
        else if (act == 10 || act == 11) {
            if (act == 10) (void)kkeystore_on_dom_cut2(DOM_FILES, doms[fs].dom_gen + 1ull);
            cap_lc_lock();
            v21_post_exec(fc, act == 10 ? 2 : 3);
            cap_lc_unlock();
            if (act == 10) fc[19] = (u64)capstone_try_finish_deferred_files();
        } else if (act == 12) {
            u64 r1 = 99u, r2 = 99u;
            i64 ph = upt_lookup(dom_pt(fs), PG, (i64)U_HEAP, 1);
            if (ph >= 0) {
                (void)k4_test(doms, sizeof doms, pa_ptr((u64)ph), PG, 4, kkeystore_test_cur_gen(), 6);
                i64 rc1 = v21_ks_call(fs, fs, KS_OP_AOSK_RESERVE, U_HEAP + 4080ULL, 24u, &r1);
                kkeystore_test_reset_bitmap_ready();
                i64 rc2 = v21_ks_call(fs, fs, KS_OP_AOSK_RECONCILE, U_HEAP + 4096ULL, 56u, &r2);
                fc[19] = (u64)v21_eval(12, (u64)rc1, r1, (u64)rc2, r2, 0);
            } else fc[19] = 0;
        } else if (act == 13) {
            (void)k4_test(doms, sizeof doms, fake_sec, sizeof fake_sec, 5, 0, 6);
            u32 inact = (kkeystore_test_cur_gen() & 1ULL) ? 1u : 0u;
            kkeystore_r3_on_blk_write(200u, fake_sec);
            kkeystore_r3_on_blk_write(inact, fake_sec);
            kkeystore_r3_on_blk_flush();
            fc[10] = inact;
            fc[19] = (u64)v21_eval(13, (u64)kkeystore_test_r3_tx_write_valid(200u),
                                   (u64)kkeystore_test_r3_tx_write_valid(inact),
                                   (u64)kkeystore_test_r3_disk_slot_valid(inact), 0, 0);
        } else if (act == 14) {
            u32 lba = (u32)(fc[18] & 0xffffu), dk = (u32)(fc[18] >> 16);
            fc[19] = (u64)v21_eval(14, (u64)kkeystore_test_r3_tx_write_valid(lba), dk,
                                   (u64)kkeystore_test_r3_disk_slot_valid(lba), 0, 0);
        }
    }
    fc[14] = kkeystore_r3_inflight_count();
    v21_post_exec(fc, 5);
    v21_emit_fmt(fc, 80);
}
#endif

static void stage1_verify_elf(const u8 *buf, u64 len, const u8 want_cid[32], u32 dom_id, i64 e_base) {
    u8 got_cid[32];
    u64 nload = 0;
    if (!aosb1_merkle_cid(buf, len, got_cid) || !mem_eq(got_cid, want_cid, 32)) boot_err_id(e_base);
    if (dom_elf_plan(buf, len, &nload) != 0 ||
        k4_s1sub((void *)buf, (i64)len, got_cid, 32, 2, (u64)elf_hdr_check(buf, (i64)len), 7) != 1)
        boot_err_id(e_base + 1);
    if (!store_snapshot(dom_id, buf, len)) boot_err_id(e_base + 2);
}

/* ---- Boot Stage 1 verified loader & SMP event loop (Typed Alien-S FSM trampoline) ---- */
_Noreturn void capstone_boot_stage1(void) {
    kcs.b1_boot_ns = clock_ns();
#ifdef CAPSTONE_W1_TESTS
    capstone_read_reg_tag();
#endif
    const struct boot_info_cap *bi = (const struct boot_info_cap *)(uintptr_t)G_BOOT_INFO;
#if defined(CAPSTONE_V21_REQUIRE_TPM) && CAPSTONE_V21_REQUIRE_TPM
    i64 req_tpm = 1;
#else
    i64 req_tpm = 0;
#endif
    i64 bi_rc = k4_s1sub((void *)bi, sizeof *bi, 0, 0, (u64)(i64)-99, (u64)req_tpm, 0);
    if (bi_rc < 0) boot_err_id(bi_rc == -1 ? 1 : 2);
#ifdef CAPSTONE_W1_TESTS
    if ((bi->flags & G_BOOT_INFO_FLAG_TPM) && (bi->test_mode == 201 || bi->test_mode == 202 || bi->test_mode == 206)) {
        u8 dummy_h[32] = {0};
        ktpm_run_w1_test(bi->test_mode, dummy_h, 1);
    }
    u64 vt[13] = {(bi->flags & G_BOOT_INFO_FLAG_TPM) ? (u64)g_v21_reg_id : 0ull};
#endif
    memset(&s1, 0, sizeof s1);
    const u8 *const ak[3] = {CAP_AOST1_ED_PK, CAP_AOST1_KEY_ID, CAP_AOST1_PLAT_KEY_ID};
    for (unsigned i = 0; i < 3; ++i)
        memcpy(s1.aost_k + i * 32, ak[i], 32);
    const u8 *const pd[12] = {bi->kernel_sha256,    CAP_DIGEST_AOSP1,    CAP_DIGEST_AOSBS1,    CAP_DIGEST_AOSD1,
                              CAP_DIGEST_AOSH1,     CAP_DIGEST_AOSN1,    CAP_DIGEST_AOSN1_NEG, CAP_DIGEST_AOSI1,
                              CAP_DIGEST_AOSI1_NEG, CAP_DIGEST_AOSI1_W1, CAP_DIGEST_AOSI1_MC,  CAP_DIGEST_AOSI1_W2};
    for (unsigned i = 0; i < 12; ++i)
        memcpy(s1.pdigs + i * 32, pd[i], 32);
    s1.ba_out[0] = CAP_THR_RELEASE;
    s1.ba_out[1] = CAP_TRUST_EPOCH;
    s1.ba_out[2] = CAP_DEVICE_CLASS;
    s1.ba_out[3] = CAP_TIER;
    s1.ctx[1] = bi->flags;
    s1.ctx[2] = bi->test_mode;
    s1.ctx[3] = (u64)req_tpm;
    s1.ctx[4] = CAP_PQ_STAGE1_ACTIVE;
    u64 loop_t0 = 0, max_run = 30000ull * tsc_khz;
    u32 all_cpus = (1u << ncpu) - 1;
    for (;;) {
        i64 act = kcap4_s1_boot_fsm((u8 *)&kcs, sizeof kcs, (u8 *)&s1, sizeof s1, (u8 *)s1.ctx, sizeof s1.ctx);
        if (act == 99) continue;
        if (act == 1)
            boot_err_id((i64)s1.ctx[6]);
        else if (act == 2) {
            u64 fc[25] = {0};
            fc[22] = 2;
            fc[24] = 40;
            s1.ctx[5] = (u64)k4_misc(FLOOR_MMIO, G_FLOOR_MMIO_SIZE, &kcs, sizeof kcs, fc, sizeof fc);
        } else if (act == 3) {
            if (blk_kernel_read_timeout(s1.ctx[6], s1.ctx[7], 500) != 0) boot_err_id((i64)s1.ctx[9]);
            memcpy(s1.ctx[8] == 0 ? s1.aosc_buf : s1.sec0, pa_ptr(G_DMA_STAGE), s1.ctx[7]);
        } else if (act == 4) {
            s1.ctx[5] = (u64)(cap_aosc_valid(s1.aosc_buf, 128) != 0) |
                        ((u64)(cap_aosc_valid(s1.aosc_buf + 4096, 128) != 0) << 8);
        } else if (act == 18) {
            i64 as = cap_aosc_check(s1.aosc_buf + s1.ctx[6], 128);
            s1.ctx[5] = (u64)(as == 0 ? 0 : as < 0 ? -7 : -8);
        } else if (act == 5) {
            u8 *sp = s1.aosu1_buf + 65544;
            if (s1.ctx[6]) p32(sp, 20, (u32)s1.ctx[6]);
            if (kcap_boot_s1_slot_all(s1.sec0, 512, s1.verify_buf, sizeof s1.verify_buf - 4, s1.aosu1_buf,
                                      sizeof s1.aosu1_buf) != 0 ||
                cap_aosslot1_frame_check(sp, 20, (i64)CAP_SLOT_A_CAP) < 0)
                boot_err_id(10);
        } else if (act == 6) {
            u64 so = s1.ctx[37] >> 32, cl = s1.ctx[37] & 0xffffffffull;
            u8 *dst = s1.ctx[8] == 2 ? (s1.verify_buf + s1.ctx[34]) : (s1.sig_buf + s1.ctx[14] + s1.ctx[34]);
            s1.ctx[5] = (u64)(blk_kernel_read_timeout(s1.ctx[6], s1.ctx[7], 500) == 0);
            if (s1.ctx[5] && cl > 0) memcpy(dst, pa_ptr(G_DMA_STAGE) + so, cl);
        } else if (act == 7) {
            u8 *sp = s1.aosu1_buf + 65544;
            u32 n3 = g32(s1.sig_buf, s1.ctx[12]);
            p32(sp, 16, n3);
            i64 pb = cap_aosslot1_frame_check(sp, 20, (i64)CAP_SLOT_A_CAP);
            if (pb < 0 || n3 != 0) boot_err_id(10);
            s1.ctx[15] = (u64)pb;
            if (cap_sha256(s1.aosu1_buf, (i64)s1.ctx[10], s1.aosu1_hash, 32, cap_scratch, 512) != 0) boot_err_id(13);
#if CAP_PQ_STAGE1_ACTIVE
            g_pq_verify_cycles = g_pq_verify_count = 0;
            if ((((u64)(uintptr_t)cap_pq_scratch) & 4095ull) != 0ull ||
                (u64)(uintptr_t)cap_pq_scratch + sizeof cap_pq_scratch > G_POOL)
                boot_err_id(17);
#endif
        } else if (act == 8) {
            u64 ed = s1.ctx[6] == 1
                         ? (cap_ed25519_verify(s1.s1w + 232, 96, s1.s1w + 48, 40, cap_scratch, sizeof cap_scratch) == 1)
                         : 0,
                pq = 0;
#if CAP_PQ_STAGE1_ACTIVE
            if (ed) {
                u64 t0 = cap_rdtsc_ser();
                i64 prc = cap_mldsa65_verify(CAP_AOST1_ML_PK, CAP_MLDSA65_PK_BYTES, s1.verify_buf, 3353, cap_pq_scratch,
                                             sizeof cap_pq_scratch);
                g_pq_verify_cycles += cap_rdtsc_ser() - t0;
                ++g_pq_verify_count;
                memset(s1.verify_buf, 0, 3353);
                pq = (prc == 0);
            }
#endif
            s1.ctx[5] = ed | (pq << 1);
        } else if (act == 9) {
            if (kkeystore_stage1_verify_sigs(1, s1.ctx[22], CAP_THR_RELEASE, (const u64 *)(s1.s1w + 328),
                                             CAP_PQ_STAGE1_ACTIVE) != 1)
                boot_err_id(g64(s1.s1w, 32) ? 18 : g64(s1.s1w, 40) ? 19 : 20);
            (void)cap_rdtsc_ser;
        } else if (act == 10) {
            if (bi->flags & G_BOOT_INFO_FLAG_TPM) {
#ifdef CAPSTONE_W1_TESTS
                if (bi->test_mode == 2106ull) boot_err_id(53);
#endif
                const char *te = "ERR_TPM_FAULT", *tr = "tpm_init";
                if (ktpm_stage1_init(s1.aosu1_hash, (u32)s1.ctx[20], (u8)CAP_PQ_STAGE1_ACTIVE, &te, &tr) != 0)
                    boot_err(te, tr);
                s1.ba_out[10] = kcs.floor_svn = g_tpm_effective_svn;
                kkeystore_init_root((u32)s1.ctx[20]);
#ifdef CAPSTONE_W1_TESTS
                if (bi->test_mode >= 203ull && bi->test_mode <= 205ull)
                    ktpm_run_w1_test(bi->test_mode, s1.aosu1_hash, (u32)s1.ctx[20]);
                if (bi->test_mode >= 2100ull && bi->test_mode <= 2105ull)
                    kkeystore_run_v21_test(bi->test_mode - 2000ull, (u32)s1.ctx[20]);
                if (g_v21_reg_id == 1)
                    kkeystore_run_v21_genesis_crash_setup((u32)s1.ctx[20]);
                else if (g_v21_reg_id == 2)
                    kkeystore_run_v21_gen1_sb_crash_setup((u32)s1.ctx[20]);
                else if (g_v21_reg_id == 3)
                    kkeystore_run_v21_test(106ull, (u32)s1.ctx[20]);
#endif
            }
        } else if (act == 11) {
            if (s1.ctx[20] < kcs.floor_svn) {
                cap_emit_log(0, s1.ctx[20], kcs.floor_svn, 0, 0, 0, 0);
                boot_err_id(23);
            }
            if (cap_ba_release_admit(s1.ba_out, 144) != 1) boot_err_id(24);
            i64 pm = (i64)s1.ctx[21];
            if (pm == -1 || pm == -2) boot_err_id(pm == -1 ? 25 : 26);
            afs_boot_verify_policy(s1.aosu1_buf + 131, s1.aosu1_buf + 163);
        } else if (act == 12) {
            g_wave3_mode = (int)(s1.ctx[46] & 1);
            g_neg_probe_mode = (int)((s1.ctx[46] >> 1) & 1);
            stage1_verify_elf(s1.verify_buf + s1.ctx[8], s1.ctx[9], s1.aosu1_buf + 91, (u32)s1.ctx[6], (i64)s1.ctx[7]);
        } else if (act == 13) {
            if (cap_sha256(s1.verify_buf + s1.ctx[6] + 4, (i64)s1.ctx[7], s1.bh + 152, 32, cap_scratch, 512) != 0)
                boot_err_id(34);
        } else if (act == 19) {
            stage1_verify_elf(s1.verify_buf + s1.ctx[6] + 4 + s1.ctx[7], g64(s1.bh, 16), s1.bh + 24, (u32)s1.ctx[8],
                              50);
        } else if (act == 14) {
            if (bi->flags & G_BOOT_INFO_FLAG_TPM) kkeystore_stage1_preload_r3();
            if (capstone_blk_reset_sync(500) != 0) boot_err_id(38);
            u64 iop[2] = {3ull, 23};
            if (k4_misc(caps_all, sizeof caps_all, objs, OBJS_LEN, iop, sizeof iop) != 0) panic("capstone obj");
            (void)kcap2_stage1_reset_tables(g_cap32_tbl, sizeof g_cap32_tbl, (u8 *)g_consent_bind,
                                            sizeof g_consent_bind, (u8 *)g_consent_tickets, sizeof g_consent_tickets);
            g_live_egress_epoch = 1;
            g_space_epoch[1] = g_space_epoch[2] = g_space_epoch[3] = 2;
            if (kcs.wave2_mode) {
                if (!capstone_gpu_boot_init()) boot_err_id(39);
                capstone_inp_boot_init();
            }
            if (g_wave3_mode) netbroker_boot_init();
            cap_emit_log(1, kcs.aosu1_svn, kcs.floor_svn, s1.ctx[18], kcs.multi_caller, 0, 0);
#if CAP_PQ_STAGE1_ACTIVE
            cap_emit_log(2, g_pq_verify_cycles, g_pq_verify_count, (bi->flags & G_BOOT_INFO_FLAG_TPM) ? 1ull : 0ull, 0,
                         0, 0);
#endif
#ifdef CAPSTONE_W1_TESTS
            i64 tk = k4_test(0, 0, 0, 0, bi->test_mode, 0, 1);
            if (tk == 3) capstone_run_w3_test(bi->test_mode);
            if (tk == 2) capstone_run_w2_test(bi->test_mode);
            if (tk == 4) g_test_afs_picker_bump = 1;
            if (tk == 5) capstone_run_afs_test(bi->test_mode);
            if (tk == 1) capstone_run_w1_test(bi->test_mode);
#else
            if ((bi->test_mode >= 132 && bi->test_mode <= 299) || bi->test_mode >= 2100) boot_err_id(40);
#endif
        } else if (act == 15) {
            kcs.b1_stage1_done_ns = clock_ns();
            i64 ih = spawn_from_snapshot(DOM_INIT, -1);
            if (ih < 0) boot_err_id(41);
            kcs.init_slot = (i64)((u64)ih >> 52);
            p64(st, ST_STOP, 0);
            if (ncpu > 1) sched_start_aps(all_cpus & ~1u, lapic_khz);
            (void)kc3_kern_lapic_op(LAPIC, LAPIC_LEN, (u8 *)percpu, sizeof percpu, 2, (i64)lapic_khz);
            loop_t0 = rdtsc();
            __asm__ volatile("cli" ::: "memory");
            (void)ipi_send(LAPIC, LAPIC_LEN, 0, 0x4000 | VEC_KICK);
        } else if (act == 16) {
            while (capstone_reaper_step() || (g_wave3_mode && netbroker_step())) {
            }
#ifdef CAPSTONE_W1_TESTS
            if (vt[0] >= 4 && vt[0] <= 6) v21_loop_hook(vt);
#endif
            if (__atomic_load_n(&kcs.init_done, __ATOMIC_ACQUIRE)) continue;
            if (rdtsc() - loop_t0 > max_run) {
                print("CAPSTONE_TIMEOUT\n");
                kcs.init_exit_code = 1;
                __atomic_store_n(&kcs.init_done, 1, __ATOMIC_RELEASE);
                continue;
            }
            __asm__ volatile("sti; hlt; cli" ::: "memory");
        } else if (act == 17) {
#ifdef CAPSTONE_W1_TESTS
            if (vt[0] >= 4 && vt[0] <= 6) v21_run_post_tests(vt);
#endif
            __atomic_store_n((u64 *)(st + ST_STOP), 1, __ATOMIC_RELEASE);
            if (ncpu > 1) (void)sched_stop_aps(all_cpus & ~1u);
            while (capstone_reaper_step()) {
            }
            if (kcs.init_exit_code != 0) cap_emit_log(3, (u64)kcs.init_exit_code, 0, 0, 0, 0, 0);
#ifdef CAPSTONE_W1_TESTS
            if (bi->test_mode == 207) {
                u64 p207[3] = {7, g_test_afs_picker_reqs, g_test_afs_picker_bump == 2 ? 1u : 0u};
                v21_emit_fmt(p207, sizeof p207);
            }
#endif
            cap_emit_log(4, g_max_vcpu_tsc_skew_us, g_max_vcpu_tsc_rtt_us,
                         __atomic_load_n(&kcs.b1_logged, __ATOMIC_ACQUIRE), (u64)kcs.b1_s1_us, (u64)kcs.b1_sp_us,
                         (u64)kcs.b1_ff_us);
            poweroff(kcs.init_exit_code != 0);
        }
    }
}
