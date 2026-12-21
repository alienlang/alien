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
_Static_assert(sizeof(struct kcap_state) == 264 && offsetof(struct kcap_state, health_state) == 0 &&
                   offsetof(struct kcap_state, health_dirty) == 8 &&
                   offsetof(struct kcap_state, svc_inval_epoch) == 16 &&
                   offsetof(struct kcap_state, aosu1_svn) == 32 && offsetof(struct kcap_state, floor_svn) == 40 &&
                   offsetof(struct kcap_state, multi_caller) == 48 && offsetof(struct kcap_state, wave2_mode) == 56 &&
                   offsetof(struct kcap_state, last_pic_exit_status) == 64 &&
                   offsetof(struct kcap_state, init_done) == 72 && offsetof(struct kcap_state, init_exit_code) == 80 &&
                   offsetof(struct kcap_state, deferred_files_slot) == 96 &&
                   offsetof(struct kcap_state, deferred_files_requeue_gen) == 104 &&
                   offsetof(struct kcap_state, b1_boot_ns) == 112 &&
                   offsetof(struct kcap_state, b1_spawn_done_ns) == 128 &&
                   offsetof(struct kcap_state, b1_seen_client) == 136 &&
                   offsetof(struct kcap_state, b1_logged) == 144 && offsetof(struct kcap_state, ev_m_gen) == 184 &&
                   offsetof(struct kcap_state, reaper_head) == 192 && offsetof(struct kcap_state, reaper_tail) == 200 &&
                   offsetof(struct kcap_state, blk_inflight_r3_write) == 208 &&
                   offsetof(struct kcap_state, blk_inflight_r3_flush) == 232 &&
                   offsetof(struct kcap_state, blk_probe_st) == 240,
               "kcap_state ABI mismatch with capstone_kcap3_leaves.aln / capstone_kcap_test_leaves.aln");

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
void afs_test_cut1_pause_wait(void) {
    if (!__atomic_load_n(&g_test_afs_cut1_pause, __ATOMIC_ACQUIRE)) return;
    __atomic_add_fetch(&g_test_afs_cut1_entered, 1, __ATOMIC_SEQ_CST);
    int slot = __atomic_exchange_n(&g_test_afs_cut1_slot, -1, __ATOMIC_SEQ_CST);
    if (slot >= 0) {
        u64 srf = spin_lock_irqsave(&sched_lock);
        (void)kcap_test_leaf_ctx_pf_setup(st, ST_LEN, slot);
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
    g_v21_reg_id = kcap_test_leaf_reg_tag_id(tag, sizeof tag);
}
#else
static inline void cap_lc_lock(void) { spin_lock(&lifecycle_lock); }
static inline void cap_lc_unlock(void) { spin_unlock(&lifecycle_lock); }
#endif

static u8 cap_verify_buf[CAP_MAX_ELF_BYTES + 4100];
static u8 cap_aosu1_buf[65608];
static u8 cap_sig_buf[55296];
static u8 cap_scratch[8192];
static u8 cap_aosc_buf[8192];
#if CAP_PQ_STAGE1_ACTIVE
static u8 cap_pq_msg_and_sig[4 + 40 + 3309];
static u64 g_pq_verify_cycles, g_pq_verify_count;
#endif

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
    i64 n = kcap2_fmt_log(buf, sizeof buf);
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
    i64 n = kcap3_fmt_boot_err(buf, sizeof buf, eid);
    if (n > 0) uart_write((const char *)buf, (size_t)n);
    poweroff(1);
}
int cap_mem_eq(const u8 *a, const u8 *b, u64 n) {
    return kcap_leaf_ct_mem_eq(a, (i64)n, b, (i64)n, (i64)n) == 1;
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
    i64 seq = tlb_shoot(mbox, MBOX_LEN, LAPIC, LAPIC_LEN, (i64)mask, (i64)va);
    i64 tw = -1;
    if (seq >= 0) {
        u64 deadline = clock_ns() + CAP_SHOOT_TIMEOUT_NS;
        do { tw = tlb_wait(mbox, MBOX_LEN, (i64)mask, seq, 200000); } while (tw < 0 && clock_ns() < deadline);
    }
    spin_unlock(&shoot_lock);
    if (!(rfl & 0x200ull)) __asm__ volatile("cli" ::: "memory");
    return tw;
}

#include "kcapstone_afs.inc"

void cap_merge_prov_locked(unsigned slot, u32 hwm, u32 fhwm, u32 sinks) {
    if (slot >= ST_ND) return;
    if (afs_writer_frozen_locked((int)slot, &doms[slot], hwm, fhwm, sinks & 63u)) g_afs_resv.prov_broken = 1;
    (void)kcap_leaf_prov_merge((u8 *)doms, sizeof doms, (i64)slot, (i64)(hwm | ((u64)fhwm << 32)), (i64)sinks);
}
void cap_merge_ticket_pending_prov_locked(unsigned slot, const struct reply_ticket *t) {
    if (!t || slot >= ST_ND) return;
    u64 pv[6];
    i64 m = kcap2_ticket_pending_prov((const u8 *)t, sizeof *t, (u8 *)pv, sizeof pv);
    if (m & 1) cap_merge_prov_locked(slot, (u32)pv[0], (u32)pv[1], (u32)pv[2]);
    if (m & 2) cap_merge_prov_locked(slot, (u32)pv[3], (u32)pv[4], (u32)pv[5]);
}

_Static_assert(sizeof(struct cap_snapshot) == 536 && offsetof(struct cap_snapshot, dom_id) == 4 &&
                   CAP_MAX_SNAPS == 8u && sizeof(struct cap_svc_desc) == 40 &&
                   offsetof(struct cap_svc_desc, deps) == 12 &&
                   DOM_FILES == 3u && DOM_ALIEN_PIC == 6u && DOM_DISPLAY == 14u && DOM_BLK_DRV == 40u,
               "cap_snapshot/cap_svc_desc/DOM_* ABI mismatch");
static i64 snap_op(u8 *a, i64 alen, u8 *b, i64 blen, u64 op, u64 x, u64 y, u64 z) {
    u64 m[4] = {op, x, y, z};
    return kcap3_snap_all(a, alen, b, blen, (const u8 *)m, sizeof m);
}
static struct cap_snapshot *find_snap(u32 dom_id) {
    i64 i = snap_op((u8 *)g_snaps, sizeof g_snaps, 0, 0, 0, dom_id, 0, 0);
    return i >= 0 ? &g_snaps[i] : 0;
}
static int blk_read_slot_bytes(u64 rel_off, u64 len, u8 *dst) {
    if (len == 0) return 1;
    u64 plan[3];
    if (kcap_leaf_slot_read_step((i64)rel_off, (i64)len, -1, (u8 *)plan, sizeof plan) != 1) return 0;
    u64 cur = plan[0], hi = plan[1], pos = 0;
    while (cur < hi) {
        u64 take = (u64)kcap_leaf_slot_read_step((i64)rel_off, (i64)len, (i64)cur, (u8 *)plan, sizeof plan);
        if (blk_kernel_read_timeout(CAP_SLOT_A_SECTOR + cur, take * 512ull, 500) != 0) return 0;
        if (plan[2] > 0) {
            memcpy(dst + pos, pa_ptr(G_DMA_STAGE) + plan[1], plan[2]);
            pos += plan[2];
        }
        cur += take;
    }
    return pos == len;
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
static int store_snapshot(u32 dom_id, const u8 *img, u64 len) {
    i64 idx = snap_op((u8 *)g_snaps, sizeof g_snaps, 0, 0, 1, 0, 0, 0);
    if (idx < 0) return 0;
    struct cap_snapshot *sn = &g_snaps[idx];
    i64 nf = snap_op((u8 *)sn, sizeof *sn, 0, 0, 2, len, 0, 0);
    if (nf <= 0) return 0;
    for (u64 i = 0; i < (u64)nf; ++i) {
        u64 pa = frame_alloc_raw(SNAP_OWNER), take = (u64)snap_op((u8 *)sn, sizeof *sn, 0, 0, 4, len, i, 0);
        if (!pa) return 0;
        memcpy(pa_ptr(pa), img + i * PG, take);
        if (take < PG) memset(pa_ptr(pa) + take, 0, PG - take);
        sn->frames[i] = pa;
    }
    return snap_op((u8 *)sn, sizeof *sn, 0, 0, 3, dom_id, len, (u64)nf) == 1;
}

/* ---- Readiness, memory reclamation & certified domain spawn ---- */
static u64 cap_mode_bits(int tpm_on) {
    return (kcs.multi_caller ? 1ull : 0ull) | (kcs.wave2_mode ? 2ull : 0ull) | (g_wave3_mode ? 4ull : 0ull) |
           (g_neg_probe_mode ? 8ull : 0ull) | (tpm_on ? 16ull : 0ull);
}
static int transitive_deps_ready(u32 dom_id) {
    return kcap_leaf_svc_dep((u8 *)doms, sizeof doms, (const u8 *)CAP_SVC_TABLE, sizeof CAP_SVC_TABLE, dom_id, (i64)cap_live_mask()) == 1;
}
static void invalidate_dependents_bfs(u32 dying_dom_id) {
    (void)kcap_leaf_svc_dep((u8 *)doms, sizeof doms, (const u8 *)CAP_SVC_TABLE, sizeof CAP_SVC_TABLE, dying_dom_id, -1);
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
    struct dom *m = &doms[d];
    u64 rf = spin_lock_irqsave(&frame_lock);
    u64 tables[4] = {m->pml4, m->pdpt, m->pd, m->pt};
    m->pml4 = m->pdpt = m->pd = m->pt = m->cr3 = 0;
    __atomic_store_n(&m->loaded_cpu_mask, 0, __ATOMIC_RELEASE);
    spin_unlock_irqrestore(&frame_lock, rf);
    for (u64 batch[65] = {0}; tables[3] && batch[0] < 512;) {
        batch[1] = d + 1u;
        batch[2] = KERNEL_RECLAIM;
        rf = spin_lock_irqsave(&frame_lock);
        i64 np = kcore_leaf_pt_detach_pool(pa_ptr(tables[3]), PG, frame_owner, sizeof frame_owner, (u8 *)batch, sizeof batch);
        if (np > 0) __atomic_store_n(&m->pages, m->pages >= (u64)np ? m->pages - (u64)np : 0, __ATOMIC_RELAXED);
        spin_unlock_irqrestore(&frame_lock, rf);
        cap_scrub_free_batch(batch + 1, np, 0);
    }
    i64 wn = (i64)((d + 1u) | ((u32)KERNEL_RECLAIM << 8));
    cap_reap_owner_pool(frame_owner, sizeof frame_owner, G_POOL, wn, 0);
    if (dma_reset_acked && !capstone_dma_quarantined()) cap_reap_owner_pool(dma_owner, sizeof dma_owner, G_DMA_USER, wn, 1);
    cap_scrub_free_batch(tables, 4, 0);
}
static i64 dom_elf_map_snapshot(unsigned d, const struct cap_snapshot *sn) {
    if (sn->nframes == 0 || sn->len < 64) return AOS_EINVAL;
    const u8 *hdr = (const u8 *)pa_ptr(sn->frames[0]);
    u64 it[8] = {0, 0, 0, 0, 0, 0, 0, (u64)-1};
    i64 ph = kcap3_snap_map_iter(hdr, PG, (u8 *)it, sizeof it) ? elf_hdr_check(hdr, (i64)PG) : -1;
    if (ph <= 0) {
        for (u64 i = 0; i < sn->nframes; ++i)
            memcpy(cap_verify_buf + i * PG, pa_ptr(sn->frames[i]), (u64)snap_op(0, 0, 0, 0, 4, sn->len, i, 0));
        return dom_elf_map(d, cap_verify_buf, sn->len);
    }
    it[7] = (u64)ph;
    while (kcap3_snap_map_iter(hdr, PG, (u8 *)it, sizeof it) == 1) {
        u64 pg = it[1] - PG, fl = it[2], lo = it[3], hi = it[4], fo = it[5], va = it[6];
        u64 pa = (hi > lo) ? frame_alloc_raw((u8)(d + 1)) : frame_alloc((u8)(d + 1));
        if (!pa) return -13;
        if (hi > lo) {
            u64 cp[6] = {lo - pg, hi - lo, fo + (lo - va), lo - pg};
            for (i64 fi; (fi = kcap3_snap_chunk_next((u8 *)cp, sizeof cp)) >= 0;)
                (void)snap_op(pa_ptr(sn->frames[fi]), PG, pa_ptr(pa), PG, 5, cp[3], cp[4], cp[5]);
        }
        if (upt_map(dom_pt(d), PG, (i64)pg, (i64)pa, (i64)fl) != 0) {
            frame_free(pa);
            return -2;
        }
        __atomic_add_fetch(&doms[d].pages, 1, __ATOMIC_RELAXED);
    }
    return 0;
}

static void kick_idle_cpus(void) {
    unsigned me = cpu_id();
    for (unsigned c = 0; c < ncpu; ++c)
        if (c != me && (i64)g64(st, ST_CPU(c) + P_CUR) < 0) kick_cpu(c);
}

static void cap_release_spawn_slot(unsigned slot) {
    as_destroy_capstone(slot, 0);
    u64 rf = spin_lock_irqsave(&sched_lock);
    doms[slot].used = 0;
    spin_unlock_irqrestore(&sched_lock, rf);
}

static i64 spawn_from_snapshot(u32 dom_id, int parent_slot) {
    struct cap_snapshot *sn = find_snap(dom_id);
    if (!sn) return AOS_EINVAL;
    _Static_assert(sizeof(struct cap_c5_policy_row) == 12 &&
                       offsetof(struct cap_c5_policy_row, has_netbroker_primary) == 6,
                   "cap_c5_policy_row ABI mismatch");
    const struct boot_info_cap *bi_sp = (const struct boot_info_cap *)(uintptr_t)G_BOOT_INFO;
    u64 sp[6] = {dom_id, cap_mode_bits((bi_sp->flags & G_BOOT_INFO_FLAG_TPM) != 0),
                 (u64)g_wave3_mode, (u64)g_neg_probe_mode};
    if (kcap2_spawn_plan_all((const u8 *)CAP_SVC_TABLE, sizeof CAP_SVC_TABLE,
                             (const u8 *)CAP_POLICY_C5_SUMMARY, sizeof CAP_POLICY_C5_SUMMARY, (u8 *)sp, sizeof sp) != 0)
        return AOS_EPERM;
    if (find_live_slot_by_dom_id(dom_id) >= 0) return AOS_EBUSY;
    if (dom_id == DOM_FILES) {
        if (__atomic_load_n(&kcs.deferred_files_slot, __ATOMIC_ACQUIRE) >= 0) return AOS_EBUSY;
        u64 rf_chk = spin_lock_irqsave(&sched_lock);
        i64 dy = kcore_leaf_dom_table_op((u8 *)doms, sizeof doms, st, ST_LEN, 4, 0);
        spin_unlock_irqrestore(&sched_lock, rf_chk);
        if (dy) return AOS_EBUSY;
    }
    if (dom_id != DOM_INIT && !transitive_deps_ready(dom_id)) return AOS_ESTALE;
    u64 rf = spin_lock_irqsave(&sched_lock);
    int slot = (int)kcore_leaf_dom_table_op((u8 *)doms, sizeof doms, st, ST_LEN, 1, dom_id);
    spin_unlock_irqrestore(&sched_lock, rf);
    if (slot < 0) return AOS_ENOMEM;
    i64 rc = (dom_as_create((unsigned)slot) && dom_elf_map_snapshot((unsigned)slot, sn) == 0) ? 0 : AOS_ENOMEM;
    for (u64 va = U_STACK_LO; rc == 0 && va < U_STACK_TOP; va += PG)
        if (dom_map_fresh((unsigned)slot, va, 1) != 0) rc = AOS_ENOMEM;
    if (rc != 0) {
        cap_release_spawn_slot((unsigned)slot);
        return rc;
    }
    u64 new_gen = __atomic_add_fetch(&kcs.next_dom_gen, 1, __ATOMIC_SEQ_CST);
    u64 imeta[8] = {(u64)slot, (u64)(i64)parent_slot, dom_id, sp[1], kcs.aosu1_svn, sp[2], sp[3], new_gen};
    (void)kcap_leaf_dom_init_spawn((u8 *)doms, sizeof doms, (const u8 *)pa_ptr(sn->frames[0]), PG, (const u8 *)imeta, sizeof imeta);
    fpu_scrub((unsigned)slot);
    u64 prf = spin_lock_irqsave(&permit_lock);
    if ((sp[0] & (1u << CAP_KEYSTORE)) && dom_id == DOM_INIT) kkeystore_bind_init_gen(new_gen);
    u64 mops[23][3] = {{0}, {(u64)slot, dom_id, sp[0]}, {(u64)(i64)parent_slot, sp[4], sp[5]}};
    i64 nm = kcap_leaf_spawn_mint_plan((const u8 *)doms, sizeof doms, st, ST_LEN, (u8 *)&mops[1], sizeof mops - 24);
    mops[0][0] = ((u64)slot << 4) | ((u64)nm << 8);
    if (kcap3_spawn_caps_op(caps_all, sizeof caps_all, objs, OBJS_LEN, (const u8 *)mops, sizeof mops) != 0)
        panic("capstone dom obj");
    spin_unlock_irqrestore(&permit_lock, prf);
    if (dom_id == DOM_NIC_DRV) {
        u64 frf = spin_lock_irqsave(&frame_lock);
        netbroker_nic_set_owner_locked(new_gen);
        spin_unlock_irqrestore(&frame_lock, frf);
    }
#ifdef CAPSTONE_W1_TESTS
    int tks = g_test_spawn_cut1_kill_slot;
    g_test_spawn_cut1_kill_slot = -1;
    i64 tpst = 0;
#endif
    rf = spin_lock_irqsave(&sched_lock);
#ifdef CAPSTONE_W1_TESTS
    if (tks >= 0) tpst = kcap_test_leaf_spawn_cut1((const u8 *)doms, sizeof doms, st, ST_LEN, tks, 0);
#endif
    if (dom_id != DOM_INIT && !transitive_deps_ready(dom_id)) {
#ifdef CAPSTONE_W1_TESTS
        if (tks >= 0) {
            if (kcap_test_leaf_spawn_cut1((const u8 *)doms, sizeof doms, st, ST_LEN, tks,
                                          1 | (tpst << 8) | ((i64)slot << 16)))
                g_test_spawn_saw_dying_before_inval = 1;
            cut1_end_locked((unsigned)tks, END_FAULT, -1);
        }
#endif
        spin_unlock_irqrestore(&sched_lock, rf);
        prf = spin_lock_irqsave(&permit_lock);
        u64 ac = 1ull | ((u64)slot << 4) | ((u64)(parent_slot >= 0 ? (unsigned)parent_slot : 255u) << 8) | ((u64)dom_id << 16);
        (void)kcap3_spawn_caps_op(caps_all, sizeof caps_all, objs, OBJS_LEN, (const u8 *)&ac, sizeof ac);
        spin_unlock_irqrestore(&permit_lock, prf);
        cap_release_spawn_slot((unsigned)slot);
        return AOS_ESTALE;
    }
#ifdef CAPSTONE_W1_TESTS
    u32 pub_state = g_test_spawn_parked ? DS_BLOCKED : DS_RUNNABLE;
#else
    u32 pub_state = DS_RUNNABLE;
#endif
    (void)kcore_leaf_dom_publish_st(st, ST_LEN, slot, (i64)(((1u << ncpu) - 1u) | ((u64)pub_state << 32)),
                                    (i64)doms[slot].cr3);
    dom_ctx_reset((unsigned)slot);
    spin_unlock_irqrestore(&sched_lock, rf);
    kick_idle_cpus();
    return (i64)(((u64)slot << 52) | (new_gen & ((1ull << 52) - 1)));
}

/* ---- ReplyTicket TTL, wakes & timer tick ---- */
u64 cap_ticket_ttl_ns(u32 dst_dom_id, u16 opcode) { return (u64)kcap_leaf_ticket_ttl_ns(dst_dom_id, opcode); }
static void cap_wake_slot_op(unsigned s, unsigned op) {
    if (s >= ST_ND) return;
    u64 srf = spin_lock_irqsave(&sched_lock);
    if (kcap2_slot_state_op((u8 *)doms, sizeof doms, st, ST_LEN, (i64)(s | (op << 8)))) {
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
    u64 now = clock_ns(), rf = spin_lock_irqsave(&frame_lock);
    u8 scan[72];
    p64(scan, 0, now);
    i64 n_exp = kcap_leaf_timer_scan_tickets((u8 *)g_tickets, sizeof g_tickets, (u8 *)g_ticket_slot_ep,
                                             sizeof g_ticket_slot_ep, scan, sizeof scan);
    if (g64(scan, 0) != 0) g_afs_frontier_poison = 1;
    if (n_exp > 0) {
        for (i64 k = 0; k < n_exp; ++k) afs_ticket_expired_framelocked(&g_tickets[scan[8 + k]]);
        p64(scan, 0, (u64)n_exp | (cap_live_mask() << 16));
        cap_wake_mask((u64)kcap2_reaper_timer_op((u8 *)g_tickets, sizeof g_tickets, (const u8 *)doms,
                                                 sizeof doms, scan, sizeof scan), 3u);
    }
    spin_unlock_irqrestore(&frame_lock, rf);
    if (g_wave3_mode) netbroker_timer_tick(now);
    cap_wake_mask((u64)kcap3_inp_recv_op((u8 *)doms, sizeof doms, -1, (i64)now), 4u);
}

/* ---- Two-Cut SMP Quiescence Reaper ---- */
_Static_assert(sizeof(struct reaper_item) == 16 && offsetof(struct reaper_item, dom_gen) == 8 && CAP_REAPER_Q_CAP == 32u &&
                   ST_STOP == 6144u,
               "reaper_item / ST_STOP ABI mismatch");
static void enqueue_reaper(unsigned slot, u64 dom_gen) {
    u64 rf = spin_lock_irqsave(&g_reaper_lock);
    i64 rc = kcap3_reaper_q((u8 *)&kcs, sizeof kcs, (u8 *)g_reaper_q, sizeof g_reaper_q,
                            (i64)(0u | (slot << 8)), (i64)dom_gen);
    spin_unlock_irqrestore(&g_reaper_lock, rf);
    if (rc != 0) panic("capstone reaper queue overflow");
    kick_cpu(0);
}
static void cut1_end_locked(unsigned d, int why, int code) {
    u32 ds = (d < ST_ND) ? *(const u32 *)(st + d * 256u) : 0u;
    if (d < ST_ND && doms[d].used && doms[d].dom_id == DOM_ALIEN_PIC && ds != 0u && ds != 5u && ds != 6u)
        __atomic_store_n(&kcs.last_pic_exit_status, why == END_EXIT ? 1u : 2u, __ATOMIC_RELEASE);
    if (!kcap_leaf_cut1_begin((u8 *)doms, sizeof doms, st, ST_LEN, (i64)d,
                              (i64)((u64)(u32)why | ((u64)(u32)code << 32))))
        return;
    __atomic_thread_fence(__ATOMIC_SEQ_CST);
    u64 cm[4] = {d, (u64)(u32)why, (u64)(u32)code, (u64)kcs.init_slot};
    (void)kcap2_cut1_classify((const u8 *)doms, sizeof doms, (const u8 *)CAP_SVC_TABLE, sizeof CAP_SVC_TABLE,
                              (u8 *)cm, sizeof cm);
    u32 did = (u32)cm[0], fl = (u32)cm[1];
    if (((const struct boot_info_cap *)(uintptr_t)G_BOOT_INFO)->flags & G_BOOT_INFO_FLAG_TPM)
        kkeystore_on_dom_cut1(did, doms[d].dom_gen);
    invalidate_dependents_bfs(did);
    afs_cut1_halt(d, did);
    i64 stop_init = kcap3_cut1_post((u8 *)&kcs, sizeof kcs, st, ST_LEN,
                                    (i64)(fl | ((u64)(i64)(int)cm[2] << 8)), (i64)cm[3]);
    enqueue_reaper(d, doms[d].dom_gen);
    if (fl & 2u) cap_emit_log(5, did, (u64)why, (u64)code, 0, 0, 0);
    if (stop_init)
        for (unsigned k = 0; k < ncpu; ++k) kick_cpu(k);
}
void capstone_cut1_fault(u64 *f, unsigned c, u64 vec) {
#ifdef CAPSTONE_W1_TESTS
    u64 pf_ns = (u64)kcap_test_leaf_cal_pf_ns((i64)cap_rdtsc_ser(), (c < MAX_CPUS) ? g_ap_tsc_offset_cyc[c] : 0,
                                              (i64)boot_tsc, (i64)tsc_khz);
#endif
    u64 rf = spin_lock_irqsave(&sched_lock);
    i64 d = (i64)g64(st, ST_CPU(c) + P_CUR);
    if (d >= 0) {
        u64 cr2 = 0;
        __asm__ volatile("mov %%cr2, %0" : "=r"(cr2));
        u64 fm[4] = {(u64)d | (1ull << 63), vec, cr2, f[F_RIP]};
        (void)kc2_dom_fault_record((u8 *)doms, sizeof doms, dom_pt((unsigned)d), PG, (const u8 *)fm, sizeof fm);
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
    u32 mask = (u32)kcap_leaf_slot_on_cpu_mask(st, ST_LEN, (const u8 *)percpu, sizeof percpu, slot, (i64)dying_cr3) & ((1u << ncpu) - 1u);
    if (kick)
        for (unsigned c = 0; c < ncpu; ++c)
            if (mask & (1u << c)) kick_cpu(c);
    return mask;
}
static void cap_free_slot_schedlocked(unsigned slot) {
    u64 srf = spin_lock_irqsave(&sched_lock);
    (void)kcap2_slot_state_op((u8 *)doms, sizeof doms, st, ST_LEN, (i64)slot);
    __atomic_thread_fence(__ATOMIC_SEQ_CST);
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
           __atomic_load_n(&doms[slot].active_syscalls, __ATOMIC_SEQ_CST) == 0 &&
           __atomic_load_n(&doms[slot].ipc_in_flight, __ATOMIC_SEQ_CST) == 0;
}
static i64 def_files_lclocked(i64 op, u64 *rgen_out) {
    cap_lc_lock();
    i64 r = kcap3_def_files_op((u8 *)&kcs, sizeof kcs, (u8 *)doms, sizeof doms, op);
    if (rgen_out) *rgen_out = __atomic_load_n(&kcs.deferred_files_requeue_gen, __ATOMIC_ACQUIRE);
    if ((op & 15) == 1 && r >= 0) enqueue_reaper((unsigned)(((u64)op >> 8) & 255u), (u64)r);
    if ((op & 15) == 2 && r >= 0) cap_free_slot_schedlocked((unsigned)r);
    cap_lc_unlock();
    return r;
}
static int capstone_try_finish_deferred_files(void) {
    u64 rgen = 0;
    i64 df = def_files_lclocked(0, &rgen);
    if (df >= 0) {
        if (!cap_slot_is_quiescent((unsigned)df, doms[(unsigned)df].cr3, 1)) return 0;
        return def_files_lclocked((i64)(1ull | ((u64)df << 8) | (rgen << 16)), 0) >= 0 ? 2 : 0;
    }
    int ks_did = kkeystore_reap_step();
    if (ks_did == 2) (void)def_files_lclocked(2, 0);
    return ks_did;
}
static void reaper_expire_callee_framelocked(u32 dying_id, u64 dying_gen) {
    u64 meta[3] = {dying_id, dying_gen, cap_live_mask()};
    cap_wake_mask((u64)kcap2_reaper_timer_op((u8 *)g_tickets, sizeof g_tickets, (const u8 *)doms,
                                             sizeof doms, (const u8 *)meta, sizeof meta), 3u);
}
static int cap_reaper_reset_blk(int force_quar, u32 dying_id, u64 dying_gen) {
    int reset_ok = (capstone_blk_reset_sync(500) == 0);
    u64 rf = spin_lock_irqsave(&frame_lock);
    if (reset_ok) capstone_blk_clear_r3_inflight_locked(1);
    if (force_quar || !reset_ok) capstone_blk_quarantine_latch_locked();
    if (force_quar) reaper_expire_callee_framelocked(dying_id, dying_gen);
    spin_unlock_irqrestore(&frame_lock, rf);
    return reset_ok;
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
    int ks_did = capstone_try_finish_deferred_files();
    u64 qrf = spin_lock_irqsave(&g_reaper_lock);
    i64 qidx = kcap3_reaper_q((u8 *)&kcs, sizeof kcs, (u8 *)g_reaper_q, sizeof g_reaper_q, 1, 0);
    if (qidx < 0) {
        spin_unlock_irqrestore(&g_reaper_lock, qrf);
        return (ks_did == 2) ? 1 : 0;
    }
    unsigned slot = g_reaper_q[qidx].slot;
    u64 dying_gen = g_reaper_q[qidx].dom_gen;
    spin_unlock_irqrestore(&g_reaper_lock, qrf);
    u32 dying_id = doms[slot].dom_id;

    u64 rf = spin_lock_irqsave(&frame_lock);
    u64 rt_hdr[8] = {slot, dying_id, dying_gen};
    i64 nrt = kcap2_reaper_step1_tickets((u8 *)doms, sizeof doms, (const u8 *)g_tickets, sizeof g_tickets, (u8 *)rt_hdr, 64);
    for (i64 k = 0; k < nrt; ++k) {
        unsigned i = ((const u8 *)rt_hdr)[k];
        if (afs_reap_ticket_framelocked(&g_tickets[i], dying_id)) continue;
        g_tickets[i].state = TICKET_FREE;
        g_ticket_slot_ep[i]++;
    }
    if (dying_id == DOM_BLK_DRV) {
        afs_blk_reset_framelocked(dying_gen);
        capstone_blk_close_locked(dying_gen);
    }
    if (dying_id == DOM_NIC_DRV) netbroker_nic_close_locked(dying_gen);
    spin_unlock_irqrestore(&frame_lock, rf);

    int tlb_failed = 0, quiesced = reaper_wait_quiesce(slot, &tlb_failed);
    u64 bf = ((const struct boot_info_cap *)(uintptr_t)G_BOOT_INFO)->flags;
    i64 pf = kcap3_reaper_pf((u8 *)doms, sizeof doms, (i64)slot, (i64)(bf | ((u64)(quiesced ? 1u : 0u) << 32)));
    if (!(pf & 64)) {
        if (pf & 16) {
            u64 qf = spin_lock_irqsave(&frame_lock), qp = spin_lock_irqsave(&permit_lock);
            cap_afs_fence_death_locked(slot, dying_id, dying_gen);
            spin_unlock_irqrestore(&permit_lock, qp);
            spin_unlock_irqrestore(&frame_lock, qf);
        }
        if (pf & 4) {
            if (pf & 32) (void)kkeystore_on_dom_cut2(DOM_FILES, dying_gen);
            rf = spin_lock_irqsave(&frame_lock);
            reaper_expire_callee_framelocked(dying_id, dying_gen);
            spin_unlock_irqrestore(&frame_lock, rf);
            if (!tlb_failed) (void)def_files_lclocked(3 | ((i64)slot << 8), 0);
        }
        if (pf & 2) netbroker_nic_cut2_post(slot, dying_gen, 0);
        if (pf & 1) (void)cap_reaper_reset_blk(1, dying_id, dying_gen);
        return 1;
    }

    cap_lc_lock();
    fpu_scrub(slot);
    u64 s2rf = spin_lock_irqsave(&frame_lock), prf = spin_lock_irqsave(&permit_lock);
    invalidate_dependents_bfs(dying_id);
    u64 c2op = 2ull | ((u64)slot << 4) | ((u64)(pf & 255) << 8);
    (void)kcap3_spawn_caps_op(caps_all, sizeof caps_all, objs, OBJS_LEN, (const u8 *)&c2op, sizeof c2op);
    if (pf & 8) kcs.ev_m_gen++;
    u64 rm = (u64)kcap_leaf_reaper_revoke_consent((u8 *)g_consent_tickets, sizeof g_consent_tickets,
                                                  (u8 *)g_consent_bind, sizeof g_consent_bind, dying_id, (i64)dying_gen);
    if (rm) (void)kcap3_cap32_revoke_mask(g_cap32_tbl, CAP32_LEN, (u8 *)g_consent_bind, sizeof g_consent_bind, (i64)rm, 1);
    cap_afs_fence_death_locked(slot, dying_id, dying_gen);
    spin_unlock_irqrestore(&permit_lock, prf);
    spin_unlock_irqrestore(&frame_lock, s2rf);

    int dma_acked = (pf & 1) ? (capstone_blk_clear_owner(slot), cap_reaper_reset_blk(0, dying_id, dying_gen)) : 0;
    if (pf & 2) netbroker_nic_cut2_post(slot, dying_gen, 1);
    capstone_inp_clear_waiter(slot);
    if (pf & 8) (void)capstone_gpu_emergency_takeover(500);
    int ks_done = (pf & 32) ? kkeystore_on_dom_cut2(dying_id, dying_gen) : 1;
    rf = spin_lock_irqsave(&frame_lock);
    reaper_expire_callee_framelocked(dying_id, dying_gen);
    u8 ret_buf[528];
    u64 rh[3] = {slot, dying_id, dying_gen};
    for (i64 rr; memcpy(ret_buf, rh, sizeof rh),
                 (rr = kcap2_reaper_retire_pack((u8 *)doms, sizeof doms, frame_owner, sizeof frame_owner, ret_buf, sizeof ret_buf)),
                 (rr & 0xffff) > 0;) {
        i64 nr = rr & 0xffff, np = rr >> 16;
        for (i64 i = 0; i < nr; ++i) afs_unread_request_retired_framelocked(dying_id, dying_gen, g64(ret_buf, (u64)i * 8));
        spin_unlock_irqrestore(&frame_lock, rf);
        cap_scrub_free_batch((const u64 *)(ret_buf + 256), np, 0);
        rf = spin_lock_irqsave(&frame_lock);
    }
    memcpy(ret_buf, rh, sizeof rh);
    i64 n_own = kcap3_reaper_retire_own((u8 *)doms, sizeof doms, frame_owner, sizeof frame_owner, ret_buf, sizeof ret_buf);
    spin_unlock_irqrestore(&frame_lock, rf);
    cap_scrub_free_batch((const u64 *)ret_buf, n_own, 0);
    as_destroy_capstone(slot, dma_acked);

    if (dying_id == DOM_FILES && !ks_done)
        (void)kcap3_def_files_op((u8 *)&kcs, sizeof kcs, (u8 *)doms, sizeof doms, 4 | ((i64)slot << 8));
    else cap_free_slot_schedlocked(slot);
    cap_lc_unlock();
    if (dying_id == DOM_FILES && !ks_done) (void)capstone_try_finish_deferred_files();
    return 1;
}

/* ---- Certified Layer-0 Syscalls ---- */
static i64 cap_sys_perm(unsigned d, u64 nr, u64 slot, u64 arg) {
    u64 cs = slot < CAP_SLOTS ? slot : 255ull, prf = spin_lock_irqsave(&permit_lock);
    i64 r = kcap3_sys_perm_check(caps_all, sizeof caps_all, objs, OBJS_LEN,
                                 (i64)(d | (nr << 8) | (cs << 16) | ((u64)doms[d].dom_id << 24)), (i64)arg);
    spin_unlock_irqrestore(&permit_lock, prf);
    return r;
}
static i64 cap_obj_permit(unsigned d, u64 slot, i64 rights) { return cap_sys_perm(d, 255, slot, (u64)rights); }
static i64 sys_dom_ident(unsigned d, u64 out_va) {
    if (out_va < U_HEAP || out_va >= U_HEAP_END || sizeof(struct dom_ident_out) > U_HEAP_END - out_va) return AOS_EINVAL;
    struct dom_ident_out out;
    u64 prf = spin_lock_irqsave(&permit_lock);
    u64 lm = cap_live_mask();
    u64 dm[5] = {d, g_boot_id, (kcs.wave2_mode ? 1ull : 0ull) | (g_wave3_mode ? 2ull : 0ull),
                 __atomic_load_n(&kcs.last_pic_exit_status, __ATOMIC_ACQUIRE), lm};
    memcpy(&out, dm, sizeof dm);
    i64 saw_fr = kcap2_dom_ident_all((u8 *)&out, sizeof out, (const u8 *)doms, sizeof doms,
                                     (const u8 *)CAP_SVC_TABLE, sizeof CAP_SVC_TABLE);
#ifdef CAPSTONE_W1_TESTS
    if (saw_fr == 1) __atomic_store_n(&g_v21_init_saw_files_ready, 1, __ATOMIC_RELEASE);
#else
    (void)saw_fr;
#endif
    spin_unlock_irqrestore(&permit_lock, prf);
    return dom_copy_to_user(d, out_va, &out, sizeof out) ? 0 : AOS_EFAULT;
}

int cap_health_begin_advance(void) {
    spin_lock(&lifecycle_lock);
    int ok = (int)kcap3_health_op((u8 *)&kcs, sizeof kcs, (const u8 *)doms, sizeof doms,
                                  (i64)(1u | (cap_live_mask() << 8)));
    spin_unlock(&lifecycle_lock);
    return ok;
}
void cap_health_finish_advance(int ok) {
    spin_lock(&lifecycle_lock);
    (void)kcap3_health_op((u8 *)&kcs, sizeof kcs, (const u8 *)doms, sizeof doms,
                          (i64)(2u | ((u64)(ok ? 1u : 0u) << 24)));
    spin_unlock(&lifecycle_lock);
}
#ifdef CAPSTONE_W1_TESTS
u32 cap_test_set_health_state(u32 state) {
    return (u32)kcap3_health_op((u8 *)&kcs, sizeof kcs, (const u8 *)doms, sizeof doms, (i64)(4u | ((u64)state << 24)));
}
#endif

static void sys_floor_op(unsigned d, u64 *f) {
    f[F_RDX] = OUTCOME_CLEAN_NONE;
    i64 fchk = cap_sys_perm(d, SYS_FLOOR_OP, f[F_RDI], f[F_RSI]);
    if (fchk < 0) {
        f[F_RAX] = (u64)fchk;
        return;
    }
    if (fchk == 0) {
        i64 cur = kcap3_floor_mmio(FLOOR_MMIO, G_FLOOR_MMIO_SIZE, (u8 *)&kcs, sizeof kcs, 1);
        f[F_RAX] = cur < 0 ? (u64)AOS_EIO : (u64)cur;
        if (cur < 0) f[F_RDX] = OUTCOME_ISSUED_INDETERMINATE;
        return;
    }
    spin_lock(&lifecycle_lock);
    if (!kcap3_floor_mmio(FLOOR_MMIO, G_FLOOR_MMIO_SIZE, (u8 *)&kcs, sizeof kcs, 2) ||
        !kcap3_health_op((u8 *)&kcs, sizeof kcs, (const u8 *)doms, sizeof doms, (i64)(1u | (cap_live_mask() << 8)))) {
        spin_unlock(&lifecycle_lock);
        f[F_RAX] = (u64)AOS_EPERM;
        return;
    }
    u64 res = (u64)kcap3_floor_mmio(FLOOR_MMIO, G_FLOOR_MMIO_SIZE, (u8 *)&kcs, sizeof kcs, 3);
    (void)kcap2_sys_misc_op(caps_of(d), CAPS_DOM, (u8 *)f, CTX_BYTES,
                            (i64)(1ull | (((res >> 8) & 255u) << 8) | (kcs.aosu1_svn << 40)), (i64)(res >> 16));
    spin_unlock(&lifecycle_lock);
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

static i64 svc_ready_check(u8 om[136], u64 lm) {
    p64(om, 112, lm);
    return kcap2_svc_ready_all((const u8 *)doms, sizeof doms, (const u8 *)CAP_SVC_TABLE, sizeof CAP_SVC_TABLE, om, 136);
}
static i64 sys_svc_ready(unsigned d, u64 obs_va, u64 store_gen) {
    u8 om[136] = {0}, root3[32] = {0};
    p64(om, 104, d);
    p64(om, 120, obs_va);
    p64(om, 128, store_gen);
    i64 n3 = svc_ready_check(om, (u64)-1);
    if (n3 < 0) return n3;
    if (obs_va != 0 && (!dom_copy_from_user(d, om, obs_va, sizeof(struct svc_ready_obs)) ||
                        (n3 && !dom_copy_from_user(d, root3, obs_va + sizeof(struct svc_ready_obs), sizeof root3))))
        return AOS_EFAULT;
    if (svc_ready_check(om, (u64)-2) < 0) return AOS_EINVAL;

    spin_lock(&lifecycle_lock);
    u64 frf = spin_lock_irqsave(&frame_lock), prf = spin_lock_irqsave(&permit_lock);
    u64 ep0 = __atomic_load_n(&kcs.svc_inval_epoch, __ATOMIC_SEQ_CST);
    i64 rc = AOS_ESTALE;
    if (svc_ready_check(om, cap_live_mask()) == 1) {
#ifdef CAPSTONE_W1_TESTS
        cap_test_kill_under_permit(&g_test_svc_ready_kill_slot, &prf);
#endif
        __atomic_store_n(&doms[d].svc_ready, 1, __ATOMIC_SEQ_CST);
#ifdef CAPSTONE_W1_TESTS
        cap_test_kill_under_permit(&g_test_svc_ready_post_store_kill_slot, &prf);
#endif
        u64 lm = cap_live_mask();
        int post_ok = __atomic_load_n(&doms[d].svc_ready, __ATOMIC_SEQ_CST) == 1 &&
                      __atomic_load_n(&kcs.svc_inval_epoch, __ATOMIC_SEQ_CST) == ep0 &&
                      svc_ready_check(om, lm) == 1 &&
                      (doms[d].dom_id != DOM_FILES || afs_ready_commit_locked(d, store_gen, root3));
        rc = kcap3_svc_ready_commit((u8 *)&kcs, sizeof kcs, (u8 *)doms, sizeof doms,
                                    (i64)(d | (lm << 8) | ((u64)(post_ok ? 1u : 0u) << 24)), (i64)clock_ns());
        if (post_ok && doms[d].dom_id == DOM_BLK_DRV) rebind_files_blk_cap_locked(d);
    }
    spin_unlock_irqrestore(&permit_lock, prf);
    spin_unlock_irqrestore(&frame_lock, frf);
    spin_unlock(&lifecycle_lock);
    return rc;
}

static void cap_ipc_abort_locked(int dst_slot, u64 dst_gen, int move_k, u64 moved_pa) {
    u64 am[4] = {(u64)(i64)dst_slot, dst_gen, (u64)(i64)move_k, moved_pa};
    (void)kcap2_ipc_abort_resv((u8 *)doms, sizeof doms, frame_owner, sizeof frame_owner, (const u8 *)am, sizeof am);
}
static void cap_ipc_abort_unlocked(int dst_slot, u64 dst_gen, int move_k) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    cap_ipc_abort_locked(dst_slot, dst_gen, move_k, 0);
    spin_unlock_irqrestore(&frame_lock, rf);
}

static void sys_ipc_send_cap(unsigned d, u64 *f) {
    u64 cap = f[F_RDI], msg = f[F_RSI], va = f[F_RDX], rtok = f[F_R10];
    u64 afs_desc_word = (doms[d].dom_id == DOM_FILES) ? f[F_R8] : 0;
    u64 pre_in[4] = {msg, va, cap, rtok};
    f[F_RDX] = 0;
    i64 pre = kcap3_ipc_send_cap_ep(caps_all, sizeof caps_all, objs, OBJS_LEN, (u8 *)pre_in, sizeof pre_in);
    if (pre < 0) {
        f[F_RAX] = (u64)pre;
        return;
    }
    int is_reply = (int)pre, dst_slot = -1, t_idx = -1, move_k = -1;
    u16 opcode = (u16)(msg & 0xffffu);
    u64 dst_gen = 0, ccap = cap < CAP_SLOTS ? cap : 255ull, ep[2] = {0, d | (ccap << 8)};
    if (!is_reply) {
        u64 prf = spin_lock_irqsave(&permit_lock);
        i64 oid = kcap3_ipc_send_cap_ep(caps_all, sizeof caps_all, objs, OBJS_LEN, (u8 *)ep, sizeof ep);
        spin_unlock_irqrestore(&permit_lock, prf);
        if (oid == OBJ_NETBROKER) {
            netbroker_handle_send_from_user(d, f, cap, msg, va);
            return;
        }
        if (oid >= OBJ_DOM(0) && oid < OBJ_DOM(ST_ND)) dst_slot = (int)(oid - OBJ_DOM(0));
        if (dst_slot < 0 || dst_slot == (int)d) {
            f[F_RAX] = (u64)AOS_EPERM;
            return;
        }
    }
    u64 rf = spin_lock_irqsave(&frame_lock);
    i64 s1_err = is_reply ? 0 : afs_request_gate_locked(d, &doms[dst_slot], opcode, msg, va, 0, 0);
    if (s1_err == 0) {
        u64 s1m[7] = {d, (u64)is_reply, (u64)(i64)dst_slot, va, rtok, clock_ns(), cap_live_mask()};
        i64 sr = kcap2_ipc_send_op((u8 *)doms, sizeof doms, (u8 *)g_tickets, sizeof g_tickets, (u8 *)s1m, sizeof s1m);
        if (sr >= 1000) {
            i64 kg = doms[d].dom_id == DOM_FILES ? afs_kernel_reply_gate_locked(d, msg) : 0;
            spin_unlock_irqrestore(&frame_lock, rf);
            if (kg != 0) f[F_RAX] = (u64)kg;
            else netbroker_handle_reply_from_files(d, f, msg, va, rtok, (int)(sr - 1000));
            return;
        }
        if (sr <= -2000) {
            g_ticket_slot_ep[-2000 - sr]++;
            s1_err = AOS_EREVOKED;
        } else if (sr < 0) s1_err = sr;
        else {
            dst_slot = (int)s1m[0];
            dst_gen = s1m[1];
            move_k = (int)(i64)s1m[2];
            t_idx = (int)(i64)s1m[3];
        }
    }
    struct dom *dst = s1_err == 0 ? &doms[dst_slot] : 0;
    spin_unlock_irqrestore(&frame_lock, rf);
    if (s1_err != 0) {
        f[F_RAX] = (u64)s1_err;
        return;
    }
    u64 moved_pa = 0;
    if (va) {
        i64 pa = kcap3_ipc_send_pt(dom_pt(d), PG, frame_owner, sizeof frame_owner, (i64)d, (i64)va);
        if (pa < 0) {
            cap_ipc_abort_unlocked(dst_slot, dst_gen, move_k);
            f[F_RAX] = (u64)pa;
            return;
        }
        invlpg(va);
        u32 mask = ncpu > 1 ? __atomic_load_n(&doms[d].loaded_cpu_mask, __ATOMIC_ACQUIRE) & ((1u << ncpu) - 1u) & ~(1u << cpu_id()) : 0;
        if (mask != 0 && cap_tlb_shoot_sync(mask, va) < 0) {
            print("CAPSTONE_TLB_WAIT_TIMEOUT tlb_wait\n");
            cap_ipc_abort_unlocked(dst_slot, dst_gen, move_k);
            doms[d].quarantined = 1;
            f[F_RAX] = (u64)AOS_EIO;
            unsigned cur_c = cpu_id();
            u64 srf = spin_lock_irqsave(&sched_lock);
            cut1_end_locked(d, END_FAULT, -1);
            resched_locked(f, cur_c);
            spin_unlock_irqrestore(&sched_lock, srf);
            stop_if_idle_now(cur_c);
            return;
        }
        rf = spin_lock_irqsave(&frame_lock);
        (void)kcap3_ipc_send_pt(dom_pt(d), PG, frame_owner, sizeof frame_owner, (i64)(d | 256u), pa);
        __atomic_sub_fetch(&doms[d].pages, 1, __ATOMIC_RELAXED);
        spin_unlock_irqrestore(&frame_lock, rf);
        moved_pa = (u64)pa;
    }
#ifdef CAPSTONE_W1_TESTS
    if (g_test_revoke_before_step3 >= 0) {
        u64 rprf = spin_lock_irqsave(&permit_lock);
        obj_revoke_all(objs, OBJS_LEN, g_test_revoke_before_step3);
        g_test_revoke_before_step3 = -1;
        spin_unlock_irqrestore(&permit_lock, rprf);
    }
#endif
    spin_lock(&prov_lock);
    rf = spin_lock_irqsave(&frame_lock);
    u64 prf = spin_lock_irqsave(&permit_lock), now_ns = clock_ns();
    u64 eg[22] = {(u64)is_reply, d, (u64)dst_slot, g_boot_id, now_ns, cap_live_mask(),
                  is_reply ? rtok : ep[1], is_reply ? g_ticket_slot_ep[t_idx] : ep[0], 0,
                  d | (ccap << 8) | ((u64)dst_slot << 16) | (1ull << 24), dst_gen, (u64)(i64)t_idx};
    if (!is_reply) (void)kcap3_ipc_send_cap_ep(caps_all, sizeof caps_all, objs, OBJS_LEN, (u8 *)eg, sizeof eg);
    i64 err = kcap2_ipc_send_op((u8 *)doms, sizeof doms, (u8 *)g_tickets, sizeof g_tickets, (u8 *)eg, sizeof eg);
    if (err == 0 && cap_egress_allowed(eg, 152) != 1) err = AOS_EPERM;
    int alloc_ti = (int)(i64)eg[19], carries_hint = (int)eg[20];
    u32 send_sinks = (u32)eg[21];
    struct afs_fold afs_fo = {0};
    if (err == 0)
        err = is_reply ? afs_reply_gate_locked(d, dst_slot, dst, &g_tickets[t_idx], msg, afs_desc_word, moved_pa, &afs_fo)
                       : afs_request_gate_locked(d, dst, opcode, msg, va, moved_pa, 1);
    if (err == 0 && ((dst->dom_id != DOM_FILES && capstone_afs_writer_reserved_locked(d)) ||
                     (carries_hint && afs_writer_frozen_locked(dst_slot, dst, doms[d].dom_hwm & 7u, doms[d].dom_fhwm & 7u, send_sinks))))
        err = AOS_EAGAIN;
    if (err != 0) {
        spin_unlock_irqrestore(&permit_lock, prf);
        cap_ipc_abort_locked(dst_slot, dst_gen, move_k, moved_pa);
        spin_unlock_irqrestore(&frame_lock, rf);
        spin_unlock(&prov_lock);
        cap_scrub_free_batch(&moved_pa, moved_pa ? 1 : 0, 0);
        f[F_RAX] = (u64)err;
        return;
    }
    u64 out_tok = is_reply ? rtok : ++g_next_reply_tok;
    u64 tm[8] = {(u64)is_reply | (afs_fo.queue ? 2ull : 0ull), (u64)(is_reply ? t_idx : alloc_ti),
                 (u64)opcode | (((msg >> 48) & 0x3fffu) << 16), (u64)d | ((u64)dst_slot << 8),
                 g_boot_id, out_tok, is_reply ? 0ull : ++g_ticket_slot_ep[alloc_ti], now_ns};
    if (kcap2_ipc_send_op((u8 *)doms, sizeof doms, (u8 *)g_tickets, sizeof g_tickets, (u8 *)tm, sizeof tm) == 1)
        g_ticket_slot_ep[t_idx]++;
    if (!is_reply) afs_ticket_admit_locked(&g_tickets[alloc_ti], d, dst, moved_pa, msg, opcode);
    afs_commit_locked(is_reply && afs_fo.queue ? &g_tickets[t_idx] : 0, &afs_fo);
    if (carries_hint) cap_merge_prov_locked((unsigned)dst_slot, doms[d].dom_hwm & 7u, doms[d].dom_fhwm & 7u, send_sinks);
    u64 desc[4] = {msg, (u64)d | ((u64)dst_slot << 8) | ((move_k >= 0 ? (u64)(move_k + 1) : 0ull) << 16) |
                        ((u64)(carries_hint ? 1u : 0u) << 24), moved_pa, out_tok};
    if (kcap3_ipc_send_commit((u8 *)doms, sizeof doms, frame_owner, sizeof frame_owner, (u8 *)desc, sizeof desc) != 0)
        panic("ipc_ring_push32");
    spin_unlock_irqrestore(&permit_lock, prf);
    cap_wake_slot_under_framelock((unsigned)dst_slot);
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&prov_lock);
    f[F_RAX] = 0;
    f[F_RDX] = is_reply ? 0 : out_tok;
}

static int ipc_wait_transition_sched_locked(unsigned d) {
    if (!kcap2_slot_state_op((u8 *)doms, sizeof doms, st, ST_LEN, (i64)(d | (5u << 8)))) return 0;
    sched_set(st, ST_LEN, d, DS_BLOCKED);
    return 1;
}
static int ipc_recv_done(u64 *f, u64 rf, u64 pa, const void *out, i64 olen, i64 va, i64 is_syn) {
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&prov_lock);
    cap_scrub_free_batch(&pa, pa ? 1 : 0, 0);
    if (out) (void)kcap_leaf_ipc_fill_recv_regs((u8 *)f, CTX_BYTES, (const u8 *)out, olen, va, is_syn);
    else f[F_RAX] = (u64)va;
    return 0;
}
static int sys_ipc_recv_cap(unsigned d, unsigned c, u64 *f, int wait) {
    if (cap_sys_perm(d, SYS_IPC_RECV, f[F_RDI], 0) < 0) {
        f[F_RAX] = (u64)AOS_EPERM;
        return 0;
    }
    spin_lock(&prov_lock);
    u64 rf = spin_lock_irqsave(&frame_lock);
    u64 em[8] = {doms[d].dom_id, doms[d].dom_gen};
    i64 eti = kcap_leaf_ticket_take_expired((u8 *)g_tickets, sizeof g_tickets, (u8 *)g_ticket_slot_ep,
                                            sizeof g_ticket_slot_ep, (u8 *)em, sizeof em);
    if (eti >= 0) {
        if (em[2] != 0 && dom_is_live_slot(d)) cap_merge_ticket_pending_prov_locked(d, &g_tickets[eti]);
        return ipc_recv_done(f, rf, 0, em, sizeof em, 0, 1);
    }
    u8 out[48];
    if (ipc_take32(doms[d].ring32, 528, out, 32) == 0) {
        p64(out, 32, d);
        u8 mk = out[14];
        int fold_ti = -1;
#ifdef CAPSTONE_W1_TESTS
        if ((g64(out, 0) & IPC_MSG_IS_REPLY) && g32(out, 8) == DOM_FILES) afs_test_cut1_pause_wait();
#endif
        u64 srf = spin_lock_irqsave(&sched_lock);
        u64 syn = afs_recv_gate_prov_framelocked(d, out, &fold_ti);
        if (syn != 0) {
            spin_unlock_irqrestore(&sched_lock, srf);
            u64 syn_pair[4] = {syn, g64(out, 24)};
            u64 pa = (u64)kcap3_ipc_recv_discard((u8 *)doms, sizeof doms, frame_owner, sizeof frame_owner, out, 40);
            return ipc_recv_done(f, rf, pa, syn_pair, sizeof syn_pair, 0, 1);
        }
#ifdef CAPSTONE_W1_TESTS
        if (fold_ti >= 0) {
            int rslot = __atomic_exchange_n(&g_test_recv_ser_slot, -1, __ATOMIC_SEQ_CST);
            if (rslot >= 0) {
                (void)kcap_test_leaf_ctx_pf_setup(st, ST_LEN, rslot);
                for (unsigned k = 1; k < ncpu; ++k) kick_cpu(k);
            }
        }
#endif
        u64 rm[4] = {0, d, mk, (u64)(i64)fold_ti};
        u64 pa = (u64)kcap2_ipc_recv_move_op((u8 *)doms, sizeof doms, (u8 *)g_tickets, sizeof g_tickets, (u8 *)rm, sizeof rm);
        u64 move_va = rm[0];
        if (pa) {
            unsigned k = (unsigned)(mk - 1);
            AFS_HELD(sched_lock);
#ifdef CAPSTONE_W1_TESTS
            if (fold_ti >= 0) {
                if (__atomic_load_n(&sched_lock, __ATOMIC_RELAXED)) g_test_recv_held_bits |= 2u;
                if (!capstone_afs_halted_schedlocked()) g_test_recv_held_bits |= 8u;
                g_test_recv_seq_map = __atomic_load_n(&g_test_sched_lock_seq, __ATOMIC_RELAXED);
            }
#endif
            if (kcap3_ipc_recv_map(dom_pt(d), PG, (u8 *)doms, sizeof doms, (i64)(d | (k << 8)), (i64)pa) != 0) {
                rm[0] = 1;
                if (kcap2_ipc_recv_move_op((u8 *)doms, sizeof doms, (u8 *)g_tickets, sizeof g_tickets, (u8 *)rm, sizeof rm))
                    g_ticket_slot_ep[fold_ti]++;
                p64(out, 40, pa);
                pa = (u64)kcap3_ipc_recv_discard((u8 *)doms, sizeof doms, frame_owner, sizeof frame_owner, out, 48);
                spin_unlock_irqrestore(&sched_lock, srf);
                return ipc_recv_done(f, rf, pa, 0, 0, AOS_EFAULT, 0);
            }
        }
        if (fold_ti >= 0) afs_recv_fold_prov_framelocked(d, fold_ti, g64(out, 24));
        spin_unlock_irqrestore(&sched_lock, srf);
        return ipc_recv_done(f, rf, 0, out, 40, (i64)move_va, 0);
    }
    if (!wait) return ipc_recv_done(f, rf, 0, 0, 0, AOS_EAGAIN, 0);
    u64 srf = spin_lock_irqsave(&sched_lock);
    if (ipc_wait_transition_sched_locked(d)) f[F_RIP] -= 2;
    resched_locked(f, c);
    spin_unlock_irqrestore(&sched_lock, srf);
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&prov_lock);
    stop_if_idle_now(c);
    return 1;
}

static i64 sys_mem_cap(unsigned d, u64 nr, u64 va, u64 n) {
    i64 chk = kcore_leaf_mem_check((i64)nr, (i64)va, (i64)n, 0);
    if (chk < 0) return chk;
    if (nr == SYS_MEM_ALLOC_PAGES) {
        for (u64 i = 0; i < n; ++i, va += PG)
            if (dom_map_fresh(d, va, 1) != 0) return i ? (i64)i : AOS_ENOMEM;
        return (i64)n;
    }
    u64 freed[32] = {va | ((u64)d << 4) | (1ull << 8), n};
    u64 rf = spin_lock_irqsave(&frame_lock);
    i64 mchk = kcap3_mem_unmap_post((u8 *)doms, sizeof doms, (i64)((1ull << 63) | nr | ((u64)d << 8)), (i64)(va | (n << 48)));
    if (mchk < 0) {
        spin_unlock_irqrestore(&frame_lock, rf);
        return mchk;
    }
    i64 wres = kc2_mem_unmap_walk(dom_pt(d), PG, frame_owner, sizeof frame_owner, (u8 *)freed, sizeof freed);
    u64 nf = (u64)(wres & 0xff), um = (u64)wres >> 8;
    for (u64 i = 0; i < n; ++i)
        if (um & (1ull << i)) invlpg(va + i * PG);
    (void)kcap3_mem_unmap_post((u8 *)doms, sizeof doms, (i64)(d | (nf << 8) | ((u64)(mchk == 1) << 16)),
                               (i64)((mchk == 1 ? ((va - U_MOVE) / PG) : 0ull) | (n << 16)));
    spin_unlock_irqrestore(&frame_lock, rf);
    cap_scrub_free_batch(freed, (i64)nf, 0);
    return (i64)n;
}
static i64 sys_dma_cap(unsigned d, u64 slot, u64 va) {
    i64 pr = cap_sys_perm(d, SYS_DMA_ALLOC_PINNED, slot, va);
    if (pr < 0) return pr;
    u64 pa = dma_alloc(d);
    if (!pa) return AOS_ENOMEM;
    if (upt_map(dom_pt(d), PG, (i64)va, (i64)pa, 1) != 0) {
        dma_free(pa);
        return AOS_EBUSY;
    }
    __atomic_add_fetch(&doms[d].pages, 1, __ATOMIC_RELAXED);
    return 0;
}

static i64 blk_r3_call(u64 op_arg, u64 phys) {
    return kcap3_blk_r3_op((u8 *)&kcs, sizeof kcs, dma_owner, sizeof dma_owner, (i64)op_arg, (i64)phys);
}
static i64 blk_probe_locked(u64 op_arg, u64 phys, int patch_tpm) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    i64 r = kcap3_blk_probe_ctrl((u8 *)&kcs, sizeof kcs, dma_owner, sizeof dma_owner, (i64)op_arg, (i64)phys);
    if (patch_tpm >= 0 && r != 0)
        (void)kcap3_blk_probe_ctrl((u8 *)&kcs, sizeof kcs, (u8 *)pa_ptr((u64)r), PG, 3, patch_tpm);
    spin_unlock_irqrestore(&frame_lock, rf);
    return r;
}
static void capstone_blk_clear_r3_inflight_locked(int invalidate) {
    i64 r = blk_r3_call(0, 0);
    if (r & 1) {
        if (invalidate) kkeystore_r3_invalidate_lba_locked((u32)((u64)r >> 8));
        kkeystore_r3_write_done_locked();
    }
}
static void blk_r3_finish_write(int ok, u32 rel_lba) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    if (blk_r3_call(1, 0) == 1) {
        if (!ok) kkeystore_r3_invalidate_lba_locked(rel_lba);
        kkeystore_r3_write_done_locked();
    }
    spin_unlock_irqrestore(&frame_lock, rf);
    (void)capstone_try_finish_deferred_files();
    kick_cpu(0);
}
static i64 sys_blk_io_cap(unsigned d, u64 *f) {
    u64 cap = f[F_RDI], op = f[F_RSI], arg = f[F_RDX], va = f[F_R10];
    int tpm_mode = (((const struct boot_info_cap *)(uintptr_t)G_BOOT_INFO)->flags & G_BOOT_INFO_FLAG_TPM) != 0;
    i64 bc = blk_r3_call(8u | ((op < 255 ? op : 255u) << 4) | ((u64)tpm_mode << 12) | ((u64)doms[d].dom_id << 16), arg);
    if (bc < 0) return bc;
    i64 kind = bc & 15;
    if (kind == 1)
        return cap_obj_permit(d, cap, AOS_R_USE) == OBJ_NET ? netbroker_sys_net_idx(d, doms[d].dom_gen, op, arg)
                                                           : AOS_EPERM;
    i64 need = (kind == 3 || kind == 4 || (bc & 16)) ? (AOS_R_USE | AOS_R_WRITE) : AOS_R_USE;
    if (cap_obj_permit(d, cap, need) != OBJ_BLK) return AOS_EPERM;
    if (kind == 2) {
        i64 rc = capstone_blk_init(doms[d].dom_gen);
        if (rc == 0) {
            u64 rf = spin_lock_irqsave(&frame_lock);
            capstone_blk_clear_r3_inflight_locked(1);
            spin_unlock_irqrestore(&frame_lock, rf);
            (void)capstone_try_finish_deferred_files();
            kick_cpu(0);
        }
        return rc;
    }
    u64 phys = 0;
    if (kind == 3 || (bc & 32)) {
        i64 pa = upt_lookup(dom_pt(d), PG, (i64)va, op == BLK_OP_READ);
        if (pa < 0 || !blk_r3_call(7u | (d << 4), (u64)pa)) return AOS_EFAULT;
        phys = (u64)pa;
    }
    if (kind == 3 || kind == 4) {
        u32 rel_lba = (u32)((u64)bc >> 8);
        u64 rf = spin_lock_irqsave(&frame_lock);
        i64 pre_e = blk_r3_call(kind == 3 ? (2u | (d << 4)) : 4u, kind == 3 ? phys : 0);
        if (kind == 3 && pre_e == 0 && !kkeystore_r3_write_admit_locked(rel_lba)) pre_e = AOS_EPERM;
        if (kind == 3 && pre_e == 0) {
            memcpy(pa_ptr(G_DMA_R3_BOUNCE), pa_ptr(phys), PG);
            (void)blk_r3_call(3u | ((u64)rel_lba << 8), G_DMA_R3_BOUNCE);
        }
        spin_unlock_irqrestore(&frame_lock, rf);
        if (pre_e != 0) return pre_e;
        i64 rc = capstone_blk_io(d, doms[d].dom_gen, op, arg, kind == 3 ? G_DMA_R3_BOUNCE : phys, f[F_R8]);
        if (rc != 0) {
            if (kind == 3) blk_r3_finish_write(0, rel_lba);
            else {
                rf = spin_lock_irqsave(&frame_lock);
                (void)blk_r3_call(5, 0);
                spin_unlock_irqrestore(&frame_lock, rf);
            }
        }
        return rc;
    }
    int armed = (op == BLK_OP_READ && arg == 8208ull && doms[d].dom_id == DOM_BLK_DRV && !doms[d].svc_ready)
                    ? (int)blk_probe_locked(0u | (d << 4), phys, -1)
                    : 0;
    i64 rc = capstone_blk_io(d, doms[d].dom_gen, op, arg, phys, f[F_R8]);
    if (armed && rc != 0) (void)blk_probe_locked(1u | (d << 4), 0, -1);
    if (op == BLK_OP_STATUS && (rc == 1 || rc == AOS_EIO)) {
        u64 rf = spin_lock_irqsave(&frame_lock);
        u64 stw = (u64)blk_r3_call(6, 0), w_phys = kcs.blk_inflight_r3_phys;
        spin_unlock_irqrestore(&frame_lock, rf);
        if (stw & 1) {
            if (rc == 1) kkeystore_r3_on_blk_write((u32)(stw >> 8), (const u8 *)pa_ptr(w_phys));
            blk_r3_finish_write(rc == 1, (u32)(stw >> 8));
        }
        if ((stw & 2) && rc == 1) kkeystore_r3_on_blk_flush();
        (void)blk_probe_locked(2u | (d << 4) | ((u64)(rc == 1) << 8), 0, tpm_mode);
    }
    return rc;
}

static int cap_resched_unlock_sched(u64 *f, unsigned c, u64 srf) {
    resched_locked(f, c);
    spin_unlock_irqrestore(&sched_lock, srf);
    stop_if_idle_now(c);
    return 1;
}
static int sys_irq_wait_cap(unsigned d, unsigned c, u64 *f) {
    i64 w = cap_sys_perm(d, SYS_IRQ_WAIT, f[F_RDI], 0);
    if (w < 0) {
        f[F_RAX] = (u64)w;
        return 0;
    }
    u64 srf = spin_lock_irqsave(&sched_lock);
    if (!dom_is_live_slot(d)) return cap_resched_unlock_sched(f, c, srf);
    i64 n = irq_take((unsigned)w, d);
    if (n != 0) {
        spin_unlock_irqrestore(&sched_lock, srf);
        f[F_RAX] = (u64)n;
        return 0;
    }
    doms[d].irq_wait = 1;
    sched_set(st, ST_LEN, d, DS_BLOCKED);
    f[F_RIP] -= 2;
    return cap_resched_unlock_sched(f, c, srf);
}
static i64 sys_console_cap(unsigned d, u64 slot, u64 va, u64 n) {
    char buf[256];
    i64 pr = cap_sys_perm(d, SYS_CONSOLE_WRITE, slot, n);
    if (pr < 0) return pr;
    if (!dom_copy_from_user(d, buf, va, n)) return AOS_EFAULT;
    u64 rf = spin_lock_irqsave(&print_lock);
    uart_write(buf, n);
    spin_unlock_irqrestore(&print_lock, rf);
    return (i64)n;
}

/* ---- Wave-2 Syscalls 20..22: SYS_CAP32_OP, SYS_GPU_COMMIT, SYS_INP_RECV ---- */
static i64 cap32_mint_step_call(const struct cap32_mint_req *req, u64 ma[37]) {
    return kcap2_cap32_mint_step((const u8 *)g_consent_tickets, sizeof g_consent_tickets, (const u8 *)req, sizeof *req, (u8 *)ma, 37 * 8);
}
static i64 sys_cap32_op(unsigned d, u64 op, u64 arg, u64 aux) {
    u32 caller_id = doms[d].dom_id;
    if (op == CAP32_OP_REVOKE) {
        u64 prf = spin_lock_irqsave(&permit_lock);
        i64 rc = kcap3_cap32_revoke_mask(g_cap32_tbl, CAP32_LEN, (u8 *)g_consent_bind, sizeof g_consent_bind,
                                         (i64)arg, (i64)caller_id + 2);
        spin_unlock_irqrestore(&permit_lock, prf);
        return rc;
    }
    i64 pre = kcap2_cap32_op_pre((const u8 *)doms, sizeof doms, (i64)d, (i64)op, (i64)arg);
    if (pre < 0) return pre;

    if (op == CAP32_OP_TICKET_CREATE) {
        struct consent_ticket_req req;
        if (!dom_copy_from_user(d, &req, arg, sizeof req)) return AOS_EFAULT;
        u64 now_ms = clock_ns() / 1000000ull, prf = spin_lock_irqsave(&permit_lock);
        u64 sid = req.space_id <= 3 ? req.space_id : 0;
        int rs = find_live_slot_by_dom_id(req.req_dom_id), os = find_live_slot_by_dom_id(req.owner_dom_id);
        u64 ctx[10] = {g_space_epoch[sid], g_space_needs_reconcile[sid],
                       (u64)capstone_afs_halt_serialized() | (os < 0 ? (1ull << 63) : 0ull),
                       g_live_egress_epoch, kcs.ev_m_gen, rs >= 0 ? doms[rs].dom_gen : 0ull, now_ms};
        i64 rc = kcap_boot_cap32_create((u8 *)g_consent_tickets, sizeof g_consent_tickets, (const u8 *)&req, sizeof req, (u8 *)ctx, sizeof ctx);
        if (rc >= 0) {
#ifdef CAPSTONE_W1_TESTS
            afs_test_cut1_pause_wait();
#endif
            u64 srf = spin_lock_irqsave(&sched_lock);
            u64 fill[10] = {++kcs.next_consent_tid, g_boot_id, doms[os].dom_gen, doms[d].dom_gen, now_ms, 0, 0, 0, 1, (u64)rc};
            rc = capstone_afs_halted_schedlocked()
                     ? AOS_EAGAIN
                     : kcap_boot_cap32_create((u8 *)g_consent_tickets, sizeof g_consent_tickets, (const u8 *)&req, sizeof req, (u8 *)fill, sizeof fill);
            spin_unlock_irqrestore(&sched_lock, srf);
        }
        spin_unlock_irqrestore(&permit_lock, prf);
        return rc;
    }
    if (op == CAP32_OP_MINT) {
        struct cap32_mint_req req;
        if (!dom_copy_from_user(d, &req, arg, sizeof req)) return AOS_EFAULT;
        if (req.space_id < 1 || req.space_id > 3 || req.ticket_id == 0) return AOS_EINVAL;
        u64 now_ms = clock_ns() / 1000000ull, prf = spin_lock_irqsave(&permit_lock), sp_ep = g_space_epoch[req.space_id];
        u64 ma[37] = {(sp_ep & 1ull) | g_space_needs_reconcile[req.space_id] | (u64)capstone_afs_halt_serialized()};
        ma[36] = (u64)(i64)-1;
        i64 tki = cap32_mint_step_call(&req, ma), rc = tki;
        if (tki >= 0) {
            u64 hdr[9] = {caller_id, 0, d, g_boot_id, now_ms, capstone_display_quarantined() ? 1ull : 0ull, 0, g_live_egress_epoch, sp_ep};
            memcpy(ma, hdr, sizeof hdr);
            ma[36] = (u64)tki << 8;
            (void)kcap3_cap32_mint_prep((const u8 *)&kcs, sizeof kcs, (const u8 *)g_consent_tickets, sizeof g_consent_tickets, (u8 *)ma, sizeof ma);
            i64 pre_r = kcap_leaf_cap32_mint_pre((const u8 *)doms, sizeof doms, st, ST_LEN, (u8 *)ma, 288) == 0 ? cap32_mint_step_call(&req, ma) : -1;
            if (pre_r == -1) rc = AOS_EPERM;
            else if (capstone_consent_mint_admit(ma, 288) != 1) {
                ma[1] = doms[d].dom_gen;
                ma[4] = now_ms;
                ma[6] = g_live_egress_epoch;
                ma[7] = sp_ep;
                ma[36] = 1ull | ((u64)tki << 8);
                (void)kcap3_cap32_mint_prep((const u8 *)&kcs, sizeof kcs, (const u8 *)g_consent_tickets, sizeof g_consent_tickets, (u8 *)ma, sizeof ma);
                rc = cap32_mint_step_call(&req, ma);
            } else if (pre_r == -2) rc = AOS_ESTALE;
            else {
                i64 fs = kcap_boot_cap32_alloc_slot(g_cap32_tbl, CAP32_LEN, (u8 *)g_consent_bind, sizeof g_consent_bind, (i64)now_ms);
                if (fs < 0) rc = AOS_ENOMEM;
                else {
#ifdef CAPSTONE_W1_TESTS
                    afs_test_cut1_pause_wait();
#endif
                    u64 srf = spin_lock_irqsave(&sched_lock);
                    if (capstone_afs_halted_schedlocked()) rc = AOS_EAGAIN;
                    else {
                        i64 h = cap32_mint(g_cap32_tbl, CAP32_LEN, objs, OBJS_LEN, (i64)((u64)fs | ((u64)OBJ_CONSENT << 32)),
                                           (i64)((u64)AOS_R_USE | ((u64)(CAP32_FLAG_LIVE | CAP32_FLAG_ONESHOT) << 32)));
                        rc = h < 0 ? AOS_ENOMEM
                             : kcap3_cap32_bind_done((u8 *)g_consent_bind, sizeof g_consent_bind, (u8 *)g_consent_tickets, sizeof g_consent_tickets, fs, tki) == 0
                                   ? h
                                   : ((void)kcap3_cap32_revoke_mask(g_cap32_tbl, CAP32_LEN, (u8 *)g_consent_bind, sizeof g_consent_bind, fs, 0), AOS_EINVAL);
                    }
                    spin_unlock_irqrestore(&sched_lock, srf);
                }
            }
        }
        spin_unlock_irqrestore(&permit_lock, prf);
        return rc;
    }
    if (op == CAP32_OP_SNAPSHOT_EGRESS) {
        u64 snap[37] = {0};
        u64 prf = spin_lock_irqsave(&permit_lock);
        snap[0] = g_live_egress_epoch;
        snap[36] = 2;
        i64 s_rc = kcap3_cap32_mint_prep((const u8 *)&kcs, sizeof kcs, (const u8 *)g_consent_tickets,
                                         sizeof g_consent_tickets, (u8 *)snap, sizeof snap);
        spin_unlock_irqrestore(&permit_lock, prf);
        return (s_rc == 0 && dom_copy_to_user(d, arg, snap, sizeof(struct egress_snapshot))) ? 0 : (s_rc ? AOS_EINVAL : AOS_EFAULT);
    }
    if (op == CAP32_OP_STORE_FENCE) return afs_store_fence_op(d);
    if (op == CAP32_OP_TICKET_PROV) return afs_ticket_prov(d, arg, aux);
    if (op == CAP32_OP_POLICY_INFO) return afs_policy_info(d, arg);
    return afs_space_op(d, op, arg, aux);
}

static i64 sys_gpu_commit(unsigned d, u64 gpu_cap, u64 band, u64 rect_xy, u64 rect_wh, u64 buf_va) {
    i64 pr = cap_sys_perm(d, SYS_GPU_COMMIT, gpu_cap, band);
    if (pr < 0) return pr;
    u64 gp[5] = {band, doms[d].dom_id, (u64)capstone_display_quarantined(), buf_va, 0};
    i64 tot_i = kcap2_gpu_commit_prep((u8 *)gp, sizeof gp, (i64)rect_xy, (i64)rect_wh);
    if (tot_i <= 0) return tot_i;
    if (kcore_leaf_upt_range_ok(dom_pt(d), PG, (i64)buf_va, tot_i, 0) != 1) return AOS_EFAULT;
    i64 cr = capstone_gpu_commit_user(d, (u32)band, (u32)gp[0], (u32)gp[1], (u32)gp[2], (u32)gp[3], buf_va, 500);
    if (cr == 0) (void)kcap3_gpu_b1_record((u8 *)&kcs, sizeof kcs, (i64)band, (i64)clock_ns());
    return cr;
}

static int sys_inp_recv(unsigned d, unsigned c, u64 *f) {
    u64 out_va = f[F_RSI], flags = f[F_RDX];
    i64 ichk = cap_sys_perm(d, SYS_INP_RECV, f[F_RDI], out_va);
    if (ichk >= 0 && kcore_leaf_upt_range_ok(dom_pt(d), PG, (i64)out_va, sizeof(struct cap_inp_event), 1) != 1)
        ichk = AOS_EFAULT;
    if (ichk < 0) {
        f[F_RAX] = (u64)ichk;
        return 0;
    }
    struct cap_inp_event ev;
    int got = capstone_inp_try_pop(&ev);
    if (got) {
        if (flags & 1ull) capstone_inp_clear_waiter(d);
    } else if (!(flags & 1ull)) {
        (void)kcap3_inp_recv_op((u8 *)doms, sizeof doms, (i64)d, 0);
        f[F_RAX] = (u64)AOS_EAGAIN;
        return 0;
    } else if (kcap3_inp_recv_op((u8 *)doms, sizeof doms, (i64)(d | (1u << 8)), (i64)clock_ns()) == 1) {
        capstone_inp_clear_waiter(d);
        f[F_RAX] = (u64)AOS_EIO;
        return 0;
    } else {
        u64 srf = 0;
        if (!capstone_inp_arm_wait(d, &ev, &srf)) {
            if (dom_is_live_slot(d)) {
                (void)kcap3_inp_recv_op((u8 *)doms, sizeof doms, (i64)(d | (2u << 8)), 0);
                f[F_RIP] -= 2;
            }
            return cap_resched_unlock_sched(f, c, srf);
        }
        got = 1;
    }
    (void)kcap3_inp_recv_op((u8 *)doms, sizeof doms, (i64)d, 0);
    f[F_RAX] = (got && dom_copy_to_user(d, out_va, &ev, sizeof ev)) ? 0 : (u64)AOS_EFAULT;
    return 0;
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
    i64 ha = kcap_test_leaf_sys_hook((u8 *)hst, sizeof hst, (const u8 *)f, CTX_BYTES, doms[d].dom_id, kind);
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

int capstone_syscall_dispatch(unsigned d, unsigned c, u64 *f) {
    if (!kcap3_sys_cap_entry((u8 *)doms, sizeof doms, st, ST_LEN, (i64)d)) {
        (void)cap_end_and_resched(d, c, f, END_NONE, 0);
        ++percpu[c].sysret_slow;
        return 0;
    }
    u64 nr = f[F_RAX];
    int sw = 0;
    switch (nr) {
    case SYS_YIELD:
        f[F_RAX] = 0;
        sw = cap_end_and_resched(d, c, f, END_NONE, 0);
        break;
    case SYS_EXIT:
        sw = cap_end_and_resched(d, c, f, END_EXIT, (int)f[F_RDI]);
        break;
    case SYS_IPC_SEND_MOVE:
#ifdef CAPSTONE_W1_TESTS
        if (cap_test_apply_sys_hook(d, c, f, 0, &sw)) break;
#endif
        sys_ipc_send_cap(d, f);
        break;
    case SYS_IPC_RECV: sw = sys_ipc_recv_cap(d, c, f, 0); break;
    case SYS_IPC_WAIT: sw = sys_ipc_recv_cap(d, c, f, 1); break;
    case SYS_IRQ_WAIT: sw = sys_irq_wait_cap(d, c, f); break;
    case SYS_MEM_ALLOC_PAGES:
    case SYS_MEM_UNMAP: f[F_RAX] = (u64)sys_mem_cap(d, nr, f[F_RDI], f[F_RSI]); break;
    case SYS_DMA_ALLOC_PINNED: f[F_RAX] = (u64)sys_dma_cap(d, f[F_RDI], f[F_RSI]); break;
    case SYS_DOMAIN_SPAWN:
    case SYS_DOMAIN_SPAWN_ELF: f[F_RAX] = (u64)AOS_EPERM; break;
    case SYS_DOMAIN_KILL: {
        i64 ti = cap_sys_perm(d, SYS_DOMAIN_KILL, f[F_RDI], 0);
        if (ti < 0) f[F_RAX] = (u64)AOS_EPERM;
        else {
            unsigned t = (unsigned)ti;
            u64 srf = spin_lock_irqsave(&sched_lock);
            if (!dom_is_live_slot(t)) f[F_RAX] = (u64)AOS_ESTALE;
            else {
                cut1_end_locked(t, END_KILLED, -1);
                if (t == d) {
                    resched_locked(f, c);
                    sw = 1;
                } else {
                    (void)cap_slot_on_cpu_mask(t, 0, 1);
                    f[F_RAX] = 0;
                }
            }
            spin_unlock_irqrestore(&sched_lock, srf);
        }
        break;
    }
    case SYS_CAP_INSPECT: f[F_RAX] = (u64)cap_sys_perm(d, SYS_CAP_INSPECT, f[F_RDI], 0); break;
    case SYS_IRQ_REGISTER:
    case SYS_IRQ_ACK: {
        i64 w = cap_sys_perm(d, nr, f[F_RDI], 0);
        f[F_RAX] = (u64)(w == 0 ? capstone_blk_irq_gate(0, d, doms[d].dom_gen, nr == SYS_IRQ_ACK)
                         : w == 1 ? capstone_net_irq_gate(d, doms[d].dom_gen, nr == SYS_IRQ_ACK)
                                  : AOS_EPERM);
        break;
    }
    case SYS_CLOCK_NS: f[F_RAX] = clock_ns(); break;
    case SYS_CONSOLE_WRITE: f[F_RAX] = (u64)sys_console_cap(d, f[F_RDI], f[F_RSI], f[F_RDX]); break;
    case SYS_BLK_IO: f[F_RAX] = (u64)sys_blk_io_cap(d, f); break;
    case SYS_CAP32_OP: f[F_RAX] = (u64)sys_cap32_op(d, f[F_RDI], f[F_RSI], f[F_RDX]); break;
    case SYS_GPU_COMMIT: f[F_RAX] = (u64)sys_gpu_commit(d, f[F_RDI], f[F_RSI], f[F_RDX], f[F_R10], f[F_R8]); break;
    case SYS_INP_RECV: sw = sys_inp_recv(d, c, f); break;
    case SYS_DOM_IDENT: f[F_RAX] = (u64)sys_dom_ident(d, f[F_RDI]); break;
    case SYS_FLOOR_OP: sys_floor_op(d, f); break;
    case SYS_DOMAIN_SPAWN_CERT: f[F_RAX] = (u64)sys_spawn_cert(d, f[F_RDI], f[F_RSI]); break;
    case SYS_SVC_READY: f[F_RAX] = (u64)sys_svc_ready(d, f[F_RDI], f[F_RSI]); break;
    case SYS_KEYSTORE_OP: {
        u64 rdx_out = BOOT_ERR_CLEAN;
        i64 kerr = cap_sys_perm(d, SYS_KEYSTORE_OP, CAP_KEYSTORE, 0);
        if (kerr == 0 && doms[d].dom_id == DOM_FILES) kerr = afs_keystore_gate(d, f[F_RSI]);
        if (kerr != 0) {
            f[F_RAX] = (u64)kerr;
            f[F_RDX] = BOOT_ERR_CLEAN;
            break;
        }
#ifdef CAPSTONE_W1_TESTS
        if (cap_test_apply_sys_hook(d, c, f, 1, &sw)) break;
#endif
        __asm__ volatile("sti" ::: "memory");
        f[F_RAX] = (u64)kkeystore_syscall(d, doms[d].dom_id, doms[d].dom_gen,
                                          f[F_RDI], f[F_RSI], f[F_RDX], f[F_R10], f[F_R8], f[F_R9], &rdx_out);
        __asm__ volatile("cli" ::: "memory");
        f[F_RDX] = rdx_out;
        break;
    }
    default: f[F_RAX] = (u64)AOS_ENOSYS; break;
    }

    if (g_wave3_mode) (void)netbroker_step();
    return (int)kcap3_sys_cap_exit((u8 *)doms, sizeof doms, (u8 *)percpu, sizeof percpu,
                                   (i64)(c | (d << 8) | ((unsigned)(sw > 0) << 16)), sysret_ok(f));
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
    i64 tn = kcap_test_leaf_v21_fmt(pb, sizeof pb);
    if (tn > 0) uart_write((const char *)pb, (size_t)tn);
}
static i64 v21_ks_call(unsigned fs, unsigned call_d, u64 op, u64 va, u64 len, u64 *rdx) {
    u64 fgen = doms[fs].dom_gen, fcap = kkeystore_test_mint_files_cap(fgen);
    return fcap ? kkeystore_syscall(call_d, DOM_FILES, fgen, fcap, op, 0, 0, va, len, rdx) : -1;
}
static void v21_post_exec(u64 fc[21], u64 op) {
    fc[20] = op;
    (void)kcap_test_leaf_v21_post_exec((u8 *)&kcs, sizeof kcs, (u8 *)doms, sizeof doms, (u8 *)fc, 21 * 8);
}
static void v21_loop_hook(u64 vt[12]) {
    vt[1] = (u64)__atomic_load_n(&g_v21_init_saw_files_ready, __ATOMIC_ACQUIRE);
    vt[2] = __atomic_load_n(&kcs.blk_inflight_r3_write, __ATOMIC_ACQUIRE);
    i64 va = kcap_test_leaf_v21_loop_step((const u8 *)doms, sizeof doms, st, ST_LEN, (u8 *)vt, 96);
    if (va == 1 || va == 2) {
        v21_cut1_fault((unsigned)vt[10]);
        if (va == 2 && (capstone_reaper_step(),
                        __atomic_load_n(&kcs.deferred_files_slot, __ATOMIC_ACQUIRE) == (i64)vt[10] &&
                            kkeystore_r3_inflight_count() == 1u))
            vt[7] = 1;
    } else if (va == 3) {
        u64 fake_f[24];
        (void)kcap_test_leaf_v21_setup((u8 *)doms, sizeof doms, (u8 *)fake_f, sizeof fake_f, 1, 0);
        if (sys_blk_io_cap((unsigned)vt[10], fake_f) == AOS_EIO &&
            __atomic_load_n(&kcs.blk_inflight_r3_write, __ATOMIC_ACQUIRE) != 0 &&
            kkeystore_r3_inflight_count() == 1u)
            vt[9] = 1;
    }
}
static void v21_run_post_tests(const u64 vt[12]) {
    static u8 fake_sec[4096];
    u8 tbuf[256];
    u64 fc[21] = {vt[0], 0, 0, 0, (u64)kcs.init_exit_code, g_tpm_effective_svn, vt[3], vt[4], vt[5], vt[6], vt[7], vt[9]};
    for (;;) {
        v21_post_exec(fc, 0);
        fc[14] = kkeystore_r3_inflight_count();
        fc[15] = kkeystore_test_tx_token();
        fc[16] = kkeystore_test_reap_pending();
        fc[17] = (u64)kkeystore_test_bitmap_ready();
        i64 act = kcap_test_leaf_v21_post_fsm((u8 *)doms, sizeof doms, st, ST_LEN, (u8 *)fc, 160);
        if (act == 0) break;
        unsigned fs = (unsigned)fc[2];
        if (act == 1 || act == 5) {
            if (act == 5) v21_post_exec(fc, 1);
            while (capstone_reaper_step()) {}
            if (act == 1) fc[18] = kcs.blk_inflight_r3_write;
        } else if (act == 2) (void)capstone_reaper_step();
        else if (act == 3) v21_cut1_fault((unsigned)fc[18]);
        else if (act == 4) {
            u64 rdx = 0;
            (void)kcap_test_leaf_v21_setup((u8 *)doms, sizeof doms, tbuf, 24, 0, (i64)kkeystore_test_cur_gen());
            i64 r = v21_ks_call(fs, ST_ND, KS_OP_AOSK_RESERVE, (u64)tbuf, 24u, &rdx);
            if (r == 0 && kkeystore_test_tx_token() != 0ULL) __atomic_add_fetch(&doms[fs].active_syscalls, 1u, __ATOMIC_SEQ_CST);
            fc[19] = (u64)r;
        } else if (act == 6) {
            spin_lock(&lifecycle_lock);
            i64 sp_rc = spawn_from_snapshot(DOM_FILES, -1);
            spin_unlock(&lifecycle_lock);
            int fs3 = find_live_slot_by_dom_id(DOM_FILES);
            u64 fva = U_HEAP + 120ull * PG, rdx3 = 0;
            fc[19] = (u64)(sp_rc >= 0 && fs3 >= 0 && sys_mem_cap((unsigned)fs3, SYS_MEM_ALLOC_PAGES, fva, 1) == 1 &&
                           v21_ks_call((unsigned)fs3, (unsigned)fs3, KS_OP_AOSK_RECONCILE, fva, 56u, &rdx3) == 0 &&
                           kkeystore_test_bitmap_ready() == 1);
            if (sp_rc >= 0 && fs3 >= 0) fc[2] = (u64)fs3;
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
            (void)kcap_test_leaf_v21_setup((u8 *)doms, sizeof doms, tbuf, sizeof tbuf, 2 | ((i64)fs << 8), (i64)tgen);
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
                (void)kcap_test_leaf_v21_setup((u8 *)doms, sizeof doms, pa_ptr((u64)ph), PG, 4, (i64)kkeystore_test_cur_gen());
                i64 rc1 = v21_ks_call(fs, fs, KS_OP_AOSK_RESERVE, U_HEAP + 4080ULL, 24u, &r1);
                kkeystore_test_reset_bitmap_ready();
                i64 rc2 = v21_ks_call(fs, fs, KS_OP_AOSK_RECONCILE, U_HEAP + 4096ULL, 56u, &r2);
                fc[19] = (u64)(rc1 == AOS_EFAULT && r1 == BOOT_ERR_CLEAN && rc2 == AOS_EFAULT && r2 == BOOT_ERR_CLEAN);
            } else fc[19] = 0;
        } else if (act == 13) {
            (void)kcap_test_leaf_v21_setup((u8 *)doms, sizeof doms, fake_sec, sizeof fake_sec, 5, 0);
            u32 inact = (kkeystore_test_cur_gen() & 1ULL) ? 1u : 0u;
            kkeystore_r3_on_blk_write(200u, fake_sec);
            kkeystore_r3_on_blk_write(inact, fake_sec);
            kkeystore_r3_on_blk_flush();
            fc[10] = inact;
            fc[19] = (u64)(kkeystore_test_r3_tx_write_valid(200u) && kkeystore_test_r3_tx_write_valid(inact) &&
                           kkeystore_test_r3_disk_slot_valid(inact));
        } else if (act == 14) {
            u32 lba = (u32)(fc[18] & 0xffffu), dk = (u32)(fc[18] >> 16);
            fc[19] = (u64)(!kkeystore_test_r3_tx_write_valid(lba) && (!dk || !kkeystore_test_r3_disk_slot_valid(lba)));
        }
    }
    fc[14] = kkeystore_r3_inflight_count();
    v21_post_exec(fc, 5);
    v21_emit_fmt(fc, 80);
}
#endif

static void s1_read_dma(u64 sec, u64 bytes, u8 *dst, i64 eid) {
    if (blk_kernel_read_timeout(sec, bytes, 500) != 0) boot_err_id(eid);
    memcpy(dst, pa_ptr(G_DMA_STAGE), bytes);
}
static void s1_slot_step(const u8 *sec0, u8 *sp_out, u32 op) {
    if (op) p32(sp_out, 20, op);
    if (kcap_boot_s1_slot_all(sec0, 512, cap_verify_buf, sizeof cap_verify_buf, cap_aosu1_buf,
                              sizeof cap_aosu1_buf) != 0 ||
        cap_aosslot1_frame_check(sp_out, 20, (i64)CAP_SLOT_A_CAP) < 0)
        boot_err_id(10);
}
static void stage1_verify_elf(const u8 *buf, u64 len, const u8 want_cid[32], u32 dom_id, i64 e_base) {
    u8 got_cid[32];
    u64 nload = 0;
    if (!aosb1_merkle_cid(buf, len, got_cid) || !mem_eq(got_cid, want_cid, 32)) boot_err_id(e_base);
    if (dom_elf_plan(buf, len, &nload) != 0 ||
        kcap_boot_s1_bundle_op(buf, (i64)len, got_cid, 32, 2, elf_hdr_check(buf, (i64)len)) != 1)
        boot_err_id(e_base + 1);
    if (!store_snapshot(dom_id, buf, len)) boot_err_id(e_base + 2);
}

/* ---- Boot Stage 1 verified loader & SMP event loop ---- */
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
    i64 bi_rc = kcap3_s1_aosc_pick((const u8 *)bi, sizeof *bi, 0, 0, -99, req_tpm);
    if (bi_rc < 0) boot_err_id(bi_rc == -1 ? 1 : 2);
#ifdef CAPSTONE_W1_TESTS
    if ((bi->flags & G_BOOT_INFO_FLAG_TPM) && (bi->test_mode == 201 || bi->test_mode == 202 || bi->test_mode == 206)) {
        u8 dummy_h[32] = {0};
        ktpm_run_w1_test(bi->test_mode, dummy_h, 1);
    }
#endif
    static u64 ba_out[27];
    static _Alignas(8) u8 s1w[968];
    static u8 sec0[512], aosc_rel[32], aosu1_hash[32];
    if (bi->flags & G_BOOT_INFO_FLAG_TPM) kcs.floor_svn = 0;
    else if (kcap3_floor_mmio(FLOOR_MMIO, G_FLOOR_MMIO_SIZE, (u8 *)&kcs, sizeof kcs, 0) < 0) boot_err_id(3);

    s1_read_dma(0, 8192, cap_aosc_buf, 4);
    i64 aoff = kcap3_s1_aosc_pick(cap_aosc_buf, 8192, aosc_rel, 32, cap_aosc_valid(cap_aosc_buf, 128),
                                  cap_aosc_valid(cap_aosc_buf + 4096, 128));
    if (aoff < 0) boot_err_id(-aoff);
    i64 aslot = cap_aosc_check(cap_aosc_buf + aoff, 128);
    if (aslot != 0) boot_err_id(aslot < 0 ? 7 : 8);

    s1_read_dma(CAP_SLOT_A_SECTOR, 512, sec0, 9);
    u8 *sp_out = cap_aosu1_buf + 65544;
    u64 sp_hdr[3] = {CAP_SLOT_A_CAP, sizeof cap_verify_buf, 0};
    memcpy(sp_out, sp_hdr, sizeof sp_hdr);
    s1_slot_step(sec0, sp_out, 0);
    u64 n1 = g64(sp_out, 24), rem1 = g64(sp_out, 40);
    if (rem1 > 0 && !blk_read_slot_bytes(g64(sp_out, 48), g64(sp_out, 56), cap_verify_buf)) boot_err_id(11);
    s1_slot_step(sec0, sp_out, 1);
    u64 n2 = g64(sp_out, 24), ws = g64(sp_out, 32), fp = g64(sp_out, 40);
    if (fp > 0) memcpy(cap_sig_buf, cap_verify_buf + rem1, fp);
    if (ws > fp && !blk_read_slot_bytes(16ull + n1 + fp, ws - fp, cap_sig_buf + fp)) boot_err_id(12);
    u32 n3 = g32(cap_sig_buf, n2);
    p32(sp_out, 16, n3);
    i64 pb = cap_aosslot1_frame_check(sp_out, 20, (i64)CAP_SLOT_A_CAP);
    if (pb < 0 || n3 != 0) boot_err_id(10);

    if (cap_sha256(cap_aosu1_buf, (i64)n1, aosu1_hash, 32, cap_scratch, 512) != 0) boot_err_id(13);
    if (!mem_eq(aosu1_hash, aosc_rel, 32)) boot_err_id(14);
    u8 aost_k[96];
    const u8 *const ak[3] = {CAP_AOST1_ED_PK, CAP_AOST1_KEY_ID, CAP_AOST1_PLAT_KEY_ID};
    for (unsigned i = 0; i < 3; ++i) memcpy(aost_k + i * 32, ak[i], 32);
    p64(s1w, 0, n2);
    memcpy(s1w + 48, aosu1_hash, 32);
    i64 sig_cnt = kcap3_s1_sig_prep(cap_sig_buf, sizeof cap_sig_buf, s1w, sizeof s1w, aost_k, sizeof aost_k);
    if (sig_cnt < 0) boot_err_id(-sig_cnt);
#if CAP_PQ_STAGE1_ACTIVE
    g_pq_verify_cycles = g_pq_verify_count = 0;
    if ((((u64)(uintptr_t)cap_pq_scratch) & 4095ull) != 0ull ||
        (u64)(uintptr_t)cap_pq_scratch + sizeof cap_pq_scratch > G_POOL)
        boot_err_id(17);
#endif
    for (u64 i = 0; i < (u64)sig_cnt; ++i) {
        p64(s1w, 0, i << 8);
        i64 run = kcap3_s1_sig_step(cap_sig_buf, sizeof cap_sig_buf, s1w, sizeof s1w);
        if (run < 0) boot_err_id(-run);
        u64 ed_ok = run == 1 ? (cap_ed25519_verify(s1w + 232, 96, s1w + 48, 40, cap_scratch, sizeof cap_scratch) == 1) : 0;
        u64 pq_ok = 0;
#if CAP_PQ_STAGE1_ACTIVE
        if (ed_ok) {
            (void)kcap3_s1_pq_pack(cap_sig_buf, sizeof cap_sig_buf, s1w, sizeof s1w, cap_pq_msg_and_sig, sizeof cap_pq_msg_and_sig);
            u64 pq_t0 = cap_rdtsc_ser();
            i64 pq_rc = cap_mldsa65_verify(CAP_AOST1_ML_PK, CAP_MLDSA65_PK_BYTES, cap_pq_msg_and_sig,
                                           sizeof cap_pq_msg_and_sig, cap_pq_scratch, sizeof cap_pq_scratch);
            g_pq_verify_cycles += cap_rdtsc_ser() - pq_t0;
            ++g_pq_verify_count;
            memset(cap_pq_msg_and_sig, 0, sizeof cap_pq_msg_and_sig);
            pq_ok = (pq_rc == 0);
        }
#endif
        p64(s1w, 0, 1ull | (i << 8) | (ed_ok << 16) | (pq_ok << 17) | ((u64)CAP_PQ_STAGE1_ACTIVE << 18));
        (void)kcap3_s1_sig_step(cap_sig_buf, sizeof cap_sig_buf, s1w, sizeof s1w);
    }
    if (kkeystore_stage1_verify_sigs(1, (u64)sig_cnt, (u64)CAP_THR_RELEASE, (const u64 *)(s1w + 328),
                                     CAP_PQ_STAGE1_ACTIVE) != 1)
        boot_err_id(g64(s1w, 32) ? 18 : g64(s1w, 40) ? 19 : 20);
    (void)cap_rdtsc_ser;

    u8 pdigs[12 * 32];
    const u8 *const pd_src[12] = {bi->kernel_sha256, CAP_DIGEST_AOSP1, CAP_DIGEST_AOSBS1, CAP_DIGEST_AOSD1,
                                  CAP_DIGEST_AOSH1, CAP_DIGEST_AOSN1, CAP_DIGEST_AOSN1_NEG, CAP_DIGEST_AOSI1,
                                  CAP_DIGEST_AOSI1_NEG, CAP_DIGEST_AOSI1_W1, CAP_DIGEST_AOSI1_MC, CAP_DIGEST_AOSI1_W2};
    for (unsigned i = 0; i < 12; ++i) memcpy(pdigs + i * 32, pd_src[i], 32);
    u64 ba_init[7] = {n1, g64(s1w, 24), CAP_THR_RELEASE, CAP_TRUST_EPOCH, kcs.floor_svn, CAP_DEVICE_CLASS, CAP_TIER};
    memcpy(ba_out, ba_init, sizeof ba_init);
    i64 pm = kcap_boot_s1_ba_all(cap_aosu1_buf, sizeof cap_aosu1_buf, pdigs, sizeof pdigs, (u8 *)ba_out, sizeof ba_out);
    if (pm == -10 || pm == -11) boot_err_id(pm == -10 ? 21 : 22);
    u32 rel_svn = (u32)ba_out[22];
    u64 ksz = ba_out[24], isz = ba_out[25], app_cnt = (u16)ba_out[26];
    if (bi->flags & G_BOOT_INFO_FLAG_TPM) {
#ifdef CAPSTONE_W1_TESTS
        if (bi->test_mode == 2106ull) boot_err_id(53);
#endif
        const char *te = "ERR_TPM_FAULT", *tr = "tpm_init";
        if (ktpm_stage1_init(aosu1_hash, rel_svn, (u8)CAP_PQ_STAGE1_ACTIVE, &te, &tr) != 0) boot_err(te, tr);
        ba_out[10] = kcs.floor_svn = g_tpm_effective_svn;
        kkeystore_init_root(rel_svn);
#ifdef CAPSTONE_W1_TESTS
        if (bi->test_mode >= 203ull && bi->test_mode <= 205ull) ktpm_run_w1_test(bi->test_mode, aosu1_hash, rel_svn);
        if (bi->test_mode >= 2100ull && bi->test_mode <= 2105ull) kkeystore_run_v21_test(bi->test_mode - 2000ull, rel_svn);
        if (g_v21_reg_id == 1) kkeystore_run_v21_genesis_crash_setup(rel_svn);
        else if (g_v21_reg_id == 2) kkeystore_run_v21_gen1_sb_crash_setup(rel_svn);
        else if (g_v21_reg_id == 3) kkeystore_run_v21_test(106ull, rel_svn);
#endif
    }
    if (rel_svn < kcs.floor_svn) {
        cap_emit_log(0, rel_svn, kcs.floor_svn, 0, 0, 0, 0);
        boot_err_id(23);
    }
    if (cap_ba_release_admit(ba_out, 144) != 1) boot_err_id(24);
    if (pm == -1 || pm == -2) boot_err_id(pm == -1 ? 25 : 26);
    afs_boot_verify_policy(cap_aosu1_buf + 131, cap_aosu1_buf + 163);
    if (pm < 0) boot_err_id(27);
    u64 bcfg[16] = {n1, ksz, isz, CAP_SLOT_A_CAP - (u64)pb, sizeof cap_verify_buf, (u64)pm, rel_svn};
    i64 bc_rc = kcap3_s1_boot_cfg((u8 *)&kcs, sizeof kcs, cap_aosu1_buf, sizeof cap_aosu1_buf, (u8 *)bcfg, sizeof bcfg);
    if (bc_rc < 0) boot_err_id(-bc_rc);
    g_wave3_mode = (int)bcfg[9];
    g_neg_probe_mode = (int)bcfg[10];
    i64 batched = (i64)bcfg[7];
    if (!blk_read_slot_bytes((u64)pb + ksz, bcfg[8], cap_verify_buf)) boot_err_id(28);
    stage1_verify_elf(cap_verify_buf, isz, cap_aosu1_buf + 91, DOM_INIT, 47);

    u64 bs[6] = {0};
    i64 ap = 389;
    for (u64 i = 0; i < app_cnt; ++i) {
        ap = kcap_boot_s1_bundle_op(cap_aosu1_buf, sizeof cap_aosu1_buf, (u8 *)(bs + 1), 40, 0, ap);
        if (ap < 0) boot_err_id(29);
        const u8 *bbuf = batched ? (cap_verify_buf + (bs[4] - ksz)) : cap_verify_buf;
        if (!batched && !blk_read_slot_bytes((u64)pb + bs[4], bs[5], cap_verify_buf)) boot_err_id(30);
        u8 bh[216];
        i64 bpr = kcap_boot_s1_bundle_op(bbuf, (i64)bs[5], bh, 152, 1, (i64)bs[5]);
        if (bpr < 0) boot_err_id(kcap3_stage1_err_map(1, bpr));
        u64 a1len = g64(bh, 0), entsz = g64(bh, 16);
        if (cap_sha256(bbuf + 4, (i64)a1len, bh + 152, 32, cap_scratch, 512) != 0) boot_err_id(34);
        i64 bdom = kcap3_s1_bundle_match(bh, sizeof bh, cap_aosu1_buf, sizeof cap_aosu1_buf, (u8 *)bs, sizeof bs);
        if (bdom < 0) boot_err_id(-bdom);
        stage1_verify_elf(bbuf + 4 + a1len, entsz, bh + 24, (u32)bdom, 50);
    }

    if (bi->flags & G_BOOT_INFO_FLAG_TPM) kkeystore_stage1_preload_r3();
    if (capstone_blk_reset_sync(500) != 0) boot_err_id(38);
    u64 iop = 3ull;
    if (kcap3_spawn_caps_op(caps_all, sizeof caps_all, objs, OBJS_LEN, (const u8 *)&iop, sizeof iop) != 0)
        panic("capstone obj");
    (void)kcap2_stage1_reset_tables(g_cap32_tbl, sizeof g_cap32_tbl, (u8 *)g_consent_bind, sizeof g_consent_bind,
                                    (u8 *)g_consent_tickets, sizeof g_consent_tickets);
    g_live_egress_epoch = 1;
    g_space_epoch[1] = g_space_epoch[2] = g_space_epoch[3] = 2;
    if (kcs.wave2_mode) {
        if (!capstone_gpu_boot_init()) boot_err_id(39);
        capstone_inp_boot_init();
    }
    if (g_wave3_mode) netbroker_boot_init();
    cap_emit_log(1, kcs.aosu1_svn, kcs.floor_svn, app_cnt, kcs.multi_caller, 0, 0);
#if CAP_PQ_STAGE1_ACTIVE
    cap_emit_log(2, g_pq_verify_cycles, g_pq_verify_count, (bi->flags & G_BOOT_INFO_FLAG_TPM) ? 1ull : 0ull, 0, 0, 0);
#endif
#ifdef CAPSTONE_W1_TESTS
    i64 tm_kind = kcap_test_leaf_route_mode((i64)bi->test_mode);
    if (tm_kind == 3) capstone_run_w3_test(bi->test_mode);
    if (tm_kind == 2) capstone_run_w2_test(bi->test_mode);
    if (tm_kind == 4) g_test_afs_picker_bump = 1;
    if (tm_kind == 5) capstone_run_afs_test(bi->test_mode);
    if (tm_kind == 1) capstone_run_w1_test(bi->test_mode);
#else
    if ((bi->test_mode >= 132 && bi->test_mode <= 299) || bi->test_mode >= 2100) boot_err_id(40);
#endif

    kcs.b1_stage1_done_ns = clock_ns();
    i64 init_h = spawn_from_snapshot(DOM_INIT, -1);
    if (init_h < 0) boot_err_id(41);
    kcs.init_slot = (i64)((u64)init_h >> 52);

    u32 all = (1u << ncpu) - 1;
    p64(st, ST_STOP, 0);
    if (ncpu > 1) sched_start_aps(all & ~1u, lapic_khz);
    (void)kc3_kern_lapic_op(LAPIC, LAPIC_LEN, (u8 *)percpu, sizeof percpu, 2, (i64)lapic_khz);
#ifdef CAPSTONE_W1_TESTS
    _Static_assert(CAP_BLK == 2 && BLK_OP_INIT == 9 && offsetof(struct dom, cr3) == 32 &&
                       offsetof(struct dom, active_syscalls) == 416,
                   "V2.1 test ABI mismatch");
    u64 vt[12] = {(bi->flags & G_BOOT_INFO_FLAG_TPM) ? (u64)g_v21_reg_id : 0ull};
#endif
    u64 t0 = rdtsc(), max_run = 30000ull * tsc_khz;
    __asm__ volatile("cli" ::: "memory");
    (void)ipi_send(LAPIC, LAPIC_LEN, 0, 0x4000 | VEC_KICK);
    while (!__atomic_load_n(&kcs.init_done, __ATOMIC_ACQUIRE)) {
        while (capstone_reaper_step() || (g_wave3_mode && netbroker_step())) {}
#ifdef CAPSTONE_W1_TESTS
        if (vt[0] >= 4 && vt[0] <= 6) v21_loop_hook(vt);
#endif
        if (__atomic_load_n(&kcs.init_done, __ATOMIC_ACQUIRE)) break;
        if (rdtsc() - t0 > max_run) {
            print("CAPSTONE_TIMEOUT\n");
            kcs.init_exit_code = 1;
            break;
        }
        __asm__ volatile("sti; hlt; cli" ::: "memory");
    }
#ifdef CAPSTONE_W1_TESTS
    if (vt[0] >= 4 && vt[0] <= 6) v21_run_post_tests(vt);
#endif
    __atomic_store_n((u64 *)(st + ST_STOP), 1, __ATOMIC_RELEASE);
    if (ncpu > 1) (void)sched_stop_aps(all & ~1u);
    while (capstone_reaper_step()) {}
    if (kcs.init_exit_code != 0) cap_emit_log(3, (u64)kcs.init_exit_code, 0, 0, 0, 0, 0);
#ifdef CAPSTONE_W1_TESTS
    if (bi->test_mode == 207) {
        u64 p207[3] = {7, g_test_afs_picker_reqs, g_test_afs_picker_bump == 2 ? 1u : 0u};
        v21_emit_fmt(p207, sizeof p207);
    }
#endif
    cap_emit_log(4, g_max_vcpu_tsc_skew_us, g_max_vcpu_tsc_rtt_us, __atomic_load_n(&kcs.b1_logged, __ATOMIC_ACQUIRE),
                 (u64)kcs.b1_s1_us, (u64)kcs.b1_sp_us, (u64)kcs.b1_ff_us);
    poweroff(kcs.init_exit_code != 0);
}
