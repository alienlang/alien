/* AlienOS Capstone Wave-1 Kernel Core: Boot Stage 1 verified loader, certified domain spawn,
 * FloorPort anti-rollback, Dekker SYS_SVC_READY, IpcDesc32 + ReplyTicket IPC with lazy U_MOVE,
 * and Two-Cut SMP Quiescence Reaper. */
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

struct cap_snapshot {
    int valid;
    u32 dom_id;
    u64 len;
    u64 nframes;
    u64 frames[CAP_MAX_SNAP_FRAMES];
};

struct reaper_item {
    u32 slot;
    u32 res;
    u64 dom_gen;
};

/* ---- Capstone global state ---- */
volatile u32 lifecycle_lock, permit_lock, prov_lock, shoot_lock;
static volatile u32 g_health_state = HEALTH_NOT_READY;
static volatile u32 g_health_dirty;
static volatile u64 g_svc_inval_epoch;
u64 g_boot_id = 1;
static u64 g_next_dom_gen;
u64 g_next_reply_tok;
static u32 g_aosu1_svn;
static u32 g_floor_svn;
static int g_multi_caller;
static int g_wave2_mode;
static volatile u32 g_last_pic_exit_status;
int g_wave3_mode;
int g_neg_probe_mode;
static int g_init_slot = -1;
static volatile int g_init_done;
static volatile int g_init_exit_code;
static u64 g_b1_boot_ns, g_b1_stage1_done_ns, g_b1_spawn_done_ns;
static int g_b1_seen_client, g_b1_logged;
static i64 g_b1_s1_us = -1, g_b1_sp_us = -1, g_b1_ff_us = -1;

/* Wave-2 Cap32, ConsentTicket, ConsentBindTable & SpaceEpoch state (all under PermitLock IRQ-save). */
u8 g_cap32_tbl[CAP32_LEN] __attribute__((aligned(64)));
struct consent_bind g_consent_bind[32];
static struct consent_ticket g_consent_tickets[CONSENT_TICKET_CAP];
static u64 g_next_consent_tid;
u64 g_live_egress_epoch = 1;
static u32 g_ev_m_gen = 1;
u64 g_space_epoch[4] = {0, 2, 2, 2};
static u64 g_space_mut_owner_gen[4];
u8 g_space_needs_reconcile[4];
#ifdef CAPSTONE_W1_TESTS
static int g_test_svc_ready_kill_slot = -1;
static int g_test_svc_ready_post_store_kill_slot = -1;
static int g_test_revoke_before_step3 = -1;
static int g_test_spawn_parked = 0;
static int g_test_spawn_cut1_kill_slot = -1;
static u32 g_test_files_cut_flush; /* AlienFS test-only: kill Files at its Nth OP_BLK_FLUSH submission */
static u32 g_test_files_fail_flush; /* AlienFS test-only: refuse Files' Nth OP_BLK_FLUSH submission (failed flush) */
static u32 g_test_files_cut_mask;   /* AlienFS test-only: 0x100 | durable-sector mask applied by the VMM at the cut */
static u32 g_test_v21_ks_cut_op;    /* V2.1 test-only: kill Files on next SYS_KEYSTORE_OP matching this op */
static u32 g_test_v21_ks_fail_op;   /* V2.1 test-only: fail Files' next SYS_KEYSTORE_OP matching this op (AOS_EIO) */
static int g_test_afs_bump_writer;  /* AlienFS test-only: raise the writer's class high-water mark inside BEGIN */
static int g_test_afs_expire_after_end; /* AlienFS test-only: expire the mutation ticket right after END binds it */
static int g_test_afs_picker_bump;      /* AlienFS test-only: 1 = move the Space-2 epoch at Display's 2nd picker page */
static u32 g_test_afs_picker_reqs;     /* AlienFS test-only: Display picker requests seen */
static volatile int g_test_afs_cut1_pause;   /* AlienFS test-only: 2-vCPU Cut-1 vs publication race barrier */
static volatile int g_test_afs_cut1_entered; /* AlienFS test-only: incremented inside the publication pause window */
static volatile int g_test_afs_cut1_slot = -1; /* AlienFS test-only: Files slot released on vCPU 1 once entered */
static volatile int g_test_recv_ser_slot = -1; /* AlienFS test-only: Files slot kicked while sched_lock is held */
static u32 g_test_recv_held_bits;              /* AlienFS test-only: gate/map/fold sched_lock & unhalted witness */
static volatile u64 g_test_sched_lock_seq;     /* AlienFS test-only: monotonic sched_lock release counter */
static u64 g_test_recv_seq_gate, g_test_recv_seq_map, g_test_recv_seq_fold;
static inline void test_spin_unlock(volatile u32 *l) {
    if (l == &sched_lock) __atomic_add_fetch(&g_test_sched_lock_seq, 1, __ATOMIC_RELAXED);
    spin_unlock(l);
}
static inline void test_spin_unlock_irqrestore(volatile u32 *l, u64 rf) {
    if (l == &sched_lock) __atomic_add_fetch(&g_test_sched_lock_seq, 1, __ATOMIC_RELAXED);
    spin_unlock_irqrestore(l, rf);
}
#define spin_unlock(l) test_spin_unlock(l)
#define spin_unlock_irqrestore(l, rf) test_spin_unlock_irqrestore((l), (rf))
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
static int g_test_spawn_saw_dying_before_inval = 0;
static volatile int g_b3_pf_watch_slot = -1;
static volatile u64 g_b3_pf_start_ns = 0;
static void cut1_end_locked(unsigned d, int why, int code);
#endif

static struct cap_snapshot g_snaps[CAP_MAX_SNAPS];
struct reply_ticket g_tickets[REPLY_TICKET_CAP];
u64 g_ticket_slot_ep[REPLY_TICKET_CAP];

static struct reaper_item g_reaper_q[CAP_REAPER_Q_CAP];
static volatile u32 g_reaper_head, g_reaper_tail;
static volatile u32 g_reaper_lock;
static volatile int g_deferred_files_slot = -1;
static volatile u64 g_deferred_files_requeue_gen = 0;
static void capstone_blk_clear_r3_inflight_locked(int invalidate);

#ifdef CAPSTONE_W1_TESTS
static i64 g_v21_reg_id;
static volatile int g_v21_init_saw_files_ready;
static volatile int g_test_force_tlb_fail;

static void capstone_read_reg_tag(void) {
    u8 tag[48];
    u32 n = 0;
    g_v21_reg_id = 0;
    if ((uk_in8(0x3fd) & 1) == 0) return;
    u8 c0 = (u8)uk_in8(0x3f8);
    if (c0 != 'v') return;
    tag[n++] = c0;
    while (n + 1u < sizeof tag && (uk_in8(0x3fd) & 1) != 0) {
        u8 ch = (u8)uk_in8(0x3f8);
        if (ch == '\n' || ch == '\r' || ch == '\0') break;
        tag[n++] = ch;
    }
    tag[n] = 0;
    g_v21_reg_id = kcap_test_leaf_reg_tag_id(tag, sizeof tag);
}
#endif

/* Non-DMA .bss scratch & verification buffers (outside G_DMA). */
static u8 cap_verify_buf[CAP_MAX_ELF_BYTES + 4100];
static u8 cap_aosu1_buf[65608];
static u8 cap_sig_buf[55296];
static u8 cap_scratch[8192];
static u8 cap_aosc_buf[8192];
#if CAP_PQ_STAGE1_ACTIVE
static u8 cap_pq_msg_and_sig[4 + 40 + 3309];
static u64 g_pq_verify_cycles;
static u64 g_pq_verify_count;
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
static void cap_zero_bytes(void *p, u64 n) {
    memset(p, 0, (size_t)n);
}

static inline u8 *pa_ptr(u64 pa) { return (u8 *)(uintptr_t)pa; }
static inline u8 *caps_of(unsigned d) { return caps_all + d * CAPS_DOM; }

static inline u32 floor_rd32(u32 off) { return *(volatile u32 *)(uintptr_t)(G_FLOOR_MMIO + off); }
static inline void floor_wr32(u32 off, u32 v) { *(volatile u32 *)(uintptr_t)(G_FLOOR_MMIO + off) = v; }

static _Noreturn void boot_err(const char *err, const char *reason) {
    print("CAPSTONE_BOOT_ERR err=");
    print(err);
    print(" reason=");
    print(reason);
    print("\n");
    poweroff(1);
}

static int mem_eq(const u8 *a, const u8 *b, u64 n) {
    return kcap_leaf_ct_mem_eq(a, (i64)n, b, (i64)n, (i64)n) == 1;
}

int cap_mem_eq(const u8 *a, const u8 *b, u64 n) { return mem_eq(a, b, n); }

#define CAP_SHOOT_TIMEOUT_NS 1000000000ull /* acknowledged-shootdown deadline (wall clock, survives vCPU preemption) */

/* Acknowledged TLB shootdown of `va` on the sibling CPUs in `mask` (no spinlock held by the caller). Interrupts stay
 * enabled while shoot_lock is contended and while the acknowledgements are awaited, so two CPUs shooting at once
 * always acknowledge each other; the wait is bounded by a wall-clock deadline rather than a poll count, so a sibling
 * vCPU preempted by the host is not mistaken for a stuck one. Returns >= 0 when every target acknowledged, else -1. */
i64 cap_tlb_shoot_sync(u32 mask, u64 va) {
    u64 rfl;
    __asm__ volatile("pushfq; pop %0" : "=r"(rfl));
    __asm__ volatile("sti" ::: "memory");
    spin_lock(&shoot_lock);
    i64 seq = tlb_shoot(mbox, MBOX_LEN, LAPIC, LAPIC_LEN, (i64)mask, (i64)va);
    i64 tw = -1;
    if (seq >= 0) {
        u64 deadline = clock_ns() + CAP_SHOOT_TIMEOUT_NS;
        do {
            tw = tlb_wait(mbox, MBOX_LEN, (i64)mask, seq, 200000);
        } while (tw < 0 && clock_ns() < deadline);
    }
    spin_unlock(&shoot_lock);
    if (!(rfl & 0x200ull)) __asm__ volatile("cli" ::: "memory");
    return tw;
}

static u16 rd_u16(const u8 *p, u64 off) { return (u16)(p[off] | ((u16)p[off + 1] << 8)); }
u16 cap_rd_u16(const u8 *p, u64 off) { return rd_u16(p, off); }

static int dom_is_live_slot(unsigned s) {
    return kcore_leaf_dom_table_op((u8 *)doms, sizeof doms, st, ST_LEN, 3, (i64)s) == 1;
}
int cap_dom_is_live_slot(unsigned s) { return dom_is_live_slot(s); }

static int find_live_slot_by_dom_id(u32 dom_id) {
    return (int)kcore_leaf_dom_table_op((u8 *)doms, sizeof doms, st, ST_LEN, 2, (i64)dom_id);
}
int cap_find_live_slot_by_dom_id(u32 dom_id) { return find_live_slot_by_dom_id(dom_id); }

#include "kcapstone_afs.inc"

void cap_merge_prov_locked(unsigned slot, u32 hwm, u32 fhwm, u32 sinks) {
    if (slot >= ST_ND) return;
    if (afs_writer_frozen_locked((int)slot, &doms[slot], hwm, fhwm, sinks & 63u))
        g_afs_resv.prov_broken = 1;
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
                   CAP_MAX_SNAPS == 8u,
               "cap_snapshot ABI mismatch with capstone_kcap_leaves.aln");
static struct cap_snapshot *find_snap(u32 dom_id) {
    i64 i = kcap_leaf_snap_find((const u8 *)g_snaps, sizeof g_snaps, 0, dom_id);
    return i >= 0 ? &g_snaps[i] : 0;
}

/* ---- Bounded non-DMA disk range reader inside Slot A ---- */
static int blk_read_slot_bytes(u64 rel_off, u64 len, u8 *dst) {
    if (len == 0) return 1;
    u64 plan[3];
    if (kcap_leaf_slot_read_step((i64)rel_off, (i64)len, -1, (u8 *)plan, sizeof plan) != 1) return 0;
    u64 cur_sec = plan[0], sec_hi = plan[1], dst_pos = 0;
    while (cur_sec < sec_hi) {
        u64 take = (u64)kcap_leaf_slot_read_step((i64)rel_off, (i64)len, (i64)cur_sec, (u8 *)plan, sizeof plan);
        if (blk_kernel_read_timeout(CAP_SLOT_A_SECTOR + cur_sec, take * 512ull, 500) != 0) return 0;
        if (plan[2] > 0) {
            memcpy(dst + dst_pos, pa_ptr(G_DMA_STAGE) + plan[1], plan[2]);
            dst_pos += plan[2];
        }
        cur_sec += take;
    }
    return dst_pos == len;
}

/* ---- AOSB1 64-ary chunk Merkle CID over non-DMA buffer (4096 B chunks, 4-vCPU parallel >= 16 chunks) ---- */
static int aosb1_merkle_par(const u8 *buf, u64 len, u64 nchunks, u8 (*cids)[32]);
static int aosb1_merkle_cid(const u8 *buf, u64 len, u8 out[32]) {
    static u8 cids[64][32];
    if (len == 0) return cap_aosb1_leaf(buf, 0, out, 32, cap_scratch, 512) == 0;
    u64 nchunks = (len + 4095ull) / 4096ull;
    if (nchunks > 64) return 0; /* every Capstone Wave-1 ELF is <= 64 pages = 256 KiB */
    if (nchunks >= 16 && ncpu > 1) {
        if (!aosb1_merkle_par(buf, len, nchunks, cids)) return 0;
    } else for (u64 i = 0; i < nchunks; ++i) {
        u64 off = i * 4096ull, clen = len - off < 4096ull ? len - off : 4096ull;
        if (cap_aosb1_leaf(buf + off, (i64)clen, cids[i], 32, cap_scratch, 512) != 0) return 0;
    }
    if (nchunks == 1) {
        memcpy(out, cids[0], 32);
        return 1;
    }
    return cap_aosb1_node(cids, (i64)(nchunks * 32ull), out, 32, cap_scratch, 512) == 0;
}

/* ---- Exact rounded non-overlapping PT_LOAD page count check (<= 64 pages) ---- */
static int elf_verify_budget(const u8 *img, u64 len) {
    u64 nload = 0;
    if (dom_elf_plan(img, len, &nload) != 0) return 0;
    i64 ph = elf_hdr_check(img, (i64)len);
    return kcap_leaf_elf_budget_pages(img, (i64)len, ph) == 1;
}

static int store_snapshot(u32 dom_id, const u8 *img, u64 len) {
    i64 idx = kcap_leaf_snap_find((const u8 *)g_snaps, sizeof g_snaps, 1, 0);
    if (idx < 0) return 0;
    struct cap_snapshot *sn = &g_snaps[idx];
    i64 nf = kcap2_snap_op((u8 *)sn, sizeof *sn, (const u8 *)&len, sizeof len, 0, (i64)len);
    if (nf <= 0) return 0;
    for (u64 i = 0; i < (u64)nf; ++i) {
        u64 pa = frame_alloc_raw(SNAP_OWNER);
        if (!pa) return 0;
        u64 take = (u64)kcap2_snap_op((u8 *)sn, sizeof *sn, (const u8 *)&len, sizeof len, 2, (i64)i);
        memcpy(pa_ptr(pa), img + i * PG, take);
        if (take < PG) memset(pa_ptr(pa) + take, 0, PG - take);
        sn->frames[i] = pa;
    }
    u64 meta[2] = {len, (u64)nf};
    return kcap2_snap_op((u8 *)sn, sizeof *sn, (const u8 *)meta, sizeof meta, 1, dom_id) == 1;
}

static void load_snapshot_to_buf(const struct cap_snapshot *sn, u8 *dst) {
    for (u64 i = 0; i < sn->nframes; ++i) {
        u64 take = (u64)kcap2_snap_op((u8 *)sn, sizeof *sn, (const u8 *)&sn->len, sizeof sn->len, 2, (i64)i);
        memcpy(dst + i * PG, pa_ptr(sn->frames[i]), take);
    }
}

/* ---- Service readiness & transitive AOSI1 dependency helpers ---- */
_Static_assert(sizeof(struct cap_svc_desc) == 40 && offsetof(struct cap_svc_desc, dom_id) == 0 &&
                   offsetof(struct cap_svc_desc, role_kind) == 4 && offsetof(struct cap_svc_desc, untrusted) == 5 &&
                   offsetof(struct cap_svc_desc, crit) == 6 && offsetof(struct cap_svc_desc, dep_count) == 7 &&
                   offsetof(struct cap_svc_desc, cap_mask) == 8 && offsetof(struct cap_svc_desc, deps) == 12,
               "cap_svc_desc ABI mismatch with capstone_kcap_leaves.aln / capstone_kcap2_leaves.aln");
static u64 cap_mode_bits(int tpm_on) {
    return (u64)(g_multi_caller ? 1u : 0u) | (u64)(g_wave2_mode ? 2u : 0u) |
           (u64)(g_wave3_mode ? 4u : 0u) | (u64)(g_neg_probe_mode ? 8u : 0u) | (u64)(tpm_on ? 16u : 0u);
}

static int transitive_deps_ready(u32 dom_id, int depth) {
    (void)depth;
    i64 lm = kcore_leaf_dom_table_op((u8 *)doms, sizeof doms, st, ST_LEN, 6, 0);
    return kcap_leaf_transitive_ready((const u8 *)doms, sizeof doms, (const u8 *)CAP_SVC_TABLE,
                                      sizeof CAP_SVC_TABLE, dom_id, lm) == 1;
}

static int all_crit_ready(void) {
    return kcore_leaf_dom_table_op((u8 *)doms, sizeof doms, st, ST_LEN, 5, g_wave2_mode) == 1;
}

/* Clears svc_ready = 0 across dying_dom_id and its transitive dependents via slot-order fixpoint + release fence. */
static void invalidate_dependents_bfs(u32 dying_dom_id) {
    (void)kcap_leaf_dep_bfs_apply((u8 *)doms, sizeof doms, (const u8 *)CAP_SVC_TABLE,
                                  sizeof CAP_SVC_TABLE, dying_dom_id);
    __atomic_thread_fence(__ATOMIC_SEQ_CST);
}

/* ---- Certified domain spawn helper (from non-DMA verified snapshot) ---- */
static u32 svc_ep_slot_for(u32 dep_dom_id) {
    return (u32)kcap_leaf_floor_inp_check(2, dep_dom_id, 0, 0);
}

/* A replacement driver is never rebound to a live Files generation: driver death latches the store fence and revokes
 * that generation's authority, so only a replacement Files (minted at spawn) reaches the new driver. */
static void rebind_files_blk_cap_locked(unsigned blk_slot) {
    int ps = find_live_slot_by_dom_id(DOM_PROBE);
    if (ps >= 0) {
        cap_mint(caps_of((unsigned)ps), CAPS_DOM, objs, OBJS_LEN,
                 (i64)(CAP_EP_BLK_DRV | ((u64)OBJ_DOM(blk_slot) << 32)), AOS_R_SEND);
    }
}

static void cap_scrub_free_batch(const u64 *pas, i64 n, int is_dma) {
    if (n <= 0) return;
    for (i64 i = 0; i < n; ++i)
        if (pas[i]) memset(pa_ptr(pas[i]), 0, PG);
    u64 rf = spin_lock_irqsave(&frame_lock);
    for (i64 i = 0; i < n; ++i)
        if (pas[i]) {
            if (is_dma) dma_free_locked(pas[i]);
            else frame_free_locked(pas[i]);
        }
    spin_unlock_irqrestore(&frame_lock, rf);
}

static void cap_reap_owner_pool(u8 *owners, i64 nf, u64 base, i64 wn, int is_dma) {
    u64 batch[65], cur = 0;
    while (cur < (u64)nf) {
        batch[0] = cur;
        u64 rf = spin_lock_irqsave(&frame_lock);
        i64 np = kcore_leaf_owner_detach_batch(owners, nf, (u8 *)batch, sizeof batch, (i64)base, wn);
        cur = batch[0];
        spin_unlock_irqrestore(&frame_lock, rf);
        if (np <= 0) break;
        cap_scrub_free_batch(batch + 1, np, is_dma);
    }
}

static void as_destroy_capstone(unsigned d, int dma_reset_acked) {
    struct dom *m = &doms[d];
    u64 batch[65];
    u64 rf = spin_lock_irqsave(&frame_lock);
    u64 tables[4] = {m->pml4, m->pdpt, m->pd, m->pt};
    m->pml4 = m->pdpt = m->pd = m->pt = m->cr3 = 0;
    __atomic_store_n(&m->loaded_cpu_mask, 0, __ATOMIC_RELEASE);
    spin_unlock_irqrestore(&frame_lock, rf);
    if (tables[3]) {
        for (u64 pi = 0; pi < 512;) {
            batch[0] = pi;
            batch[1] = d + 1u;
            batch[2] = KERNEL_RECLAIM;
            rf = spin_lock_irqsave(&frame_lock);
            i64 np = kcore_leaf_pt_detach_pool(pa_ptr(tables[3]), PG, frame_owner, sizeof frame_owner, (u8 *)batch, sizeof batch);
            pi = batch[0];
            if (np > 0 && m->pages >= (u64)np) __atomic_sub_fetch(&m->pages, (u64)np, __ATOMIC_RELAXED);
            else if (np > 0) __atomic_store_n(&m->pages, 0, __ATOMIC_RELAXED);
            spin_unlock_irqrestore(&frame_lock, rf);
            cap_scrub_free_batch(batch + 1, np, 0);
        }
    }
    i64 wn = (i64)((d + 1u) | ((u32)KERNEL_RECLAIM << 8));
    cap_reap_owner_pool(frame_owner, sizeof frame_owner, G_POOL, wn, 0);
    if (dma_reset_acked && !capstone_dma_quarantined())
        cap_reap_owner_pool(dma_owner, sizeof dma_owner, G_DMA_USER, wn, 1);
    cap_scrub_free_batch(tables, 4, 0);
}

/* Zero-double-copy ELF mapper directly from verified snapshot frames. */
static i64 dom_elf_map_snapshot(unsigned d, const struct cap_snapshot *sn) {
    if (sn->nframes == 0 || sn->len < 64) return AOS_EINVAL;
    const u8 *hdr = (const u8 *)pa_ptr(sn->frames[0]);
    u64 seg[5];
    i64 ph = kcap_leaf_dom_elf_seg_plan(hdr, PG, -1, (u8 *)seg, sizeof seg) ? elf_hdr_check(hdr, (i64)PG) : -1;
    if (ph <= 0) {
        load_snapshot_to_buf(sn, cap_verify_buf);
        return dom_elf_map(d, cap_verify_buf, sn->len);
    }
    for (i64 i = 0; i < ph; ++i) {
        if (!kcap_leaf_dom_elf_seg_plan(hdr, PG, i, (u8 *)seg, sizeof seg)) continue;
        u64 fo = seg[0], va = seg[1], fsz = seg[2], msz = seg[3];
        i64 flags = (i64)seg[4];
        for (u64 pg = va & ~(PG - 1); pg < va + msz; pg += PG) {
            u64 lo = pg > va ? pg : va, hi = pg + PG < va + fsz ? pg + PG : va + fsz;
            u64 pa = (hi > lo) ? frame_alloc_raw((u8)(d + 1)) : frame_alloc((u8)(d + 1));
            if (!pa) return -13;
            if (hi > lo) {
                u64 dst_off = lo - pg, rem = hi - lo, src_off = fo + (lo - va);
                while (rem > 0) {
                    u64 fi = src_off / PG, foff = src_off % PG;
                    u64 take = PG - foff < rem ? PG - foff : rem;
                    u64 cp[3] = {dst_off | ((dst_off == lo - pg && dst_off > 0) ? (1ull << 32) : 0ull) |
                                     ((rem == take && dst_off + take < PG) ? (1ull << 33) : 0ull),
                                 foff, take};
                    (void)kcap2_snap_copy_page((const u8 *)pa_ptr(sn->frames[fi]), PG, pa_ptr(pa), PG, (const u8 *)cp, sizeof cp);
                    dst_off += take;
                    src_off += take;
                    rem -= take;
                }
            }
            if (upt_map(dom_pt(d), PG, (i64)pg, (i64)pa, flags) != 0) {
                frame_free(pa);
                return -2;
            }
            __atomic_add_fetch(&doms[d].pages, 1, __ATOMIC_RELAXED);
        }
    }
    return 0;
}

static void kick_idle_cpus(void);
static i64 spawn_from_snapshot(u32 dom_id, int parent_slot) {
    struct cap_snapshot *sn = find_snap(dom_id);
    if (!sn) return AOS_EINVAL;
    const struct boot_info_cap *bi_sp = (const struct boot_info_cap *)(uintptr_t)G_BOOT_INFO;
    _Static_assert(sizeof(struct cap_c5_policy_row) == 12 &&
                       offsetof(struct cap_c5_policy_row, has_netbroker_primary) == 6 &&
                       offsetof(struct cap_c5_policy_row, has_netbroker_neg) == 7,
                   "cap_c5_policy_row ABI mismatch with capstone_kcap2_leaves.aln");
    u64 sp[6] = {dom_id, cap_mode_bits((bi_sp->flags & G_BOOT_INFO_FLAG_TPM) != 0),
                 (u64)g_wave3_mode, (u64)g_neg_probe_mode, 0, 0};
    if (kcap2_spawn_plan_all((const u8 *)CAP_SVC_TABLE, sizeof CAP_SVC_TABLE,
                             (const u8 *)CAP_POLICY_C5_SUMMARY, sizeof CAP_POLICY_C5_SUMMARY,
                             (u8 *)sp, sizeof sp) != 0)
        return AOS_EPERM;
    if (find_live_slot_by_dom_id(dom_id) >= 0) return AOS_EBUSY;
    if (dom_id == DOM_FILES) {
        if (__atomic_load_n(&g_deferred_files_slot, __ATOMIC_ACQUIRE) >= 0) return AOS_EBUSY;
        u64 rf_chk = spin_lock_irqsave(&sched_lock);
        i64 files_dying = kcore_leaf_dom_table_op((u8 *)doms, sizeof doms, st, ST_LEN, 4, 0);
        spin_unlock_irqrestore(&sched_lock, rf_chk);
        if (files_dying) return AOS_EBUSY;
    }
    /* Pre-check transitive AOSI1 readiness BEFORE allocating/minting caps. */
    if (dom_id != DOM_INIT && !transitive_deps_ready(dom_id, 0)) return AOS_ESTALE;
    u32 capmask = (u32)sp[0];

    u64 rf = spin_lock_irqsave(&sched_lock);
    int slot = (int)kcore_leaf_dom_table_op((u8 *)doms, sizeof doms, st, ST_LEN, 1, dom_id);
    spin_unlock_irqrestore(&sched_lock, rf);
    if (slot < 0) return AOS_ENOMEM;

    i64 rc = dom_as_create((unsigned)slot) ? 0 : AOS_ENOMEM;
    if (rc == 0) rc = dom_elf_map_snapshot((unsigned)slot, sn) == 0 ? 0 : AOS_ENOMEM;
    for (u64 va = U_STACK_LO; rc == 0 && va < U_STACK_TOP; va += PG)
        if (dom_map_fresh((unsigned)slot, va, 1) != 0) rc = AOS_ENOMEM;
    if (rc != 0) {
        as_destroy_capstone((unsigned)slot, 0);
        rf = spin_lock_irqsave(&sched_lock);
        doms[slot].used = 0;
        spin_unlock_irqrestore(&sched_lock, rf);
        return rc;
    }

    struct dom *m = &doms[slot];
    u64 new_gen = __atomic_add_fetch(&g_next_dom_gen, 1, __ATOMIC_SEQ_CST);
    u64 imeta[8] = {(u64)slot, (u64)(i64)parent_slot, dom_id, sp[1], g_aosu1_svn, sp[2], sp[3], new_gen};
    (void)kcap_leaf_dom_init_spawn((u8 *)doms, sizeof doms, (const u8 *)pa_ptr(sn->frames[0]), PG,
                                   (const u8 *)imeta, sizeof imeta);
    fpu_scrub((unsigned)slot);

    /* Mint manifest-derived capabilities under PermitLock. */
    u64 prf = spin_lock_irqsave(&permit_lock);
    memset(caps_of((unsigned)slot), 0, CAPS_DOM);
    if (obj_init(objs, OBJS_LEN, OBJ_DOM(slot), slot, 8) != 0) panic("capstone dom obj");
    if ((capmask & (1u << CAP_KEYSTORE)) && dom_id == DOM_INIT) kkeystore_bind_init_gen(new_gen);
    u64 mops[22][3] = {{(u64)slot, dom_id, capmask}, {(u64)(i64)parent_slot, sp[4], sp[5]}};
    i64 nm = kcap_leaf_spawn_mint_plan((const u8 *)doms, sizeof doms, st, ST_LEN, (u8 *)mops, sizeof mops);
    for (i64 i = 0; i < nm; ++i)
        cap_mint(caps_of((unsigned)mops[i][0]), CAPS_DOM, objs, OBJS_LEN, (i64)mops[i][1], (i64)mops[i][2]);
    spin_unlock_irqrestore(&permit_lock, prf);

    /* Never acquire FrameLock while holding PermitLock (strict order: FrameLock -> PermitLock). */
    if (dom_id == DOM_NIC_DRV) {
        u64 frf = spin_lock_irqsave(&frame_lock);
        netbroker_nic_set_owner_locked(new_gen);
        spin_unlock_irqrestore(&frame_lock, frf);
    }

    /* Shared atomic publication cut under SchedLock checking full transitive AOSI1 closure. */
    u32 all = (1u << ncpu) - 1;
#ifdef CAPSTONE_W1_TESTS
    int test_cut1_ks = -1;
    u32 test_cut1_prev_st = 0;
    if (g_test_spawn_cut1_kill_slot >= 0) {
        test_cut1_ks = g_test_spawn_cut1_kill_slot;
        g_test_spawn_cut1_kill_slot = -1;
    }
#endif
    rf = spin_lock_irqsave(&sched_lock);
#ifdef CAPSTONE_W1_TESTS
    if (test_cut1_ks >= 0) {
        /* Pause Cut 1 after marking ancestor DS_DYING and BEFORE clearing intermediate files->svc_ready,
         * so the REAL SchedLock publication check below sees DS_DYING with files->svc_ready == 1. */
        test_cut1_prev_st = g32(st, ST_DOM(test_cut1_ks) + D_STATE);
        __atomic_store_n((u32 *)(st + ST_DOM(test_cut1_ks) + D_STATE), DS_DYING, __ATOMIC_SEQ_CST);
    }
#endif
    if (dom_id != DOM_INIT && !transitive_deps_ready(dom_id, 0)) {
#ifdef CAPSTONE_W1_TESTS
        if (test_cut1_ks >= 0) {
            int files_s = find_live_slot_by_dom_id(DOM_FILES);
            if (files_s >= 0 && __atomic_load_n(&doms[files_s].svc_ready, __ATOMIC_SEQ_CST) == 1 &&
                g32(st, ST_DOM(slot) + D_STATE) == DS_FREE)
                g_test_spawn_saw_dying_before_inval = 1;
            /* Complete Cut 1 on the ancestor now that the publication cut itself returned AOS_ESTALE. */
            __atomic_store_n((u32 *)(st + ST_DOM(test_cut1_ks) + D_STATE), test_cut1_prev_st, __ATOMIC_SEQ_CST);
            cut1_end_locked((unsigned)test_cut1_ks, END_FAULT, -1);
        }
#endif
        spin_unlock_irqrestore(&sched_lock, rf);
        /* Clean up minted objects & capabilities so zero stale caps/objs leak on AOS_ESTALE. */
        prf = spin_lock_irqsave(&permit_lock);
        obj_revoke_all(objs, OBJS_LEN, OBJ_DOM(slot));
        (void)kcap_leaf_spawn_abort_caps(caps_all, sizeof caps_all, slot, parent_slot, svc_ep_slot_for(dom_id));
        spin_unlock_irqrestore(&permit_lock, prf);
        as_destroy_capstone((unsigned)slot, 0);
        rf = spin_lock_irqsave(&sched_lock);
        doms[slot].used = 0;
        spin_unlock_irqrestore(&sched_lock, rf);
        return AOS_ESTALE;
    }
#ifdef CAPSTONE_W1_TESTS
    u32 pub_state = g_test_spawn_parked ? DS_BLOCKED : DS_RUNNABLE;
#else
    u32 pub_state = DS_RUNNABLE;
#endif
    (void)kcore_leaf_dom_publish_st(st, ST_LEN, slot, (i64)((u64)all | ((u64)pub_state << 32)), (i64)m->cr3);
    dom_ctx_reset((unsigned)slot);
    spin_unlock_irqrestore(&sched_lock, rf);
    kick_idle_cpus();
    return (i64)(((u64)slot << 52) | (new_gen & ((1ull << 52) - 1)));
}

/* ---- ReplyTicket TTL & expiration helpers ---- */
static u64 ticket_ttl_ns(u32 dst_dom_id, u16 opcode) {
    return (u64)kcap_leaf_ticket_ttl_ns(dst_dom_id, opcode);
}
u64 cap_ticket_ttl_ns(u32 dst_dom_id, u16 opcode) { return ticket_ttl_ns(dst_dom_id, opcode); }

static void wake_slot_under_framelock(unsigned s) {
    u64 srf = spin_lock_irqsave(&sched_lock);
    if (kcap2_slot_state_op((u8 *)doms, sizeof doms, st, ST_LEN, (i64)(s | (3u << 8)))) {
        sched_wake(st, ST_LEN, s);
        kick_idle_cpus();
    }
    spin_unlock_irqrestore(&sched_lock, srf);
}
void cap_wake_slot_under_framelock(unsigned s) { wake_slot_under_framelock(s); }

void capstone_inp_wake_slot(unsigned slot) {
    if (slot >= ST_ND) return;
    u64 srf = spin_lock_irqsave(&sched_lock);
    if (kcap2_slot_state_op((u8 *)doms, sizeof doms, st, ST_LEN, (i64)(slot | (4u << 8)))) {
        sched_wake(st, ST_LEN, slot);
        kick_idle_cpus();
    }
    spin_unlock_irqrestore(&sched_lock, srf);
}

void capstone_timer_tick(void) {
    u64 now = clock_ns();
    u8 scan[72];
    p64(scan, 0, now);
    u64 rf = spin_lock_irqsave(&frame_lock);
    i64 n_exp = kcap_leaf_timer_scan_tickets((u8 *)g_tickets, sizeof g_tickets, (u8 *)g_ticket_slot_ep,
                                             sizeof g_ticket_slot_ep, scan, sizeof scan);
    if (g64(scan, 0) != 0) g_afs_frontier_poison = 1;
    if (n_exp > 0) {
        for (i64 k = 0; k < n_exp; ++k) afs_ticket_expired_framelocked(&g_tickets[scan[8 + k]]);
        i64 lm = kcore_leaf_dom_table_op((u8 *)doms, sizeof doms, st, ST_LEN, 6, 0);
        p64(scan, 0, (u64)n_exp | ((u64)lm << 16));
        u64 wm = (u64)kcap2_timer_apply_expired((u8 *)g_tickets, sizeof g_tickets, (const u8 *)doms, sizeof doms, scan, sizeof scan);
        for (unsigned s = 0; s < ST_ND; ++s)
            if (wm & (1ull << s)) wake_slot_under_framelock(s);
    }
    spin_unlock_irqrestore(&frame_lock, rf);
    if (g_wave3_mode) netbroker_timer_tick(now);
    /* Also wake any domain blocked in SYS_INP_RECV(flags & 1) past its 500 ms deadline. */
    u64 im = (u64)kcap_leaf_inp_expired_mask((const u8 *)doms, sizeof doms, (i64)now);
    for (unsigned s = 0; s < ST_ND; ++s)
        if (im & (1ull << s)) capstone_inp_wake_slot(s);
}

/* ---- Two-Cut SMP Quiescence Reaper ---- */
_Static_assert(sizeof(struct reaper_item) == 16 && offsetof(struct reaper_item, dom_gen) == 8 &&
                   CAP_REAPER_Q_CAP == 32u,
               "reaper_item ABI mismatch with capstone_kcap_leaves.aln");
static void enqueue_reaper(unsigned slot, u64 dom_gen) {
    u8 qm[24];
    u64 rf = spin_lock_irqsave(&g_reaper_lock);
    p32(qm, 0, g_reaper_head);
    p32(qm, 4, g_reaper_tail);
    p32(qm, 8, slot);
    p64(qm, 16, dom_gen);
    if (kcap_leaf_reaper_q_op((u8 *)g_reaper_q, sizeof g_reaper_q, qm, sizeof qm, 0) != 0) {
        spin_unlock_irqrestore(&g_reaper_lock, rf);
        panic("capstone reaper queue overflow");
    }
    __atomic_store_n(&g_reaper_tail, g32(qm, 4), __ATOMIC_RELEASE);
    spin_unlock_irqrestore(&g_reaper_lock, rf);
    kick_cpu(0);
}

static void cut1_end_locked(unsigned d, int why, int code) {
    if (!kcap_leaf_cut1_begin((u8 *)doms, sizeof doms, st, ST_LEN, (i64)d,
                              (i64)((u64)(u32)why | ((u64)(u32)code << 32))))
        return;
    __atomic_thread_fence(__ATOMIC_SEQ_CST);
    u64 cm[4] = {d, (u64)(u32)why, (u64)(u32)code, (u64)(i64)g_init_slot};
    (void)kcap2_cut1_classify((const u8 *)doms, sizeof doms, (const u8 *)CAP_SVC_TABLE, sizeof CAP_SVC_TABLE,
                              (u8 *)cm, sizeof cm);
    u32 did = (u32)cm[0], fl = (u32)cm[1];
    if (fl & 8u) __atomic_store_n(&g_last_pic_exit_status, (u32)cm[3], __ATOMIC_RELEASE);
    if (((const struct boot_info_cap *)(uintptr_t)G_BOOT_INFO)->flags & G_BOOT_INFO_FLAG_TPM)
        kkeystore_on_dom_cut1(did, doms[d].dom_gen);
    invalidate_dependents_bfs(did);
    afs_cut1_halt(d, did);
    __atomic_add_fetch(&g_svc_inval_epoch, 1, __ATOMIC_SEQ_CST);
    if (fl & 1u) {
        u32 cur_h = __atomic_load_n(&g_health_state, __ATOMIC_SEQ_CST);
        if (cur_h == HEALTH_ADVANCING) __atomic_store_n(&g_health_dirty, 1, __ATOMIC_SEQ_CST);
        else if ((cur_h == HEALTH_NOT_READY || cur_h == HEALTH_LIVE) &&
                 !__atomic_compare_exchange_n(&g_health_state, &cur_h, HEALTH_INVALIDATED, 0, __ATOMIC_SEQ_CST,
                                              __ATOMIC_SEQ_CST) &&
                 cur_h == HEALTH_ADVANCING)
            __atomic_store_n(&g_health_dirty, 1, __ATOMIC_SEQ_CST);
    }
    enqueue_reaper(d, doms[d].dom_gen);
    if (fl & 2u) cap_emit_log(5, did, (u64)why, (u64)code, 0, 0, 0);
    if (fl & 4u) {
        g_init_exit_code = (int)cm[2];
        __atomic_store_n(&g_init_done, 1, __ATOMIC_RELEASE);
        __atomic_store_n((u64 *)(st + ST_STOP), 1, __ATOMIC_RELEASE);
        for (unsigned k = 0; k < ncpu; ++k) kick_cpu(k);
    }
}

void capstone_cut1_fault(u64 *f, unsigned c, u64 vec) {
#ifdef CAPSTONE_W1_TESTS
    /* Calibrate AP rdtsc() into BSP's TSC frame using the min-RTT boot probe offset. */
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

#ifdef CAPSTONE_W1_TESTS
volatile int g_lifecycle_lock_owner = -1;
static inline void cap_lc_lock(void) {
    spin_lock(&lifecycle_lock);
    __atomic_store_n(&g_lifecycle_lock_owner, (int)cpu_id(), __ATOMIC_RELEASE);
}
static inline void cap_lc_unlock(void) {
    __atomic_store_n(&g_lifecycle_lock_owner, -1, __ATOMIC_RELEASE);
    spin_unlock(&lifecycle_lock);
}
#else
static inline void cap_lc_lock(void) { spin_lock(&lifecycle_lock); }
static inline void cap_lc_unlock(void) { spin_unlock(&lifecycle_lock); }
#endif

static u32 cap_slot_on_cpu_mask(unsigned slot, u64 dying_cr3, int kick) {
    u32 mask = (u32)kcap_leaf_slot_on_cpu_mask(st, ST_LEN, (const u8 *)percpu, sizeof percpu, slot, (i64)dying_cr3) &
               ((1u << ncpu) - 1u);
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

static int capstone_try_finish_deferred_files(void) {
    /* Opus M-2 + R2 M1: read (g_deferred_files_slot, g_deferred_files_requeue_gen) atomically under
     * lifecycle_lock so APs never observe slot >= 0 with requeue_gen == 0 for a quarantined slot,
     * and never release a quarantined slot from the ks_did == 2 post-Cut-2 cleanup path. */
    cap_lc_lock();
    int df = __atomic_load_n(&g_deferred_files_slot, __ATOMIC_ACQUIRE);
    u64 rgen = __atomic_load_n(&g_deferred_files_requeue_gen, __ATOMIC_ACQUIRE);
    if (rgen != 0ULL && df < 0) {
        __atomic_store_n(&g_deferred_files_requeue_gen, 0ULL, __ATOMIC_RELEASE);
        rgen = 0ULL;
    }
    cap_lc_unlock();
    if (rgen != 0ULL && df >= 0) {
        if (!cap_slot_is_quiescent((unsigned)df, doms[(unsigned)df].cr3, 1)) return 0;
        cap_lc_lock();
        if (__atomic_load_n(&g_deferred_files_slot, __ATOMIC_ACQUIRE) == df &&
            __atomic_load_n(&g_deferred_files_requeue_gen, __ATOMIC_ACQUIRE) == rgen) {
            __atomic_store_n(&g_deferred_files_slot, -1, __ATOMIC_RELEASE);
            __atomic_store_n(&g_deferred_files_requeue_gen, 0ULL, __ATOMIC_RELEASE);
            doms[(unsigned)df].quarantined = 0;
            enqueue_reaper((unsigned)df, rgen);
            cap_lc_unlock();
            return 2;
        }
        cap_lc_unlock();
        return 0;
    }
    /* Opus M-3: run kkeystore_reap_step() (including TPM CRB AOSK abort) strictly OUTSIDE lifecycle_lock! */
    int ks_did = kkeystore_reap_step();
    if (ks_did == 2) {
        cap_lc_lock();
        int df2 = __atomic_load_n(&g_deferred_files_slot, __ATOMIC_ACQUIRE);
        if (df2 >= 0 && __atomic_load_n(&g_deferred_files_requeue_gen, __ATOMIC_ACQUIRE) == 0ULL &&
            doms[(unsigned)df2].quarantined == 0) {
            __atomic_store_n(&g_deferred_files_slot, -1, __ATOMIC_RELEASE);
            cap_free_slot_schedlocked((unsigned)df2);
        }
        cap_lc_unlock();
    }
    return ks_did;
}

static void reaper_expire_callee_framelocked(u32 dying_id, u64 dying_gen) {
    i64 lm = kcore_leaf_dom_table_op((u8 *)doms, sizeof doms, st, ST_LEN, 6, 0);
    u64 meta[3] = {dying_id, dying_gen, (u64)lm};
    u64 wm = (u64)kcap2_reaper_expire_callee_mask((u8 *)g_tickets, sizeof g_tickets, (const u8 *)doms, sizeof doms,
                                                  (const u8 *)meta, sizeof meta);
    for (unsigned s = 0; s < ST_ND; ++s)
        if (wm & (1ull << s)) wake_slot_under_framelock(s);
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

int capstone_reaper_step(void) {
    int ks_did = capstone_try_finish_deferred_files();
    u8 qm[24];
    u64 qrf = spin_lock_irqsave(&g_reaper_lock);
    p32(qm, 0, g_reaper_head);
    p32(qm, 4, g_reaper_tail);
    i64 popped = kcap_leaf_reaper_q_op((u8 *)g_reaper_q, sizeof g_reaper_q, qm, sizeof qm, 1);
    if (popped != 1) {
        spin_unlock_irqrestore(&g_reaper_lock, qrf);
        /* M-1: return 1 ONLY when deferred files Cut-2 made progress (ks_did == 2);
         * return 0 when ks_did == 1 (waiting on g_r3_inflight_writes / mutex) so BSP
         * yields to sti;hlt and delivers VirtIO-Blk IOAPIC IRQs on CPU 0! */
        return (ks_did == 2) ? 1 : 0;
    }
    g_reaper_head = g32(qm, 0);
    spin_unlock_irqrestore(&g_reaper_lock, qrf);

    unsigned slot = g32(qm, 8);
    u64 dying_gen = g64(qm, 16);
    u32 dying_id = doms[slot].dom_id;
    int is_blk_drv = (dying_id == DOM_BLK_DRV);
    int is_nic_drv = (dying_id == DOM_NIC_DRV);

    /* Cut 2 Step 1: close IPC, release requester tickets, close HW driver under FrameLock IRQ-save. */
    u64 rf = spin_lock_irqsave(&frame_lock);
    u8 rt[64];
    p64(rt, 0, slot);
    p64(rt, 8, dying_id);
    p64(rt, 16, dying_gen);
    i64 nrt = kcap2_reaper_step1_tickets((u8 *)doms, sizeof doms, (const u8 *)g_tickets, sizeof g_tickets, rt, sizeof rt);
    for (i64 k = 0; k < nrt; ++k) {
        unsigned i = rt[k];
        if (afs_reap_ticket_framelocked(&g_tickets[i], dying_id)) continue;
        g_tickets[i].state = TICKET_FREE;
        g_ticket_slot_ep[i]++;
    }
    if (is_blk_drv) afs_blk_reset_framelocked(dying_gen);
    if (is_blk_drv) capstone_blk_close_locked(dying_gen);
    if (is_nic_drv) netbroker_nic_close_locked(dying_gen);
    spin_unlock_irqrestore(&frame_lock, rf);

    /* Wait <= 500 ms for CPU/CR3 switch (actual percpu[c].cr3), active_syscalls == 0, and ipc_in_flight == 0. */
    u64 dying_cr3 = doms[slot].cr3, t0 = rdtsc(), lim = 500ull * tsc_khz;
    int quiesced = 1;
    (void)cap_slot_on_cpu_mask(slot, dying_cr3, 1);
    while (!cap_slot_is_quiescent(slot, dying_cr3, 0)) {
        if (rdtsc() - t0 > lim) {
            quiesced = 0;
            break;
        }
        __asm__ volatile("pause" ::: "memory");
    }

    /* TLB shootdown across sibling CPUs with interrupts enabled around tlb_wait. */
    int tlb_failed = 0;
#ifdef CAPSTONE_W1_TESTS
    if (quiesced && __atomic_exchange_n(&g_test_force_tlb_fail, 0, __ATOMIC_ACQ_REL)) {
        quiesced = 0;
        tlb_failed = 1;
    } else
#endif
    if (quiesced && ncpu > 1) {
        unsigned c0 = cpu_id();
        int prev_tmr = __atomic_exchange_n(&percpu[c0].timer_on, 0, __ATOMIC_ACQ_REL);
        u32 mask = ((1u << ncpu) - 1u) & ~(1u << c0);
        i64 tw = cap_tlb_shoot_sync(mask, U_LO);
        __atomic_store_n(&percpu[c0].timer_on, prev_tmr, __ATOMIC_RELEASE);
        if (tw < 0) {
            print("CAPSTONE_TLB_WAIT_TIMEOUT tlb_wait\n");
            quiesced = 0;
            tlb_failed = 1;
        }
    }

    i64 pf = kcap2_reaper_phase_flags((u8 *)doms, sizeof doms, (i64)slot,
                                      (i64)(((const struct boot_info_cap *)(uintptr_t)G_BOOT_INFO)->flags |
                                            ((u64)(quiesced ? 1u : 0u) << 32)));
    if (!(pf & 64)) {
        if (pf & 16) {
            u64 qrf = spin_lock_irqsave(&frame_lock);
            u64 qprf = spin_lock_irqsave(&permit_lock);
            cap_afs_fence_death_locked(slot, dying_id, dying_gen);
            spin_unlock_irqrestore(&permit_lock, qprf);
            spin_unlock_irqrestore(&frame_lock, qrf);
        }
        if (pf & 4) {
            if (pf & 32) (void)kkeystore_on_dom_cut2(DOM_FILES, dying_gen);
            rf = spin_lock_irqsave(&frame_lock);
            reaper_expire_callee_framelocked(dying_id, dying_gen);
            spin_unlock_irqrestore(&frame_lock, rf);
            if (!tlb_failed) {
                cap_lc_lock();
                __atomic_store_n(&g_deferred_files_requeue_gen, dying_gen, __ATOMIC_RELEASE);
                __atomic_store_n(&g_deferred_files_slot, (int)slot, __ATOMIC_RELEASE);
                cap_lc_unlock();
            }
        }
        if (pf & 2) netbroker_nic_cut2_post(slot, dying_gen, 0);
        if (pf & 1) (void)cap_reaper_reset_blk(1, dying_id, dying_gen);
        return 1;
    }

    /* Cut 2 Step 2: LifecycleLock -> fpu_scrub -> PermitLock authoritative re-clear & obj_revoke_all. */
    cap_lc_lock();
    fpu_scrub(slot);
    u64 s2rf = spin_lock_irqsave(&frame_lock); /* the store-fence latch below needs frame_lock -> permit_lock */
    u64 prf = spin_lock_irqsave(&permit_lock);
    invalidate_dependents_bfs(dying_id);
    obj_revoke_all(objs, OBJS_LEN, OBJ_DOM(slot));
    memset(caps_of(slot), 0, CAPS_DOM);
    if (pf & 8) {
        obj_revoke_all(objs, OBJS_LEN, OBJ_GPU);
        obj_revoke_all(objs, OBJS_LEN, OBJ_INP);
        g_ev_m_gen++;
    }
    u64 rev_mask = (u64)kcap_leaf_reaper_revoke_consent((u8 *)g_consent_tickets, sizeof g_consent_tickets,
                                                        (u8 *)g_consent_bind, sizeof g_consent_bind,
                                                        dying_id, (i64)dying_gen);
    for (unsigned s = 0; s < 32; ++s)
        if (rev_mask & (1ull << s)) (void)cap32_revoke_slot(g_cap32_tbl, CAP32_LEN, (i64)s);
    /* Files death fences all three Spaces; a driver death revokes the live Files generation's store authority. */
    cap_afs_fence_death_locked(slot, dying_id, dying_gen);
    spin_unlock_irqrestore(&permit_lock, prf);
    spin_unlock_irqrestore(&frame_lock, s2rf);

    /* Cut 2 Step 3: HW driver reset / display emergency overlay takeover & callee ticket fault expiry. */
    int dma_reset_acked = 0;
    if (pf & 1) {
        capstone_blk_clear_owner(slot);
        dma_reset_acked = cap_reaper_reset_blk(0, dying_id, dying_gen);
    }
    if (pf & 2) netbroker_nic_cut2_post(slot, dying_gen, 1);
    capstone_inp_clear_waiter(slot);
    if (pf & 8) (void)capstone_gpu_emergency_takeover(500);
    int ks_cut2_done = (pf & 32) ? kkeystore_on_dom_cut2(dying_id, dying_gen) : 1;
    rf = spin_lock_irqsave(&frame_lock);
    reaper_expire_callee_framelocked(dying_id, dying_gen);

    /* Cut 2 Step 4: Two-phase IPC ring retirement preserving committed replies + lock-safe frame scrub. */
    u8 ret_buf[528];
    for (;;) {
        p64(ret_buf, 0, slot);
        p64(ret_buf, 8, dying_id);
        p64(ret_buf, 16, dying_gen);
        i64 rr = kcap2_reaper_retire_pack((u8 *)doms, sizeof doms, frame_owner, sizeof frame_owner, ret_buf, sizeof ret_buf);
        i64 nr = rr & 0xffff, np = rr >> 16;
        if (nr <= 0) break;
        for (i64 i = 0; i < nr; ++i) afs_unread_request_retired_framelocked(dying_id, dying_gen, g64(ret_buf, (u64)i * 8));
        for (unsigned ti = 0; ti < ST_ND; ++ti)
            if (ret_buf[512 + ti] && __atomic_load_n(&doms[ti].pages, __ATOMIC_RELAXED) >= ret_buf[512 + ti])
                __atomic_sub_fetch(&doms[ti].pages, ret_buf[512 + ti], __ATOMIC_RELAXED);
        spin_unlock_irqrestore(&frame_lock, rf);
        cap_scrub_free_batch((const u64 *)(ret_buf + 256), np, 0);
        rf = spin_lock_irqsave(&frame_lock);
    }
    for (unsigned t = 0; t < ST_ND; ++t)
        if (doms[t].used && t != slot) (void)ipc_retire32(doms[t].ring32, 528, (i64)dying_id, (i64)dying_gen);
    /* Detach any unread moved pages sitting in the dying domain's own receive ring (<= 16). */
    p64(ret_buf, 0, slot);
    i64 n_own = kcap_leaf_reaper_detach_own_moves((u8 *)doms, sizeof doms, frame_owner, sizeof frame_owner,
                                                  ret_buf, sizeof ret_buf);
    spin_unlock_irqrestore(&frame_lock, rf);
    cap_scrub_free_batch((const u64 *)ret_buf, n_own, 0);

    as_destroy_capstone(slot, dma_reset_acked);

    /* Cut 2 Step 5: Release slot under SchedLock (deferring files slot until kkeystore Cut-2 completes). */
    if (dying_id == DOM_FILES && !ks_cut2_done) {
        __atomic_store_n(&g_deferred_files_requeue_gen, 0ULL, __ATOMIC_RELEASE);
        __atomic_store_n(&g_deferred_files_slot, (int)slot, __ATOMIC_RELEASE);
    } else {
        cap_free_slot_schedlocked(slot);
    }
    cap_lc_unlock();
    /* Opus M-3: complete deferred Files AOSK abort + slot release strictly OUTSIDE lifecycle_lock! */
    if (dying_id == DOM_FILES && !ks_cut2_done) (void)capstone_try_finish_deferred_files();
    return 1;
}

/* ---- Certified Layer-0 Syscalls ---- */
static i64 cap_obj_permit(unsigned d, u64 slot, i64 rights) {
    u64 prf = spin_lock_irqsave(&permit_lock);
    i64 oid = -1;
    if (slot < CAP_SLOTS && cap_check(caps_of(d), CAPS_DOM, objs, OBJS_LEN, (i64)slot, rights) == 1)
        oid = (i64)g64(caps_of(d), slot * 32);
    spin_unlock_irqrestore(&permit_lock, prf);
    return oid;
}

static i64 sys_dom_ident(unsigned d, u64 out_va) {
    if (out_va < U_HEAP || out_va >= U_HEAP_END || sizeof(struct dom_ident_out) > U_HEAP_END - out_va) return AOS_EINVAL;
    struct dom_ident_out out;
    u64 prf = spin_lock_irqsave(&permit_lock);
    u64 dm[5] = {d, g_boot_id, (u64)(g_wave2_mode ? 1u : 0u) | (u64)(g_wave3_mode ? 2u : 0u),
                 __atomic_load_n(&g_last_pic_exit_status, __ATOMIC_ACQUIRE),
                 (u64)kcore_leaf_dom_table_op((u8 *)doms, sizeof doms, st, ST_LEN, 6, 0)};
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

/* Shared critical-service health gate for V2.1 KS_OP_COUNTER_ADVANCE (Neon H4), matching V1 sys_floor_op
 * without holding lifecycle_lock across TPM CRB I/O (Opus M-3). */
static int cap_health_try_advance_locked(void) {
    u32 exp_h = HEALTH_LIVE;
    __atomic_store_n(&g_health_dirty, 0, __ATOMIC_SEQ_CST);
    if (!__atomic_compare_exchange_n(&g_health_state, &exp_h, HEALTH_ADVANCING, 0, __ATOMIC_SEQ_CST, __ATOMIC_SEQ_CST))
        return 0;
    if (!all_crit_ready() || __atomic_load_n(&g_health_dirty, __ATOMIC_SEQ_CST)) {
        __atomic_store_n(&g_health_state, HEALTH_INVALIDATED, __ATOMIC_SEQ_CST);
        return 0;
    }
    return 1;
}

int cap_health_begin_advance(void) {
    spin_lock(&lifecycle_lock);
    int ok = cap_health_try_advance_locked();
    spin_unlock(&lifecycle_lock);
    return ok;
}

void cap_health_finish_advance(int ok) {
    spin_lock(&lifecycle_lock);
    int dirty = __atomic_load_n(&g_health_dirty, __ATOMIC_SEQ_CST);
    __atomic_store_n(&g_health_state, (ok && !dirty) ? HEALTH_COMMITTED : HEALTH_INVALIDATED, __ATOMIC_SEQ_CST);
    spin_unlock(&lifecycle_lock);
}

#ifdef CAPSTONE_W1_TESTS
u32 cap_test_set_health_state(u32 state) {
    return __atomic_exchange_n(&g_health_state, state, __ATOMIC_SEQ_CST);
}
#endif

static void sys_floor_op(unsigned d, u64 *f) {
    u64 cap = f[F_RDI], op = f[F_RSI];
    f[F_RDX] = OUTCOME_CLEAN_NONE;
    i64 oid = cap_obj_permit(d, cap, op == FLOOR_OP_ADVANCE ? (AOS_R_USE | AOS_R_WRITE) : AOS_R_USE);
    i64 fchk = kcap_leaf_floor_inp_check(0, doms[d].dom_id, oid, (i64)op);
    if (fchk < 0) {
        f[F_RAX] = (u64)fchk;
        return;
    }
    if (fchk == 0) {
        if (floor_rd32(FLOOR_REG_MAGIC) != FLOOR_MAGIC_LE) {
            f[F_RAX] = (u64)AOS_EIO;
            f[F_RDX] = OUTCOME_ISSUED_INDETERMINATE;
            return;
        }
        u32 cur = floor_rd32(FLOOR_REG_CUR_SVN);
        __atomic_store_n(&g_floor_svn, cur, __ATOMIC_RELEASE);
        f[F_RAX] = cur;
        return;
    }
    spin_lock(&lifecycle_lock);
    if (g_aosu1_svn <= floor_rd32(FLOOR_REG_CUR_SVN) || !cap_health_try_advance_locked()) {
        spin_unlock(&lifecycle_lock);
        f[F_RAX] = (u64)AOS_EPERM;
        return;
    }
    /* Release all spinlocks (only LifecycleLock held) before FloorPort MMIO host I/O. */
    floor_wr32(FLOOR_REG_ADVANCE, g_aosu1_svn);
    u32 st_reg = floor_rd32(FLOOR_REG_STATUS), after_svn = floor_rd32(FLOOR_REG_CUR_SVN);
    i64 ok = kcap2_sys_misc_op(caps_of(d), CAPS_DOM, (u8 *)f, CTX_BYTES,
                               (i64)(1ull | ((u64)st_reg << 8) | ((u64)g_aosu1_svn << 40)), (i64)after_svn);
    if (ok) __atomic_store_n(&g_floor_svn, after_svn, __ATOMIC_RELEASE);
    __atomic_store_n(&g_health_state, ok ? HEALTH_COMMITTED : HEALTH_INVALIDATED, __ATOMIC_SEQ_CST);
    spin_unlock(&lifecycle_lock);
}

static i64 sys_spawn_cert(unsigned d, u64 cap, u64 dom_id) {
    if (doms[d].dom_id != DOM_INIT || cap_obj_permit(d, cap, AOS_R_USE) != OBJ_SPAWN) return AOS_EPERM;
    if (dom_id == DOM_FILES && __atomic_load_n(&g_deferred_files_slot, __ATOMIC_ACQUIRE) >= 0)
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

static i64 sys_svc_ready(unsigned d, u64 obs_va, u64 store_gen) {
    u8 om[136], root3[32];
    memset(om, 0, sizeof om);
    memset(root3, 0, sizeof root3);
    p64(om, 104, d);
    p64(om, 112, (u64)-1);
    p64(om, 120, obs_va);
    p64(om, 128, store_gen);
    i64 n3 = kcap2_svc_ready_all((const u8 *)doms, sizeof doms, (const u8 *)CAP_SVC_TABLE, sizeof CAP_SVC_TABLE, om, sizeof om);
    if (n3 < 0) return n3;
    if (obs_va != 0) {
        if (!dom_copy_from_user(d, om, obs_va, sizeof(struct svc_ready_obs))) return AOS_EFAULT;
        if (n3 && !dom_copy_from_user(d, root3, obs_va + sizeof(struct svc_ready_obs), sizeof root3)) return AOS_EFAULT;
    }
    p64(om, 112, (u64)-2);
    if (kcap2_svc_ready_all((const u8 *)doms, sizeof doms, (const u8 *)CAP_SVC_TABLE, sizeof CAP_SVC_TABLE, om, sizeof om) < 0)
        return AOS_EINVAL;

    spin_lock(&lifecycle_lock);
    u64 frf = spin_lock_irqsave(&frame_lock); /* Files' final readiness transition reads the AlienFS store state */
    u64 prf = spin_lock_irqsave(&permit_lock);
    u64 ep0 = __atomic_load_n(&g_svc_inval_epoch, __ATOMIC_SEQ_CST);
    i64 rc = AOS_ESTALE;

    /* Pre-check direct dependencies and transitive closure. */
    p64(om, 112, (u64)kcore_leaf_dom_table_op((u8 *)doms, sizeof doms, st, ST_LEN, 6, 0));
    if (kcap2_svc_ready_all((const u8 *)doms, sizeof doms, (const u8 *)CAP_SVC_TABLE, sizeof CAP_SVC_TABLE, om, sizeof om) == 1) {
#ifdef CAPSTONE_W1_TESTS
        cap_test_kill_under_permit(&g_test_svc_ready_kill_slot, &prf);
#endif
        /* Dekker-style seq_cst store-then-recheck against concurrent Cut-1 death. */
        __atomic_store_n(&doms[d].svc_ready, 1, __ATOMIC_SEQ_CST);
#ifdef CAPSTONE_W1_TESTS
        cap_test_kill_under_permit(&g_test_svc_ready_post_store_kill_slot, &prf);
#endif
        p64(om, 112, (u64)kcore_leaf_dom_table_op((u8 *)doms, sizeof doms, st, ST_LEN, 6, 0));
        int post_ok = __atomic_load_n(&doms[d].svc_ready, __ATOMIC_SEQ_CST) == 1 &&
                      __atomic_load_n(&g_svc_inval_epoch, __ATOMIC_SEQ_CST) == ep0 &&
                      kcap2_svc_ready_all((const u8 *)doms, sizeof doms, (const u8 *)CAP_SVC_TABLE, sizeof CAP_SVC_TABLE,
                                          om, sizeof om) == 1;
        if (post_ok && doms[d].dom_id == DOM_FILES && !afs_ready_commit_locked(d, store_gen, root3)) post_ok = 0;
        if (!post_ok) {
            __atomic_store_n(&doms[d].svc_ready, 0, __ATOMIC_SEQ_CST);
        } else {
            rc = (i64)__atomic_add_fetch(&doms[d].ready_ver, 1, __ATOMIC_SEQ_CST);
            if (doms[d].dom_id == DOM_ALIEN_PIC && !__atomic_load_n(&g_b1_spawn_done_ns, __ATOMIC_RELAXED))
                __atomic_store_n(&g_b1_spawn_done_ns, clock_ns(), __ATOMIC_RELEASE);
            if (doms[d].dom_id == DOM_BLK_DRV) rebind_files_blk_cap_locked(d);
            if (all_crit_ready()) {
                u32 exp_h = HEALTH_NOT_READY;
                __atomic_compare_exchange_n(&g_health_state, &exp_h, HEALTH_LIVE, 0, __ATOMIC_SEQ_CST, __ATOMIC_SEQ_CST);
            }
        }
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
static i64 cap_send_info_permitlocked(unsigned d, u64 cap, u64 *obj_ep, u64 *slot_ep) {
    if (cap >= CAP_SLOTS || cap_check(caps_of(d), CAPS_DOM, objs, OBJS_LEN, (i64)cap, AOS_R_SEND) != 1) return -1;
    *obj_ep = g64(caps_of(d), cap * 32 + 8);
    *slot_ep = g32(caps_of(d), cap * 32 + 20);
    return (i64)g64(caps_of(d), cap * 32);
}

static void sys_ipc_send_cap(unsigned d, u64 *f) {
    u64 cap = f[F_RDI], msg = f[F_RSI], va = f[F_RDX], rtok = f[F_R10];
    u64 afs_desc_word = (doms[d].dom_id == DOM_FILES) ? f[F_R8] : 0; /* Files reply policy descriptor */
    f[F_RDX] = 0;
    i64 pre = kcap_leaf_ipc_send_precheck((i64)msg, (i64)va, (i64)cap, (i64)rtok);
    if (pre < 0) {
        f[F_RAX] = (u64)pre;
        return;
    }
    int is_reply = (int)pre;
    u16 opcode = (u16)(msg & 0xffffu);

    /* Step 1: Pre-tombstone validation & generation-owned reservation under FrameLock IRQ-save. */
    int dst_slot = -1, t_idx = -1;
    u64 dst_gen = 0, cap_obj_ep = 0, cap_slot_ep = 0;
    if (!is_reply) {
        u64 prf = spin_lock_irqsave(&permit_lock);
        i64 oid = cap_send_info_permitlocked(d, cap, &cap_obj_ep, &cap_slot_ep);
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
    int move_k = -1;
    if (s1_err == 0) {
        u64 s1m[7] = {d, (u64)is_reply, (u64)(i64)dst_slot, va, rtok, clock_ns(),
                      (u64)kcore_leaf_dom_table_op((u8 *)doms, sizeof doms, st, ST_LEN, 6, 0)};
        i64 sr = kcap2_ipc_step1_reserve((u8 *)doms, sizeof doms, (u8 *)g_tickets, sizeof g_tickets, (u8 *)s1m, sizeof s1m);
        if (sr >= 1000) {
            t_idx = (int)(sr - 1000);
            i64 kg = doms[d].dom_id == DOM_FILES ? afs_kernel_reply_gate_locked(d, msg) : 0;
            spin_unlock_irqrestore(&frame_lock, rf);
            if (kg != 0) f[F_RAX] = (u64)kg;
            else netbroker_handle_reply_from_files(d, f, msg, va, rtok, t_idx);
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

    /* Step 2: Tombstone & shootdown (for moved pages, outside FrameLock). */
    u64 moved_pa = 0;
    if (va) {
        i64 pa = upt_lookup(dom_pt(d), PG, (i64)va, 1);
        if (pa < 0 || !kcap_leaf_pool_trans(frame_owner, sizeof frame_owner, pa, (i64)d)) {
            rf = spin_lock_irqsave(&frame_lock);
            cap_ipc_abort_locked(dst_slot, dst_gen, move_k, 0);
            spin_unlock_irqrestore(&frame_lock, rf);
            f[F_RAX] = (u64)(pa == -2 ? AOS_ERR_MOVED : AOS_EFAULT);
            return;
        }
        if (upt_tomb(dom_pt(d), PG, (i64)va) != pa) panic("capstone upt_tomb");
        invlpg(va);
        if (ncpu > 1) {
            u32 mask = __atomic_load_n(&doms[d].loaded_cpu_mask, __ATOMIC_ACQUIRE) & ((1u << ncpu) - 1u) & ~(1u << cpu_id());
            if (mask != 0 && cap_tlb_shoot_sync(mask, va) < 0) {
                print("CAPSTONE_TLB_WAIT_TIMEOUT tlb_wait\n");
                rf = spin_lock_irqsave(&frame_lock);
                cap_ipc_abort_locked(dst_slot, dst_gen, move_k, 0);
                spin_unlock_irqrestore(&frame_lock, rf);
                doms[d].quarantined = 1;
                f[F_RAX] = (u64)AOS_EIO;
                u64 srf = spin_lock_irqsave(&sched_lock);
                unsigned cur_c = cpu_id();
                cut1_end_locked(d, END_FAULT, -1);
                resched_locked(f, cur_c);
                spin_unlock_irqrestore(&sched_lock, srf);
                stop_if_idle_now(cur_c);
                return;
            }
        }
        rf = spin_lock_irqsave(&frame_lock);
        (void)kcap_leaf_pool_trans(frame_owner, sizeof frame_owner, pa, (i64)(d | ((u32)KERNEL_TRANSIT << 8)));
        __atomic_sub_fetch(&doms[d].pages, 1, __ATOMIC_RELAXED);
        spin_unlock_irqrestore(&frame_lock, rf);
        moved_pa = (u64)pa;
    }

#ifdef CAPSTONE_W1_TESTS
    /* Wave-1 test hook (NEG-7D): revoke endpoint between Step-1 reservation and Step-3 commit. */
    if (g_test_revoke_before_step3 >= 0) {
        i64 rev_oid = g_test_revoke_before_step3;
        g_test_revoke_before_step3 = -1;
        u64 rprf = spin_lock_irqsave(&permit_lock);
        obj_revoke_all(objs, OBJS_LEN, rev_oid);
        spin_unlock_irqrestore(&permit_lock, rprf);
    }
#endif

    /* Step 3: Post-tombstone cap_egress_allowed + live cap/ticket revalidation + atomic commit. */
    spin_lock(&prov_lock);
    rf = spin_lock_irqsave(&frame_lock);
    u64 prf = spin_lock_irqsave(&permit_lock);
    u64 now_ns = clock_ns();
    u64 eg_args[22] = {(u64)is_reply, d, (u64)dst_slot, g_boot_id, now_ns,
                       (u64)kcore_leaf_dom_table_op((u8 *)doms, sizeof doms, st, ST_LEN, 6, 0),
                       rtok, is_reply ? g_ticket_slot_ep[t_idx] : cap_obj_ep, 0, 0, dst_gen, (u64)(i64)t_idx};
    if (!is_reply) {
        u64 dummy_ep = 0, live_slot_ep = 0;
        i64 live_oid = cap_send_info_permitlocked(d, cap, &dummy_ep, &live_slot_ep);
        i64 live_obj_ep = obj_get_epoch(objs, OBJS_LEN, OBJ_DOM(dst_slot));
        eg_args[6] = ((live_oid == OBJ_DOM(dst_slot)) ? 1ull : 0ull) | (cap_slot_ep << 32);
        eg_args[8] = live_obj_ep > 0 ? (u64)live_obj_ep : 0ull;
        eg_args[9] = live_slot_ep;
    }
    i64 err = kcap2_ipc_step3_prep((const u8 *)doms, sizeof doms, (const u8 *)g_tickets, sizeof g_tickets,
                                   (u8 *)eg_args, sizeof eg_args);
    if (err == 0 && cap_egress_allowed(eg_args, 152) != 1) err = AOS_EPERM;
    int alloc_ti = (int)(i64)eg_args[19], carries_hint = (int)eg_args[20];
    u32 send_sinks = (u32)eg_args[21];

    struct afs_fold afs_fo;
    memset(&afs_fo, 0, sizeof afs_fo);
    if (err == 0)
        err = is_reply ? afs_reply_gate_locked(d, dst_slot, dst, &g_tickets[t_idx], msg, afs_desc_word, moved_pa, &afs_fo)
                       : afs_request_gate_locked(d, dst, opcode, msg, va, moved_pa, 1);
    if (err == 0 && dst->dom_id != DOM_FILES && capstone_afs_writer_reserved_locked(d)) err = AOS_EAGAIN;
    if (err == 0 && carries_hint &&
        afs_writer_frozen_locked(dst_slot, dst, doms[d].dom_hwm & 7u, doms[d].dom_fhwm & 7u, send_sinks))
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
    if (kcap2_ipc_step3_ticket((const u8 *)doms, sizeof doms, (u8 *)g_tickets, sizeof g_tickets, (const u8 *)tm, sizeof tm) == 1)
        g_ticket_slot_ep[t_idx]++;
    if (!is_reply) afs_ticket_admit_locked(&g_tickets[alloc_ti], d, dst, moved_pa, msg, opcode);
    afs_commit_locked(is_reply && afs_fo.queue ? &g_tickets[t_idx] : 0, &afs_fo);

    if (carries_hint)
        cap_merge_prov_locked((unsigned)dst_slot, doms[d].dom_hwm & 7u, doms[d].dom_fhwm & 7u, send_sinks);
    u64 desc[4] = {msg, (u64)d | ((u64)dst_slot << 8) | ((move_k >= 0 ? (u64)(move_k + 1) : 0ull) << 16) |
                        ((u64)(carries_hint ? 1u : 0u) << 24),
                   moved_pa, out_tok};
    if (kcap_leaf_ipc_commit_desc((u8 *)doms, sizeof doms, frame_owner, sizeof frame_owner, (u8 *)desc, sizeof desc) == 1)
        __atomic_add_fetch(&doms[dst_slot].pages, 1, __ATOMIC_RELAXED);
    if (ipc_ring_push32(dst->ring32, 528, desc, 32) != 0) panic("ipc_ring_push32");
    spin_unlock_irqrestore(&permit_lock, prf);
    wake_slot_under_framelock((unsigned)dst_slot);
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&prov_lock);

    f[F_RAX] = 0;
    f[F_RDX] = is_reply ? 0 : out_tok;
}

/* Coupled FrameLock -> SchedLock wait transition with DS_DYING recheck (caller holds frame_lock + sched_lock). */
static int ipc_wait_transition_sched_locked(unsigned d) {
    if (!kcap2_slot_state_op((u8 *)doms, sizeof doms, st, ST_LEN, (i64)(d | (5u << 8)))) return 0;
    sched_set(st, ST_LEN, d, DS_BLOCKED);
    return 1;
}

static u64 cap_reclaim_move_slot_locked(unsigned d, unsigned k, u64 pa) {
    u64 r = (u64)kcap2_ipc_recv_slot_op((u8 *)doms, sizeof doms, frame_owner, sizeof frame_owner,
                                        (i64)(((u64)d << 8) | ((u64)k << 16)), (i64)pa);
    if (r) __atomic_sub_fetch(&doms[d].pages, 1, __ATOMIC_RELAXED);
    return r;
}

/* Discards a dequeued reply the receive-time AlienFS recheck refused (prov_lock + frame_lock held on entry, both
 * released here): its page is never mapped (scrubbed and freed) and the caller gets the kernel-synthesized page-less
 * completion `syn`. */
static int afs_recv_discard(unsigned d, u64 *f, const u8 *out, u64 rf, u64 syn) {
    u8 mk = out[14];
    u64 pa = 0, syn_pair[4] = {syn, g64(out, 24), 0, 0};
    if (mk >= 1 && mk <= 16) {
        unsigned k = (unsigned)(mk - 1);
        pa = (u64)kcap2_ipc_recv_slot_op((u8 *)doms, sizeof doms, frame_owner, sizeof frame_owner,
                                         (i64)(3ull | ((u64)d << 8) | ((u64)k << 16)), 0);
        pa = cap_reclaim_move_slot_locked(d, k, pa);
    }
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&prov_lock);
    cap_scrub_free_batch(&pa, pa ? 1 : 0, 0);
    (void)kcap_leaf_ipc_fill_recv_regs((u8 *)f, CTX_BYTES, (const u8 *)syn_pair, sizeof syn_pair, 0, 1);
    return 0;
}

static int sys_ipc_recv_cap(unsigned d, unsigned c, u64 *f, int wait) {
    if (cap_obj_permit(d, f[F_RDI], AOS_R_RECV) != OBJ_DOM(d)) {
        f[F_RAX] = (u64)AOS_EPERM;
        return 0;
    }
    spin_lock(&prov_lock);
    u64 rf = spin_lock_irqsave(&frame_lock);
    /* 1. Check retained TICKET_EXPIRED_PENDING FIRST (even when ring32 is full!). */
    u64 em[8] = {doms[d].dom_id, doms[d].dom_gen, 0, 0, 0, 0, 0, 0};
    i64 eti = kcap_leaf_ticket_take_expired((u8 *)g_tickets, sizeof g_tickets, (u8 *)g_ticket_slot_ep,
                                            sizeof g_ticket_slot_ep, (u8 *)em, sizeof em);
    if (eti >= 0) {
        if (em[2] != 0 && dom_is_live_slot(d)) cap_merge_ticket_pending_prov_locked(d, &g_tickets[eti]);
        spin_unlock_irqrestore(&frame_lock, rf);
        spin_unlock(&prov_lock);
        (void)kcap_leaf_ipc_fill_recv_regs((u8 *)f, CTX_BYTES, (const u8 *)em, sizeof em, 0, 1);
        return 0;
    }

    /* 2. Dequeue next LIVE IpcDesc32, skipping RETIRED entries (final Cut-1 halt check, page map, and provenance
     * fold are atomic under prov_lock -> frame_lock -> sched_lock so concurrent NetBroker egress never observes
     * pre-delivery provenance after mapping AND Cut 1 can never halt Files between validation and upt_map). */
    u8 out[32];
    if (ipc_take32(doms[d].ring32, 528, out, 32) == 0) {
        u8 mk = out[14];
        u64 move_va = 0, pa = 0;
        int fold_ti = -1;
#ifdef CAPSTONE_W1_TESTS
        if ((g64(out, 0) & IPC_MSG_IS_REPLY) && g32(out, 8) == DOM_FILES) afs_test_cut1_pause_wait();
#endif
        u64 srf = spin_lock_irqsave(&sched_lock);
        u64 syn = afs_recv_gate_prov_framelocked(d, out, &fold_ti);
        if (syn != 0) {
            spin_unlock_irqrestore(&sched_lock, srf);
            return afs_recv_discard(d, f, out, rf, syn);
        }
#ifdef CAPSTONE_W1_TESTS
        if (fold_ti >= 0) {
            int rslot = __atomic_exchange_n(&g_test_recv_ser_slot, -1, __ATOMIC_SEQ_CST);
            if (rslot >= 0) {
                /* Release Files on sibling vCPU while sched_lock is still held: Cut 1 cannot interleave until
                 * sched_lock is released after upt_map + afs_recv_fold_prov_framelocked. */
                (void)kcap_test_leaf_ctx_pf_setup(st, ST_LEN, rslot);
                for (unsigned k = 1; k < ncpu; ++k) kick_cpu(k);
            }
        }
#endif
        u64 rm[4] = {0, d, mk, (u64)(i64)fold_ti};
        pa = (u64)kcap2_ipc_recv_move_op((u8 *)doms, sizeof doms, (u8 *)g_tickets, sizeof g_tickets, (u8 *)rm, sizeof rm);
        move_va = rm[0];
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
            if (upt_map(dom_pt(d), PG, (i64)move_va, (i64)pa, 1) != 0) {
                rm[0] = 1;
                if (kcap2_ipc_recv_move_op((u8 *)doms, sizeof doms, (u8 *)g_tickets, sizeof g_tickets, (u8 *)rm, sizeof rm))
                    g_ticket_slot_ep[fold_ti]++;
                pa = cap_reclaim_move_slot_locked(d, k, pa);
                spin_unlock_irqrestore(&sched_lock, srf);
                spin_unlock_irqrestore(&frame_lock, rf);
                spin_unlock(&prov_lock);
                cap_scrub_free_batch(&pa, pa ? 1 : 0, 0);
                f[F_RAX] = (u64)AOS_EFAULT;
                return 0;
            }
            (void)kcap2_ipc_recv_slot_op((u8 *)doms, sizeof doms, frame_owner, sizeof frame_owner,
                                         (i64)(1ull | ((u64)d << 8) | ((u64)k << 16)), 0);
        }
        if (fold_ti >= 0) afs_recv_fold_prov_framelocked(d, fold_ti, g64(out, 24));
        spin_unlock_irqrestore(&sched_lock, srf);
        spin_unlock_irqrestore(&frame_lock, rf);
        spin_unlock(&prov_lock);

        (void)kcap_leaf_ipc_fill_recv_regs((u8 *)f, CTX_BYTES, out, sizeof out, (i64)move_va, 0);
        return 0;
    }

    if (!wait) {
        spin_unlock_irqrestore(&frame_lock, rf);
        spin_unlock(&prov_lock);
        f[F_RAX] = (u64)AOS_EAGAIN;
        return 0;
    }

    /* 3. Coupled FrameLock -> SchedLock wait handoff with DS_DYING recheck. */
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
    i64 mchk = kcap_leaf_mem_cap_check(doms[d].move_slot_state, sizeof doms[d].move_slot_state, (i64)nr, (i64)va, (i64)n);
    if (mchk < 0) {
        spin_unlock_irqrestore(&frame_lock, rf);
        return mchk;
    }
    i64 wres = kc2_mem_unmap_walk(dom_pt(d), PG, frame_owner, sizeof frame_owner, (u8 *)freed, sizeof freed);
    u64 nf = (u64)(wres & 0xff), um = (u64)wres >> 8;
    for (u64 i = 0; i < n; ++i)
        if (um & (1ull << i)) invlpg(va + i * PG);
    if (nf > 0) __atomic_sub_fetch(&doms[d].pages, nf, __ATOMIC_RELAXED);
    if (mchk == 1)
        (void)kcap2_ipc_recv_slot_op((u8 *)doms, sizeof doms, frame_owner, sizeof frame_owner,
                                     (i64)(4ull | ((u64)d << 8) | (((va - U_MOVE) / PG) << 16)), (i64)n);
    spin_unlock_irqrestore(&frame_lock, rf);
    cap_scrub_free_batch(freed, (i64)nf, 0);
    return (i64)n;
}

static i64 sys_dma_cap(unsigned d, u64 slot, u64 va) {
    if (cap_obj_permit(d, slot, AOS_R_USE) != OBJ_DMA) return AOS_EPERM;
    if (!kcore_leaf_sys_check(4, (i64)va, 0, 0, 0)) return AOS_EINVAL;
    u64 pa = dma_alloc(d);
    if (!pa) return AOS_ENOMEM;
    if (upt_map(dom_pt(d), PG, (i64)va, (i64)pa, 1) != 0) {
        dma_free(pa);
        return AOS_EBUSY;
    }
    __atomic_add_fetch(&doms[d].pages, 1, __ATOMIC_RELAXED);
    return 0;
}

static int g_blk_inflight_r3_write;
static u32 g_blk_inflight_r3_lba;
static u64 g_blk_inflight_r3_phys;
static int g_blk_inflight_r3_flush;
static u64 g_blk_probe_st[3] = {0, (u64)-1, 0};

static void blk_probe_clear_locked(void) {
    (void)kcap2_blk_probe_op((u8 *)g_blk_probe_st, sizeof g_blk_probe_st, (const u8 *)doms, sizeof doms, 0, 0);
}

/* Retire in-flight Region-3 write accounting & probe state under frame_lock.
 * When invalidate != 0 (reset / failed STATUS), also invalidate g_r3_tx_writes[lba]
 * (and g_r3_disk_slot_valid for lba < 2) so STAGE_ROOT can never accept stale data. */
static void capstone_blk_clear_r3_inflight_locked(int invalidate) {
    if (g_blk_inflight_r3_write) {
        u32 lba = g_blk_inflight_r3_lba;
        g_blk_inflight_r3_write = 0;
        if (invalidate) kkeystore_r3_invalidate_lba_locked(lba);
        kkeystore_r3_write_done_locked();
    }
    g_blk_inflight_r3_flush = 0;
    blk_probe_clear_locked();
}

static void blk_r3_finish_write(int ok, u32 rel_lba) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    if (g_blk_inflight_r3_write) {
        g_blk_inflight_r3_write = 0;
        if (!ok) kkeystore_r3_invalidate_lba_locked(rel_lba);
        kkeystore_r3_write_done_locked();
    }
    spin_unlock_irqrestore(&frame_lock, rf);
    (void)capstone_try_finish_deferred_files();
    kick_cpu(0);
}

static i64 sys_blk_io_cap(unsigned d, u64 *f) {
    u64 cap = f[F_RDI], op = f[F_RSI], arg = f[F_RDX], va = f[F_R10];
    const struct boot_info_cap *bi_b = (const struct boot_info_cap *)(uintptr_t)G_BOOT_INFO;
    int tpm_mode = (bi_b->flags & G_BOOT_INFO_FLAG_TPM) != 0;
    i64 bc = kcap_leaf_blk_cap_check((i64)op, doms[d].dom_id, (i64)arg, tpm_mode);
    if (bc < 0) return bc;
    i64 kind = bc & 15;
    if (kind == 1) {
        if (cap_obj_permit(d, cap, AOS_R_USE) != OBJ_NET) return AOS_EPERM;
        return netbroker_sys_net_idx(d, doms[d].dom_gen, op, arg);
    }
    if (kind == 2) {
        if (cap_obj_permit(d, cap, AOS_R_USE) != OBJ_BLK) return AOS_EPERM;
        /* M-2: only retire in-flight Region-3 write AFTER capstone_blk_init confirms reset! */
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
    i64 need = (kind == 3 || kind == 4 || (bc & 16)) ? (AOS_R_USE | AOS_R_WRITE) : AOS_R_USE;
    if (cap_obj_permit(d, cap, need) != OBJ_BLK) return AOS_EPERM;
    u64 phys = 0;
    if (kind == 3 || (bc & 32)) {
        i64 pa = upt_lookup(dom_pt(d), PG, (i64)va, op == BLK_OP_READ);
        if (pa < 0 || !kcap_leaf_blk_dma_owned(dma_owner, sizeof dma_owner, pa, (i64)d)) return AOS_EFAULT;
        phys = (u64)pa;
    }
    if (kind == 3) {
        u32 rel_lba = (u32)((u64)bc >> 8);
        /* Opus H2 / M2: atomically validate ownership, admit write, snapshot U_DMA into kernel-owned
         * G_DMA_R3_BOUNCE, and mark g_blk_inflight_r3_write under frame_lock BEFORE submitting DMA! */
        u64 rf = spin_lock_irqsave(&frame_lock);
        i64 pre_e = !kcap_leaf_blk_dma_owned(dma_owner, sizeof dma_owner, (i64)phys, (i64)d) ? AOS_EFAULT
                    : (g_blk_inflight_r3_write || g_blk_inflight_r3_flush)                  ? AOS_EBUSY
                    : !kkeystore_r3_write_admit_locked(rel_lba)                             ? AOS_EPERM
                                                                                            : 0;
        if (pre_e == 0) {
            memcpy(pa_ptr(G_DMA_R3_BOUNCE), pa_ptr(phys), PG);
            g_blk_inflight_r3_write = 1;
            g_blk_inflight_r3_lba = rel_lba;
            g_blk_inflight_r3_phys = G_DMA_R3_BOUNCE;
        }
        spin_unlock_irqrestore(&frame_lock, rf);
        if (pre_e != 0) return pre_e;
        i64 rc = capstone_blk_io(d, doms[d].dom_gen, op, arg, G_DMA_R3_BOUNCE, f[F_R8]);
        if (rc != 0) blk_r3_finish_write(0, rel_lba);
        return rc;
    }
    if (kind == 4) {
        u64 rf = spin_lock_irqsave(&frame_lock);
        int busy = (g_blk_inflight_r3_write || g_blk_inflight_r3_flush);
        if (!busy) g_blk_inflight_r3_flush = 1;
        spin_unlock_irqrestore(&frame_lock, rf);
        if (busy) return AOS_EBUSY;
        i64 rc = capstone_blk_io(d, doms[d].dom_gen, op, arg, phys, f[F_R8]);
        if (rc != 0) {
            rf = spin_lock_irqsave(&frame_lock);
            g_blk_inflight_r3_flush = 0;
            spin_unlock_irqrestore(&frame_lock, rf);
        }
        return rc;
    }
    int armed_probe = 0;
    if (op == BLK_OP_READ && arg == 8208ull) {
        u64 rf = spin_lock_irqsave(&frame_lock);
        if (kcap_leaf_blk_dma_owned(dma_owner, sizeof dma_owner, (i64)phys, (i64)d))
            armed_probe = (int)kcap2_blk_probe_op((u8 *)g_blk_probe_st, sizeof g_blk_probe_st, (const u8 *)doms,
                                                  sizeof doms, (i64)(1ull | ((u64)(d | 256u) << 8)), (i64)phys);
        spin_unlock_irqrestore(&frame_lock, rf);
    }
    i64 rc = capstone_blk_io(d, doms[d].dom_gen, op, arg, phys, f[F_R8]); /* R8: the Files request token served */
    if (armed_probe && rc != 0) {
        u64 rf = spin_lock_irqsave(&frame_lock);
        (void)kcap2_blk_probe_op((u8 *)g_blk_probe_st, sizeof g_blk_probe_st, (const u8 *)doms, sizeof doms,
                                 (i64)(2ull | ((u64)d << 8)), 0);
        spin_unlock_irqrestore(&frame_lock, rf);
    }
    if (op == BLK_OP_STATUS && (rc == 1 || rc == AOS_EIO)) {
        u64 rf = spin_lock_irqsave(&frame_lock);
        int was_w = g_blk_inflight_r3_write, was_f = g_blk_inflight_r3_flush;
        u32 w_lba = g_blk_inflight_r3_lba;
        u64 w_phys = g_blk_inflight_r3_phys;
        g_blk_inflight_r3_flush = 0;
        spin_unlock_irqrestore(&frame_lock, rf);
        if (was_w) {
            if (rc == 1) kkeystore_r3_on_blk_write(w_lba, (const u8 *)pa_ptr(w_phys));
            blk_r3_finish_write(rc == 1, w_lba);
        }
        if (was_f && rc == 1) kkeystore_r3_on_blk_flush();
        rf = spin_lock_irqsave(&frame_lock);
        i64 pphys = kcap2_blk_probe_op((u8 *)g_blk_probe_st, sizeof g_blk_probe_st, (const u8 *)doms, sizeof doms,
                                       (i64)(3ull | ((u64)(d | (rc == 1 ? 256u : 0u)) << 8)), 0);
        if (pphys != 0 && kcap_leaf_blk_dma_owned(dma_owner, sizeof dma_owner, pphys, (i64)d))
            (void)kcap_leaf_blk_probe_patch((u8 *)pa_ptr((u64)pphys), PG, tpm_mode);
        spin_unlock_irqrestore(&frame_lock, rf);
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
    i64 oid = cap_obj_permit(d, f[F_RDI], AOS_R_USE);
    if (oid != OBJ_IRQ_BLK && oid != OBJ_IRQ_NET) {
        f[F_RAX] = (u64)AOS_EPERM;
        return 0;
    }
    unsigned which = (oid == OBJ_IRQ_NET) ? 1u : 0u;
    u64 srf = spin_lock_irqsave(&sched_lock);
    if (!dom_is_live_slot(d)) return cap_resched_unlock_sched(f, c, srf);
    i64 n = irq_take(which, d);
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
    if (cap_obj_permit(d, slot, AOS_R_USE) != OBJ_CONSOLE) return AOS_EPERM;
    if (n > sizeof buf) return AOS_EINVAL;
    if (!dom_copy_from_user(d, buf, va, n)) return AOS_EFAULT;
    u64 rf = spin_lock_irqsave(&print_lock);
    uart_write(buf, n);
    spin_unlock_irqrestore(&print_lock, rf);
    return (i64)n;
}

/* ---- Wave-2 Syscall 20: SYS_CAP32_OP (TICKET_CREATE, MINT, REVOKE, SNAPSHOT_EGRESS, SpaceEpoch ops) ---- */
static i64 sys_cap32_op(unsigned d, u64 op, u64 arg, u64 aux) {
    (void)aux;
    u32 caller_id = doms[d].dom_id;
    if (op == CAP32_OP_REVOKE) {
        u64 prf = spin_lock_irqsave(&permit_lock);
        i64 slot = kcap_leaf_cap32_revoke_check(g_cap32_tbl, CAP32_LEN, (i64)arg, caller_id);
        if (slot >= 0) {
            (void)cap32_revoke_slot(g_cap32_tbl, CAP32_LEN, slot);
            memset(&g_consent_bind[slot], 0, sizeof g_consent_bind[slot]);
        }
        spin_unlock_irqrestore(&permit_lock, prf);
        return slot < 0 ? slot : 0;
    }
    i64 pre = kcap2_cap32_op_pre((const u8 *)doms, sizeof doms, (i64)d, (i64)op, (i64)arg);
    if (pre < 0) return pre;

    if (op == CAP32_OP_TICKET_CREATE) {
        struct consent_ticket_req req;
        if (!dom_copy_from_user(d, &req, arg, sizeof req)) return AOS_EFAULT;
        u64 confirm_ms = clock_ns() / 1000000ull;
        _Static_assert(DOM_FILES == 3u, "DOM_FILES ABI mismatch with capstone_boot_leaves.aln");
        if (kcap_leaf_cticket_req_ok((const u8 *)&req, sizeof req, (i64)confirm_ms) != 1) return AOS_EINVAL;
        u64 prf = spin_lock_irqsave(&permit_lock);
        int rslot = find_live_slot_by_dom_id(req.req_dom_id), oslot = find_live_slot_by_dom_id(req.owner_dom_id);
        u64 cm[7] = {g_space_epoch[req.space_id], g_space_needs_reconcile[req.space_id],
                     (u64)capstone_afs_halt_serialized() | (oslot < 0 ? (1ull << 63) : 0ull),
                     g_live_egress_epoch, g_ev_m_gen, rslot >= 0 ? doms[rslot].dom_gen : 0ull, confirm_ms};
        i64 free_i = kcap2_cap32_create_pre((u8 *)g_consent_tickets, sizeof g_consent_tickets,
                                            (const u8 *)&req, sizeof req, (const u8 *)cm, sizeof cm);
        i64 rc = free_i < 0 ? free_i : 0;
        if (rc == 0) {
#ifdef CAPSTONE_W1_TESTS
            afs_test_cut1_pause_wait();
#endif
            /* Hold sched_lock across the Cut-1 halt check and ticket publication (permit_lock -> sched_lock). */
            u64 srf = spin_lock_irqsave(&sched_lock);
            if (capstone_afs_halted_schedlocked()) rc = AOS_EAGAIN;
            else {
                u64 tid = ++g_next_consent_tid;
                u64 tmeta[5] = {tid, g_boot_id, doms[oslot].dom_gen, doms[d].dom_gen, confirm_ms};
                rc = kcap_leaf_cticket_fill((u8 *)&g_consent_tickets[free_i], sizeof g_consent_tickets[free_i],
                                            (const u8 *)&req, sizeof req, (const u8 *)tmeta, sizeof tmeta) == 0
                         ? (i64)tid
                         : AOS_EINVAL;
            }
            spin_unlock_irqrestore(&sched_lock, srf);
        }
        spin_unlock_irqrestore(&permit_lock, prf);
        return rc;
    }

    if (op == CAP32_OP_MINT) {
        struct cap32_mint_req req;
        if (!dom_copy_from_user(d, &req, arg, sizeof req)) return AOS_EFAULT;
        if (req.space_id < 1 || req.space_id > 3 || req.ticket_id == 0) return AOS_EINVAL;
        u64 prf = spin_lock_irqsave(&permit_lock), mint_args[37];
        mint_args[0] = (g_space_epoch[req.space_id] & 1ull) | g_space_needs_reconcile[req.space_id] |
                       (u64)capstone_afs_halt_serialized();
        mint_args[36] = (u64)-1;
        i64 tki = kcap2_cap32_mint_step((const u8 *)g_consent_tickets, sizeof g_consent_tickets,
                                        (const u8 *)&req, sizeof req, (u8 *)mint_args, sizeof mint_args);
        i64 rc = tki < 0 ? tki : 0;
        if (rc == 0) {
            struct consent_ticket *tk = &g_consent_tickets[tki];
            u64 now_ms = clock_ns() / 1000000ull;
            u64 hdr[9] = {caller_id, tk->req_dom_id, d, g_boot_id, now_ms, capstone_display_quarantined() ? 1ull : 0ull,
                          g_ev_m_gen, g_live_egress_epoch, g_space_epoch[tk->space_id]};
            memcpy(mint_args, hdr, sizeof hdr);
            mint_args[36] = (u64)tki;
            i64 bmr = kcap_leaf_cap32_mint_pre((const u8 *)doms, sizeof doms, st, ST_LEN, (u8 *)mint_args, 288) == 0
                          ? kcap2_cap32_mint_step((const u8 *)g_consent_tickets, sizeof g_consent_tickets,
                                                  (const u8 *)&req, sizeof req, (u8 *)mint_args, sizeof mint_args)
                          : -1;
            if (bmr == -1) rc = AOS_EPERM;
            else if (capstone_consent_mint_admit(mint_args, 288) != 1) {
                u64 em[8] = {0, now_ms, mint_args[8], mint_args[27], doms[d].dom_gen, g_ev_m_gen,
                             g_live_egress_epoch, g_space_epoch[tk->space_id]};
                memcpy(mint_args, em, sizeof em);
                mint_args[36] = (u64)(tki + 16);
                rc = kcap2_cap32_mint_step((const u8 *)g_consent_tickets, sizeof g_consent_tickets,
                                           (const u8 *)&req, sizeof req, (u8 *)mint_args, sizeof mint_args);
            } else if (bmr == -2) rc = AOS_ESTALE;
            else {
                /* Select free non-saturated Cap32 slot BEFORE mutating ticket state (all-or-nothing publication). */
                i64 fs_res = kcap_leaf_cap32_find_free(g_cap32_tbl, CAP32_LEN, (const u8 *)g_consent_bind,
                                                       sizeof g_consent_bind, (i64)now_ms);
                if (fs_res < 0) rc = AOS_ENOMEM;
                else {
                    int free_slot = (int)(fs_res & 255);
                    if (fs_res & 256) {
                        (void)cap32_revoke_slot(g_cap32_tbl, CAP32_LEN, (i64)free_slot);
                        memset(&g_consent_bind[free_slot], 0, sizeof g_consent_bind[free_slot]);
                    }
#ifdef CAPSTONE_W1_TESTS
                    afs_test_cut1_pause_wait();
#endif
                    /* Hold sched_lock across the Cut-1 halt check and final Cap32 mint publication. */
                    u64 srf = spin_lock_irqsave(&sched_lock);
                    if (capstone_afs_halted_schedlocked()) rc = AOS_EAGAIN;
                    else {
                        i64 h = cap32_mint(g_cap32_tbl, CAP32_LEN, objs, OBJS_LEN,
                                           (i64)((u64)free_slot | ((u64)OBJ_CONSENT << 32)),
                                           (i64)((u64)AOS_R_USE | ((u64)(CAP32_FLAG_LIVE | CAP32_FLAG_ONESHOT) << 32)));
                        if (h < 0) rc = AOS_ENOMEM;
                        else if (kcap_leaf_fill_consent_bind((u8 *)&g_consent_bind[free_slot],
                                                             sizeof g_consent_bind[free_slot], (const u8 *)tk, sizeof *tk) != 0) {
                            (void)cap32_revoke_slot(g_cap32_tbl, CAP32_LEN, (i64)free_slot);
                            memset(&g_consent_bind[free_slot], 0, sizeof g_consent_bind[free_slot]);
                            rc = AOS_EINVAL;
                        } else {
                            tk->state = CTICKET_PUBLISHED;
                            rc = h;
                        }
                    }
                    spin_unlock_irqrestore(&sched_lock, srf);
                }
            }
        }
        spin_unlock_irqrestore(&permit_lock, prf);
        return rc;
    }

    if (op == CAP32_OP_SNAPSHOT_EGRESS) {
        struct egress_snapshot snap;
        u64 prf = spin_lock_irqsave(&permit_lock);
        i64 s_rc = kcap_leaf_fill_egress_snap((u8 *)&snap, sizeof snap, (i64)g_live_egress_epoch, (i64)g_ev_m_gen);
        spin_unlock_irqrestore(&permit_lock, prf);
        return (s_rc == 0 && dom_copy_to_user(d, arg, &snap, sizeof snap)) ? 0 : (s_rc ? AOS_EINVAL : AOS_EFAULT);
    }

    if (op == CAP32_OP_STORE_FENCE) return afs_store_fence_op(d);
    if (op == CAP32_OP_TICKET_PROV) return afs_ticket_prov(d, arg, aux);
    if (op == CAP32_OP_POLICY_INFO) return afs_policy_info(d, arg);
    return afs_space_op(d, op, arg, aux);
}

/* ---- Wave-2 Syscall 21: SYS_GPU_COMMIT ---- */
static i64 sys_gpu_commit(unsigned d, u64 gpu_cap, u64 band, u64 rect_xy, u64 rect_wh, u64 buf_va) {
    if (band > 1) return AOS_EINVAL;
    if (cap_obj_permit(d, gpu_cap, band == 0 ? AOS_R_USE : (AOS_R_USE | AOS_R_WRITE)) != (i64)OBJ_GPU) return AOS_EPERM;
    u64 gp[5] = {band, doms[d].dom_id, (u64)capstone_display_quarantined(), buf_va, 0};
    i64 tot_i = kcap2_gpu_commit_prep((u8 *)gp, sizeof gp, (i64)rect_xy, (i64)rect_wh);
    if (tot_i <= 0) return tot_i;
    if (kcore_leaf_upt_range_ok(dom_pt(d), PG, (i64)buf_va, tot_i, 0) != 1) return AOS_EFAULT;
    i64 cr = capstone_gpu_commit_user(d, (u32)band, (u32)gp[0], (u32)gp[1], (u32)gp[2], (u32)gp[3], buf_va, 500);
    if (cr == 0 && g_b1_boot_ns != 0) {
        if (band == 0) __atomic_store_n(&g_b1_seen_client, 1, __ATOMIC_RELEASE);
        else if (__atomic_load_n(&g_b1_seen_client, __ATOMIC_ACQUIRE) &&
                 !__atomic_exchange_n(&g_b1_logged, 1, __ATOMIC_ACQ_REL)) {
            u64 ns[4] = {g_b1_boot_ns, g_b1_stage1_done_ns,
                         __atomic_load_n(&g_b1_spawn_done_ns, __ATOMIC_ACQUIRE), clock_ns()};
            i64 us[3];
            if (kcap_leaf_calc_b1_us((const u8 *)ns, sizeof ns, (u8 *)us, sizeof us) == 0) {
                g_b1_s1_us = us[0];
                g_b1_sp_us = us[1];
                g_b1_ff_us = us[2];
            }
        }
    }
    return cr;
}

/* ---- Wave-2 Syscall 22: SYS_INP_RECV ---- */
static int sys_inp_recv(unsigned d, unsigned c, u64 *f) {
    u64 inp_cap = f[F_RDI], out_va = f[F_RSI], flags = f[F_RDX];
    i64 ichk = kcap_leaf_floor_inp_check(1, doms[d].dom_id, cap_obj_permit(d, inp_cap, AOS_R_USE), (i64)out_va);
    if (ichk < 0) {
        f[F_RAX] = (u64)ichk;
        return 0;
    }
    /* Verify writable user buffer. */
    if (kcore_leaf_upt_range_ok(dom_pt(d), PG, (i64)out_va, sizeof(struct cap_inp_event), 1) != 1) {
        f[F_RAX] = (u64)AOS_EFAULT;
        return 0;
    }

    struct cap_inp_event ev;
    int got = 0;
    if ((flags & 1ull) == 0) {
        got = capstone_inp_try_pop(&ev);
        if (!got) {
            (void)kcap2_inp_recv_state((u8 *)doms, sizeof doms, (i64)d, 0, 0);
            f[F_RAX] = (u64)AOS_EAGAIN;
            return 0;
        }
    } else {
        i64 exp = kcap2_inp_recv_state((u8 *)doms, sizeof doms, (i64)d, 1, (i64)clock_ns());
        u64 srf = 0;
        if (capstone_inp_try_pop(&ev)) {
            capstone_inp_clear_waiter(d);
            got = 1;
        } else if (exp == 1) {
            capstone_inp_clear_waiter(d);
            f[F_RAX] = (u64)AOS_EIO;
            return 0;
        } else if (capstone_inp_arm_wait(d, &ev, &srf)) {
            got = 1;
        } else {
            if (dom_is_live_slot(d)) {
                (void)kcap2_inp_recv_state((u8 *)doms, sizeof doms, (i64)d, 2, 0);
                f[F_RIP] -= 2;
            }
            return cap_resched_unlock_sched(f, c, srf);
        }
    }
    (void)kcap2_inp_recv_state((u8 *)doms, sizeof doms, (i64)d, 0, 0);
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

int capstone_syscall_dispatch(unsigned d, unsigned c, u64 *f) {
    u64 entry_gen = doms[d].dom_gen;
    __atomic_add_fetch(&doms[d].active_syscalls, 1, __ATOMIC_SEQ_CST);
    __atomic_thread_fence(__ATOMIC_SEQ_CST);
    if (!kcap2_sys_check_op((const u8 *)doms, sizeof doms, st, ST_LEN, (i64)(0u | (d << 8)), (i64)entry_gen)) {
        __atomic_sub_fetch(&doms[d].active_syscalls, 1, __ATOMIC_SEQ_CST);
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
    {
        u64 hst[6] = {g_test_files_cut_flush, g_test_files_fail_flush, g_test_files_cut_mask,
                      (u64)g_test_afs_picker_bump, g_test_v21_ks_cut_op, g_test_v21_ks_fail_op};
        i64 ha = kcap_test_leaf_sys_hook((u8 *)hst, sizeof hst, (const u8 *)f, CTX_BYTES, doms[d].dom_id, 0);
        g_test_files_cut_flush = (u32)hst[0];
        g_test_files_fail_flush = (u32)hst[1];
        if (ha == 1) {
            if (g_test_files_cut_mask)
                __asm__ volatile("outw %0, %1" ::"a"((u16)g_test_files_cut_mask), "d"((u16)0x5f0));
            g_test_files_cut_mask = 0;
            sw = cap_end_and_resched(d, c, f, END_FAULT, -1);
            break;
        }
        if (ha == 2) {
            f[F_RAX] = (u64)AOS_EIO;
            break;
        }
        if (ha == 3) {
            u8 pq[24];
            g_test_afs_picker_reqs++;
            if (dom_copy_from_user(d, pq, f[F_RDX] + 72, sizeof pq) && g64(pq, 8) != 0 && g_test_afs_picker_bump == 1) {
                u64 prf = spin_lock_irqsave(&permit_lock);
                g_space_epoch[2] += 2;
                spin_unlock_irqrestore(&permit_lock, prf);
                g_test_afs_picker_bump = 2;
            }
        }
    }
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
        i64 ti = kcap2_sys_check_op((const u8 *)doms, sizeof doms, st, ST_LEN, (i64)(1u | (d << 8)),
                                    cap_obj_permit(d, f[F_RDI], AOS_R_KILL));
        if (ti < 0) {
            f[F_RAX] = (u64)AOS_EPERM;
            break;
        }
        unsigned t = (unsigned)ti;
        u64 srf = spin_lock_irqsave(&sched_lock);
        if (!dom_is_live_slot(t)) {
            spin_unlock_irqrestore(&sched_lock, srf);
            f[F_RAX] = (u64)AOS_ESTALE;
            break;
        }
        cut1_end_locked(t, END_KILLED, -1);
        if (t == d) {
            resched_locked(f, c);
            sw = 1;
        } else {
            (void)cap_slot_on_cpu_mask(t, 0, 1);
            f[F_RAX] = 0;
        }
        spin_unlock_irqrestore(&sched_lock, srf);
        break;
    }
    case SYS_CAP_INSPECT: {
        u64 slot = f[F_RDI];
        u64 prf = spin_lock_irqsave(&permit_lock);
        i64 ok = (slot < CAP_SLOTS) ? cap_check(caps_of(d), CAPS_DOM, objs, OBJS_LEN, (i64)slot, 0) : 0;
        (void)kcap2_sys_misc_op(caps_of(d), CAPS_DOM, (u8 *)f, CTX_BYTES, (i64)(slot << 8), ok);
        spin_unlock_irqrestore(&permit_lock, prf);
        break;
    }
    case SYS_IRQ_REGISTER:
    case SYS_IRQ_ACK: {
        i64 w = kcap2_sys_check_op((const u8 *)doms, sizeof doms, st, ST_LEN, (i64)(3u | (d << 8)),
                                   cap_obj_permit(d, f[F_RDI], AOS_R_USE));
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
        /* Sol M1 / Neon H4: reject unauthorized callers & missing CAP_KEYSTORE BEFORE g_ks_op_mutex! */
        u64 rdx_out = BOOT_ERR_CLEAN;
        i64 kerr = !kcap2_sys_check_op((const u8 *)doms, sizeof doms, st, ST_LEN, (i64)(2u | (d << 8)),
                                       cap_obj_permit(d, CAP_KEYSTORE, AOS_R_USE))
                       ? AOS_EPERM
                       : (doms[d].dom_id == DOM_FILES ? afs_keystore_gate(d, f[F_RSI]) : 0);
        if (kerr != 0) {
            f[F_RAX] = (u64)kerr;
            f[F_RDX] = BOOT_ERR_CLEAN;
            break;
        }
#ifdef CAPSTONE_W1_TESTS
        u64 khst[6] = {0, 0, 0, 0, g_test_v21_ks_cut_op, g_test_v21_ks_fail_op};
        i64 kha = kcap_test_leaf_sys_hook((u8 *)khst, sizeof khst, (const u8 *)f, CTX_BYTES, doms[d].dom_id, 1);
        g_test_v21_ks_cut_op = (u32)khst[4];
        g_test_v21_ks_fail_op = (u32)khst[5];
        if (kha == 1) {
            sw = cap_end_and_resched(d, c, f, END_FAULT, -1);
            break;
        }
        if (kha == 2) {
            f[F_RAX] = (u64)AOS_EIO;
            f[F_RDX] = BOOT_ERR_INDET;
            break;
        }
#endif
        /* Execute KeystoreOpMutex / CRB MMIO / AEAD with IRQs enabled per V2.1 §2.3 so SMP
         * TLB shootdown IPIs and device IRQs are serviced without blocking on TPM host I/O. */
        __asm__ volatile("sti" ::: "memory");
        f[F_RAX] = (u64)kkeystore_syscall(d, doms[d].dom_id, doms[d].dom_gen,
                                          f[F_RDI], f[F_RSI], f[F_RDX], f[F_R10], f[F_R8], f[F_R9], &rdx_out);
        __asm__ volatile("cli" ::: "memory");
        f[F_RDX] = rdx_out;
        break;
    }
    default: f[F_RAX] = (u64)AOS_ENOSYS; break;
    }

    __atomic_sub_fetch(&doms[d].active_syscalls, 1, __ATOMIC_SEQ_CST);
    if (g_wave3_mode) (void)netbroker_step();
    if (sw > 0 || !sysret_ok(f)) {
        ++percpu[c].sysret_slow;
        return 0;
    }
    ++percpu[c].sysret_fast;
    return 1;
}

#ifdef CAPSTONE_W1_TESTS
#include "kcapstone_w1_tests.inc"
#include "kcapstone_w2_tests.inc"
#include "kcapstone_w3_tests.inc"
#include "kcapstone_fs_tests.inc"
#endif

struct aosb1_par_ctx {
    const u8 *buf;
    u64 len;
    u64 nchunks;
    u8 (*cids)[32];
    volatile u64 next_idx;
    volatile int err;
};
static u8 cap_merkle_scratch[MAX_CPUS][512];

static void aosb1_merkle_worker(unsigned cpu, void *arg) {
    struct aosb1_par_ctx *ctx = (struct aosb1_par_ctx *)arg;
    u8 *sc = cap_merkle_scratch[cpu < MAX_CPUS ? cpu : 0];
    for (;;) {
        u64 i = __atomic_fetch_add(&ctx->next_idx, 1, __ATOMIC_RELAXED);
        if (i >= ctx->nchunks) break;
        u64 off = i * 4096ull;
        u64 clen = ctx->len - off < 4096ull ? ctx->len - off : 4096ull;
        if (cap_aosb1_leaf(ctx->buf + off, (i64)clen, ctx->cids[i], 32, sc, 512) != 0)
            __atomic_store_n(&ctx->err, 1, __ATOMIC_RELAXED);
    }
}

static int aosb1_merkle_par(const u8 *buf, u64 len, u64 nchunks, u8 (*cids)[32]) {
    struct aosb1_par_ctx ctx = {buf, len, nchunks, cids, 0, 0};
    stage1_par_run(aosb1_merkle_worker, &ctx);
    return ctx.err == 0;
}

/* Wake currently idle vCPUs (P_CUR < 0) so IPC wakes and spawns never starve APs and never
 * blast spurious IPIs to busy vCPUs already running Ring-3 domains. */
static void kick_idle_cpus(void) {
    unsigned me = cpu_id();
    for (unsigned c = 0; c < ncpu; ++c) {
        if (c == me) continue;
        if ((i64)g64(st, ST_CPU(c) + P_CUR) < 0) kick_cpu(c);
    }
}

static void stage1_verify_elf(const u8 *buf, u64 len, const u8 want_cid[32], u32 dom_id,
                              const char *e_cid, const char *e_elf, const char *e_snap) {
    u8 got_cid[32];
    if (!aosb1_merkle_cid(buf, len, got_cid) || !mem_eq(got_cid, want_cid, 32)) boot_err("ERR_CORRUPT", e_cid);
    if (!elf_verify_budget(buf, len)) boot_err("ERR_CORRUPT", e_elf);
    if (!store_snapshot(dom_id, buf, len)) boot_err("ERR_LIMIT", e_snap);
}

/* ---- Boot Stage 1: full verified boot from AOSC -> AOSSLOT1 -> Ed25519 -> AOSU1 -> AOSB1 -> vdev_reset -> init ---- */
_Noreturn void capstone_boot_stage1(void) {
    g_b1_boot_ns = clock_ns();
#ifdef CAPSTONE_W1_TESTS
    capstone_read_reg_tag();
#endif
    /* 1. Verify G_BOOT_INFO & G_FLOOR_MMIO. */
    const struct boot_info_cap *bi = (const struct boot_info_cap *)(uintptr_t)G_BOOT_INFO;
#if defined(CAPSTONE_V21_REQUIRE_TPM) && CAPSTONE_V21_REQUIRE_TPM
    i64 bi_rc = kcap_leaf_check_boot_info((const u8 *)bi, sizeof *bi, 1);
#else
    i64 bi_rc = kcap_leaf_check_boot_info((const u8 *)bi, sizeof *bi, 0);
#endif
    if (bi_rc == -1) boot_err("ERR_CORRUPT", "boot_info");
    if (bi_rc == -2) boot_err("ERR_TPM_FAULT", "tpm_required");
    if (bi->flags & G_BOOT_INFO_FLAG_TPM) {
        g_floor_svn = 0;
#ifdef CAPSTONE_W1_TESTS
        if (bi->test_mode == 201 || bi->test_mode == 202 || bi->test_mode == 206) {
            u8 dummy_h[32];
            memset(dummy_h, 0, 32);
            ktpm_run_w1_test(bi->test_mode, dummy_h, 1);
        }
#endif
    } else {
        if (floor_rd32(FLOOR_REG_MAGIC) != FLOOR_MAGIC_LE) boot_err("ERR_CORRUPT", "floor_mmio");
        g_floor_svn = floor_rd32(FLOOR_REG_CUR_SVN);
    }

    /* 2. Read Region 0 (dual-mirror AOSC at sectors 0..15) into non-DMA buffer:
     *    check cap_aosc_valid on both mirrors FIRST, select highest valid bcb_seq,
     *    and ONLY THEN require cap_aosc_check >= 0 on that selected mirror! */
    if (blk_kernel_read_timeout(0, 8192, 500) != 0) boot_err("ERR_DEV_FAULT", "aosc_read");
    memcpy(cap_aosc_buf, pa_ptr(G_DMA_STAGE), 8192);
    i64 v0 = cap_aosc_valid(cap_aosc_buf, 128);
    i64 v1 = cap_aosc_valid(cap_aosc_buf + 4096, 128);
    i64 msel = kcap_leaf_select_aosc(cap_aosc_buf, 8192, v0, v1);
    if (msel < 0) boot_err("ERR_CORRUPT", msel == -1 ? "aosc_conflict" : "aosc_invalid");
    const u8 *aosc = msel ? (cap_aosc_buf + 4096) : cap_aosc_buf;
    i64 active_slot = cap_aosc_check(aosc, 128);
    if (active_slot < 0) boot_err("ERR_CORRUPT", "aosc_not_bootable");
    if (active_slot != 0) boot_err("ERR_CORRUPT", "aosc_slot_b_unsupported");
    u8 aosc_release_a[32];
    memcpy(aosc_release_a, aosc + 32, 32);

    /* 3. Incremental pre-authentication AOSSLOT1 check: read ONLY sector 16 (512 B) FIRST! */
    u8 sec0[512];
    if (blk_kernel_read_timeout(CAP_SLOT_A_SECTOR, 512, 500) != 0) boot_err("ERR_DEV_FAULT", "slot_hdr_read");
    memcpy(sec0, pa_ptr(G_DMA_STAGE), 512);
    u64 sp_caps[2] = {CAP_SLOT_A_CAP, sizeof cap_verify_buf};
    u8 *sp_out = cap_aosu1_buf + 65544;
    if (kcap_leaf_slot_prefetch_plan(sec0, sizeof sec0, (const u8 *)sp_caps, sizeof sp_caps, sp_out, 64) != 0 ||
        cap_aosslot1_frame_check(sp_out, 20, (i64)CAP_SLOT_A_CAP) < 0)
        boot_err("ERR_CORRUPT", "slot_frame");
    u32 n1 = (u32)g64(sp_out, 24);
    u64 rem1 = g64(sp_out, 40), rd_off = g64(sp_out, 48), fetch_len = g64(sp_out, 56);
    if (rem1 > 0 && !blk_read_slot_bytes(rd_off, fetch_len, cap_verify_buf)) boot_err("ERR_CORRUPT", "aosu1_read");
    if (kcap2_stage1_slot_copy(sec0, sizeof sec0, cap_verify_buf, sizeof cap_verify_buf, cap_aosu1_buf, sizeof cap_aosu1_buf) != 0 ||
        cap_aosslot1_frame_check(sp_out, 20, (i64)CAP_SLOT_A_CAP) < 0)
        boot_err("ERR_CORRUPT", "slot_frame");
    u32 n2 = (u32)g64(sp_out, 24);
    u64 want_sig = g64(sp_out, 32), from_pref = g64(sp_out, 40);
    if (from_pref > 0) memcpy(cap_sig_buf, cap_verify_buf + rem1, from_pref);
    if (want_sig > from_pref && !blk_read_slot_bytes(16ull + (u64)n1 + from_pref, want_sig - from_pref, cap_sig_buf + from_pref))
        boot_err("ERR_CORRUPT", "sig_read");
    u32 n3 = g32(cap_sig_buf, n2);
    p32(sp_out, 16, n3);
    i64 payload_base = cap_aosslot1_frame_check(sp_out, 20, (i64)CAP_SLOT_A_CAP);
    if (payload_base < 0 || n3 != 0) boot_err("ERR_CORRUPT", "slot_frame");

    /* 4. Verify sha256(AOSU1_wire) == AOSC.release_a and canonical SigBlock + Ed25519 signature. */
    u8 aosu1_hash[32];
    if (cap_sha256(cap_aosu1_buf, (i64)n1, aosu1_hash, 32, cap_scratch, 512) != 0) boot_err("ERR_CORRUPT", "sha256");
    if (!mem_eq(aosu1_hash, aosc_release_a, 32)) boot_err("ERR_CORRUPT", "release_digest");

    u64 sig_entries_5x[16 * 5];
    memset(sig_entries_5x, 0, sizeof sig_entries_5x);
    u64 sc_chk[4] = {0, 0, 0, (u64)n2 << 8};
    i64 sc_rc = kcap2_stage1_sig_op(cap_sig_buf, sizeof cap_sig_buf, (u8 *)sig_entries_5x, sizeof sig_entries_5x,
                                    (const u8 *)sc_chk, sizeof sc_chk);
    if (sc_rc < 0) boot_err("ERR_CORRUPT", sc_rc == -1 ? "sigblock_frame" : "sigblock_order");
    u8 sig_cnt = (u8)sc_rc;

    u8 stmt[48], sig_keys[64];
    p64(stmt, 0, (u64)-1);
    if (kcap_leaf_sig_classify(cap_sig_buf, sizeof cap_sig_buf, aosu1_hash, 32, stmt, sizeof stmt) != 0)
        boot_err("ERR_CORRUPT", "sigblock_frame");
    memcpy(sig_keys, CAP_AOST1_KEY_ID, 32);
    memcpy(sig_keys + 32, CAP_AOST1_PLAT_KEY_ID, 32);
    u64 n_valid = 0, prev_ord = 0;
    int ed_fail = 0, pq_fail = 0;
#if CAP_PQ_STAGE1_ACTIVE
    g_pq_verify_cycles = 0;
    g_pq_verify_count = 0;
    if ((((u64)(uintptr_t)cap_pq_scratch) & 4095ull) != 0ull ||
        (u64)(uintptr_t)cap_pq_scratch + sizeof cap_pq_scratch > G_POOL)
        boot_err("ERR_CORRUPT", "pq_scratch_bounds");
#endif
    u8 keys_stmt[72];
    memcpy(keys_stmt, CAP_AOST1_ED_PK, 32);
    memcpy(keys_stmt + 32, stmt, 40);
    for (unsigned i = 0; i < sig_cnt; ++i) {
        u64 sc_io[6] = {i, prev_ord, 0, 0, 0, 0};
        if (kcap_leaf_sig_classify(cap_sig_buf, sizeof cap_sig_buf, sig_keys, sizeof sig_keys,
                                   (u8 *)sc_io, sizeof sc_io) != 0)
            boot_err("ERR_CORRUPT", "sigblock_frame");
        u64 ed_ok = 0ull, pq_ok = 0ull;
        prev_ord = sc_io[0];
        if (sc_io[2]) {
            u8 pksig[96];
            p64(pksig, 0, (u64)i << 8);
            (void)kcap2_stage1_sig_prep(cap_sig_buf, sizeof cap_sig_buf, keys_stmt, sizeof keys_stmt, pksig, sizeof pksig);
            ed_ok = (cap_ed25519_verify(pksig, 96, stmt, 40, cap_scratch, sizeof cap_scratch) == 1) ? 1ull : 0ull;
            cap_zero_bytes(pksig, sizeof pksig);
            if (!ed_ok) ed_fail = 1;
#if CAP_PQ_STAGE1_ACTIVE
            else {
                p64(cap_pq_msg_and_sig, 0, 1ull | ((u64)i << 8));
                (void)kcap2_stage1_sig_prep(cap_sig_buf, sizeof cap_sig_buf, keys_stmt, sizeof keys_stmt,
                                            cap_pq_msg_and_sig, sizeof cap_pq_msg_and_sig);
                u64 pq_t0 = cap_rdtsc_ser();
                i64 pq_rc = cap_mldsa65_verify(CAP_AOST1_ML_PK, CAP_MLDSA65_PK_BYTES,
                                               cap_pq_msg_and_sig, sizeof cap_pq_msg_and_sig,
                                               cap_pq_scratch, sizeof cap_pq_scratch);
                u64 pq_t1 = cap_rdtsc_ser();
                cap_zero_bytes(cap_pq_msg_and_sig, sizeof cap_pq_msg_and_sig);
                g_pq_verify_cycles += (pq_t1 - pq_t0);
                ++g_pq_verify_count;
                pq_ok = (pq_rc == 0) ? 1ull : 0ull;
                if (!pq_ok) pq_fail = 1;
            }
#endif
        }
        sc_io[3] = 1ull | ((u64)i << 8) | ((ed_ok | (pq_ok << 1) | ((u64)CAP_PQ_STAGE1_ACTIVE << 2)) << 16);
        if (kcap2_stage1_sig_op(cap_sig_buf, sizeof cap_sig_buf, (u8 *)sig_entries_5x, sizeof sig_entries_5x,
                                (const u8 *)sc_io, sizeof sc_io) == 1)
            ++n_valid;
    }
    if (kkeystore_stage1_verify_sigs(1, (u64)sig_cnt, (u64)CAP_THR_RELEASE,
                                     sig_entries_5x, CAP_PQ_STAGE1_ACTIVE) != 1) {
        if (ed_fail) boot_err("ERR_SIG", "ed25519");
        if (pq_fail) boot_err("ERR_PQ_SIG", "mldsa65");
        boot_err("ERR_SIG", "threshold");
    }
    (void)cap_rdtsc_ser;

    /* 5. Parse & validate signed AOSU1_wire + Root 3 cap_ba_release_admit + kernel_cid + 6 policy digests. */
    u8 pdigs[12 * 32];
    const u8 *const pd_src[12] = {
        bi->kernel_sha256, CAP_DIGEST_AOSP1, CAP_DIGEST_AOSBS1, CAP_DIGEST_AOSD1,
        CAP_DIGEST_AOSH1,  CAP_DIGEST_AOSN1, CAP_DIGEST_AOSN1_NEG, CAP_DIGEST_AOSI1,
        CAP_DIGEST_AOSI1_NEG, CAP_DIGEST_AOSI1_W1, CAP_DIGEST_AOSI1_MC, CAP_DIGEST_AOSI1_W2,
    };
    for (unsigned i = 0; i < 12; ++i) memcpy(pdigs + i * 32, pd_src[i], 32);
    u64 ba_out[27] = {n1, n_valid, CAP_THR_RELEASE, CAP_TRUST_EPOCH, g_floor_svn, CAP_DEVICE_CLASS, CAP_TIER};
    i64 pmode = kcap2_stage1_ba_policy(cap_aosu1_buf, sizeof cap_aosu1_buf, pdigs, sizeof pdigs,
                                       (u8 *)ba_out, sizeof ba_out);
    if (pmode == -10 || pmode == -11) boot_err("ERR_CORRUPT", pmode == -10 ? "aosu1_hdr" : "non_rotation");
    u32 rel_svn = (u32)ba_out[22];
    u64 kernel_sz = ba_out[24], init_sz = ba_out[25];
    u16 app_cnt = (u16)ba_out[26];
    const u8 *init_cid = cap_aosu1_buf + 91, *d_aosp1 = cap_aosu1_buf + 131, *d_aosbs1 = cap_aosu1_buf + 163;

    if (bi->flags & G_BOOT_INFO_FLAG_TPM) {
#ifdef CAPSTONE_W1_TESTS
        if (bi->test_mode == 2106ull) boot_err("ERR_PQ_SIG", "inject_pq_reject");
#endif
        const char *tpm_err = "ERR_TPM_FAULT", *tpm_reason = "tpm_init";
        if (ktpm_stage1_init(aosu1_hash, rel_svn, (u8)CAP_PQ_STAGE1_ACTIVE,
                             &tpm_err, &tpm_reason) != 0)
            boot_err(tpm_err, tpm_reason);
        g_floor_svn = g_tpm_effective_svn;
        ba_out[10] = g_floor_svn;
        kkeystore_init_root(rel_svn);
#ifdef CAPSTONE_W1_TESTS
        if (bi->test_mode == 203ull || bi->test_mode == 204ull || bi->test_mode == 205ull)
            ktpm_run_w1_test(bi->test_mode, aosu1_hash, rel_svn);
        if (bi->test_mode >= 2100ull && bi->test_mode <= 2105ull)
            kkeystore_run_v21_test(bi->test_mode - 2000ull, rel_svn);
        if (g_v21_reg_id == 1) kkeystore_run_v21_genesis_crash_setup(rel_svn);
        if (g_v21_reg_id == 2) kkeystore_run_v21_gen1_sb_crash_setup(rel_svn);
        if (g_v21_reg_id == 3) kkeystore_run_v21_test(106ull, rel_svn);
#endif
    }
    if (rel_svn < g_floor_svn) {
        cap_emit_log(0, rel_svn, g_floor_svn, 0, 0, 0, 0);
        boot_err("ERR_ROLLBACK", "svn_below_floor");
    }
    if (cap_ba_release_admit(ba_out, 144) != 1) boot_err("ERR_CORRUPT", "release_admit");
    if (pmode == -1 || pmode == -2) boot_err("ERR_CORRUPT", pmode == -1 ? "kernel_cid" : "policy_digest");
    afs_boot_verify_policy(d_aosp1, d_aosbs1);
    if (pmode < 0) boot_err("ERR_CORRUPT", "policy_digest_aosi1");
    g_multi_caller = (int)(pmode & 1);
    g_wave2_mode = (int)((pmode >> 1) & 1);
    g_wave3_mode = (int)((pmode >> 2) & 1);
    g_neg_probe_mode = (int)((pmode >> 3) & 1);

    /* 6 & 7. Pre-validate payload bounds, SysBundleRefs & tail in non-DMA AOSU1_wire, then coalesce init + all
     * bundles into ONE bounded non-DMA transfer when total payload fits in cap_verify_buf. */
    u64 region_len = CAP_SLOT_A_CAP - (u64)payload_base;
    u64 bp[5] = {n1, kernel_sz, init_sz, region_len, sizeof cap_verify_buf};
    i64 tp_rc = kcap_leaf_precheck_bundles(cap_aosu1_buf, sizeof cap_aosu1_buf, (const u8 *)bp, sizeof bp);
    if (tp_rc < 0) {
        static const char *const br[6] = {"app_row",      "bundle_bounds",  "bundle_too_big",
                                          "aosu1_tail",   "aosu1_trailing", "payload_bounds"};
        boot_err("ERR_CORRUPT", br[(-tp_rc - 1) < 6 ? (-tp_rc - 1) : 0]);
    }
    u64 pp[3] = {(u64)tp_rc, init_sz, sizeof cap_verify_buf};
    int batched = (int)kcap2_stage1_payload_plan((u8 *)pp, sizeof pp);
    if (!blk_read_slot_bytes((u64)payload_base + kernel_sz, pp[1], cap_verify_buf)) boot_err("ERR_CORRUPT", "init_read");
    stage1_verify_elf(cap_verify_buf, init_sz, init_cid, DOM_INIT, "init_cid", "init_elf", "init_snap");

    /* 7. Verify every bundle AOSA1 + AOSB1 Merkle + ELF budget from non-DMA copy, store snapshots. */
    i64 ap = 389;
    u64 seen_dom_mask = 0;
    for (u16 i = 0; i < app_cnt; ++i) {
        u64 br[5];
        ap = kcap_leaf_next_bundle_row(cap_aosu1_buf, sizeof cap_aosu1_buf, ap, (u8 *)br, sizeof br);
        if (ap < 0) boot_err("ERR_CORRUPT", "app_row");
        u16 slen = (u16)br[0];
        const u8 *aid = cap_aosu1_buf + br[1], *aosa1_dig = cap_aosu1_buf + br[2];
        u64 boff = br[3], blen = br[4];

        const u8 *bbuf = cap_verify_buf;
        if (batched) {
            bbuf = cap_verify_buf + (boff - kernel_sz);
        } else if (!blk_read_slot_bytes((u64)payload_base + boff, blen, cap_verify_buf)) {
            boot_err("ERR_CORRUPT", "bundle_read");
        }
        u8 binfo[152], hd[64];
        i64 bpr = kcap_leaf_boot_bundle_parse(bbuf, (i64)blen, (i64)blen, binfo, sizeof binfo);
        if (bpr < 0) boot_err("ERR_CORRUPT", bpr == -1 ? "aosa1_bounds" : bpr == -2 ? "aosa1_parse" : "bundle_size");
        u64 aosa1_len = g64(binfo, 0), ent_sz = g64(binfo, 16);
        if (cap_sha256(bbuf + 4, (i64)aosa1_len, hd, 32, cap_scratch, 512) != 0) boot_err("ERR_CORRUPT", "aosa1_digest");
        memcpy(hd + 32, aosa1_dig, 32);
        i64 bdom = kcap2_stage1_bundle_match(binfo, sizeof binfo, hd, sizeof hd, aid, (i64)slen);
        if (bdom < 0) boot_err("ERR_CORRUPT", bdom == -1 ? "aosa1_digest" : bdom == -2 ? "aosa1_appid" : "unknown_app_id");
        if (bdom >= 64 || (seen_dom_mask & (1ull << bdom))) boot_err("ERR_CORRUPT", "dup_dom_id");
        seen_dom_mask |= 1ull << bdom;
        stage1_verify_elf(bbuf + 4 + aosa1_len, ent_sz, binfo + 24, (u32)bdom,
                          "bundle_merkle", "bundle_elf", "bundle_snap");
    }

    /* 8. Clean VirtIO-Blk handoff: preload Region-3 A/B slots in TPM mode BEFORE resetting device! */
    if (bi->flags & G_BOOT_INFO_FLAG_TPM) kkeystore_stage1_preload_r3();
    if (capstone_blk_reset_sync(500) != 0) boot_err("ERR_DEV_TIMEOUT", "vdev_reset");

    g_aosu1_svn = rel_svn;
    static const u8 cap_objs[6][2] = {
        {OBJ_NETBROKER, OBJ_KIND_NETBROKER}, {OBJ_CONSENT, OBJ_CONSENT}, {OBJ_GPU, OBJ_GPU},
        {OBJ_INP, OBJ_INP},                  {OBJ_FLOOR, OBJ_FLOOR},     {OBJ_KEYSTORE, OBJ_KEYSTORE},
    };
    for (unsigned i = 0; i < 6; ++i)
        if (obj_init(objs, OBJS_LEN, cap_objs[i][0], 255, cap_objs[i][1]) != 0) panic("capstone obj");
    (void)kcap2_stage1_reset_tables(g_cap32_tbl, sizeof g_cap32_tbl, (u8 *)g_consent_bind, sizeof g_consent_bind,
                                    (u8 *)g_consent_tickets, sizeof g_consent_tickets);
    g_live_egress_epoch = 1;
    g_ev_m_gen = 1;
    g_space_epoch[1] = g_space_epoch[2] = g_space_epoch[3] = 2;
    if (g_wave2_mode) {
        if (!capstone_gpu_boot_init()) boot_err("ERR_DEV_FAULT", "gpu_init");
        capstone_inp_boot_init();
    }
    if (g_wave3_mode) netbroker_boot_init();

    cap_emit_log(1, g_aosu1_svn, g_floor_svn, app_cnt, (u64)g_multi_caller, 0, 0);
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
    if ((bi->test_mode >= 132 && bi->test_mode <= 299) || bi->test_mode >= 2100) boot_err("ERR_NOSYS", "test_mode_disabled");
#endif

    /* 9. Spawn init (dom_id = 2) from verified non-DMA snapshot and run SMP scheduler + Cut-2 reaper! */
    g_b1_stage1_done_ns = clock_ns();
    i64 init_h = spawn_from_snapshot(DOM_INIT, -1);
    if (init_h < 0) boot_err("ERR_LIMIT", "spawn_init");
    g_init_slot = (int)((u64)init_h >> 52);

    u32 all = (1u << ncpu) - 1;
    u64 count = lapic_khz * 1000 / 1000; /* 1 ms quantum */
    p64(st, ST_STOP, 0);
    if (ncpu > 1) sched_start_aps(all & ~1u, count);
    lapic_timer(LAPIC, LAPIC_LEN, 0x20000u | VEC_TIMER, (i64)count);
    __atomic_store_n(&percpu[0].stopped, 0, __ATOMIC_RELEASE);
    __atomic_store_n(&percpu[0].timer_on, 1, __ATOMIC_RELEASE);

#ifdef CAPSTONE_W1_TESTS
    _Static_assert(CAP_BLK == 2 && BLK_OP_INIT == 9 && offsetof(struct dom, cr3) == 32 &&
                       offsetof(struct dom, active_syscalls) == 416,
                   "V2.1 test ABI mismatch with capstone_kcap_test_leaves.aln");
    u64 vt[12] = {(bi->flags & G_BOOT_INFO_FLAG_TPM) ? (u64)g_v21_reg_id : 0ull};
#endif
    u64 t0 = rdtsc(), max_run = 30000ull * tsc_khz;
    __asm__ volatile("cli" ::: "memory");
    /* Latch an immediate VEC_KICK on CPU 0 (delivered at the first sti;hlt) so DOM_INIT starts without a 1 ms wait. */
    (void)ipi_send(LAPIC, LAPIC_LEN, 0, 0x4000 | VEC_KICK);
    while (!__atomic_load_n(&g_init_done, __ATOMIC_ACQUIRE)) {
        while (capstone_reaper_step() || (g_wave3_mode && netbroker_step())) {
        }
#ifdef CAPSTONE_W1_TESTS
        if (vt[0] >= 4 && vt[0] <= 6) {
            vt[1] = (u64)__atomic_load_n(&g_v21_init_saw_files_ready, __ATOMIC_ACQUIRE);
            vt[2] = (u64)__atomic_load_n(&g_blk_inflight_r3_write, __ATOMIC_ACQUIRE);
            i64 va = kcap_test_leaf_v21_loop_step((const u8 *)doms, sizeof doms, st, ST_LEN, (u8 *)vt, sizeof vt);
            if (va == 1 || va == 2) {
                u64 srf = spin_lock_irqsave(&sched_lock);
                cut1_end_locked((unsigned)vt[10], END_FAULT, -1);
                spin_unlock_irqrestore(&sched_lock, srf);
                if (va == 2) {
                    (void)capstone_reaper_step();
                    if (__atomic_load_n(&g_deferred_files_slot, __ATOMIC_ACQUIRE) == (int)vt[10] &&
                        kkeystore_r3_inflight_count() == 1u)
                        vt[7] = 1;
                }
            } else if (va == 3) {
                u64 fake_f[24];
                (void)kcap_test_leaf_v21_setup((u8 *)doms, sizeof doms, (u8 *)fake_f, sizeof fake_f, 1, 0);
                if (sys_blk_io_cap((unsigned)vt[10], fake_f) == AOS_EIO &&
                    __atomic_load_n(&g_blk_inflight_r3_write, __ATOMIC_ACQUIRE) != 0 &&
                    kkeystore_r3_inflight_count() == 1u)
                    vt[9] = 1;
            }
        }
#endif
        if (__atomic_load_n(&g_init_done, __ATOMIC_ACQUIRE)) break;
        if (rdtsc() - t0 > max_run) {
            print("CAPSTONE_TIMEOUT\n");
            g_init_exit_code = 1;
            break;
        }
        __asm__ volatile("sti; hlt; cli" ::: "memory");
    }
#ifdef CAPSTONE_W1_TESTS
    if (vt[0] >= 4 && vt[0] <= 6) {
        u8 tbuf[256];
        u64 fc[20] = {vt[0], 0, 0, 0, (u64)(i64)g_init_exit_code, g_tpm_effective_svn, vt[3], vt[4], vt[5], vt[6], vt[7], vt[9]};
        for (;;) {
            fc[12] = (u64)(i64)__atomic_load_n(&g_deferred_files_slot, __ATOMIC_ACQUIRE);
            fc[13] = __atomic_load_n(&g_deferred_files_requeue_gen, __ATOMIC_ACQUIRE);
            fc[14] = kkeystore_r3_inflight_count();
            fc[15] = kkeystore_test_tx_token();
            fc[16] = kkeystore_test_reap_pending();
            fc[17] = (u64)kkeystore_test_bitmap_ready();
            i64 act = kcap_test_leaf_v21_post_fsm((u8 *)doms, sizeof doms, st, ST_LEN, (u8 *)fc, sizeof fc);
            if (act == 0) break;
            if (act == 1) {
                while (capstone_reaper_step()) {
                }
                fc[18] = (u64)g_blk_inflight_r3_write;
            } else if (act == 2) (void)capstone_reaper_step();
            else if (act == 3) {
                u64 srf = spin_lock_irqsave(&sched_lock);
                cut1_end_locked((unsigned)fc[18], END_FAULT, -1);
                spin_unlock_irqrestore(&sched_lock, srf);
            } else if (act == 4) {
                u64 fgen = doms[(unsigned)fc[2]].dom_gen, fcap = kkeystore_test_mint_files_cap(fgen), rdx_r = 0;
                u8 res_b[24];
                (void)kcap_test_leaf_v21_setup((u8 *)doms, sizeof doms, res_b, sizeof res_b, 0, (i64)kkeystore_test_cur_gen());
                i64 r_rc = fcap ? kkeystore_syscall(ST_ND, DOM_FILES, fgen, fcap, KS_OP_AOSK_RESERVE, 0, 0, (u64)res_b, 24u, &rdx_r) : -1;
                if (r_rc == 0 && kkeystore_test_tx_token() != 0ULL) __atomic_add_fetch(&doms[(unsigned)fc[2]].active_syscalls, 1u, __ATOMIC_SEQ_CST);
                fc[19] = (u64)r_rc;
            } else if (act == 5) {
                __atomic_sub_fetch(&doms[(unsigned)fc[2]].active_syscalls, 1u, __ATOMIC_SEQ_CST);
                while (capstone_reaper_step()) {
                }
            } else if (act == 6) {
                spin_lock(&lifecycle_lock);
                i64 sp_rc = spawn_from_snapshot(DOM_FILES, -1);
                spin_unlock(&lifecycle_lock);
                int fs3 = find_live_slot_by_dom_id(DOM_FILES), rok = 0;
                if (sp_rc >= 0 && fs3 >= 0) {
                    u64 fva = U_HEAP + 120ull * PG, fcap3 = kkeystore_test_mint_files_cap(doms[(unsigned)fs3].dom_gen), rdx3 = 0;
                    rok = (sys_mem_cap((unsigned)fs3, SYS_MEM_ALLOC_PAGES, fva, 1) == 1 && fcap3 &&
                           kkeystore_syscall((unsigned)fs3, DOM_FILES, doms[(unsigned)fs3].dom_gen, fcap3,
                                             KS_OP_AOSK_RECONCILE, 0, 0, fva, 56u, &rdx3) == 0 &&
                           kkeystore_test_bitmap_ready() == 1);
                    fc[2] = (u64)fs3;
                }
                fc[19] = (u64)rok;
            } else if (act == 7) {
                u32 lba = (u32)(fc[18] & 0xffffu), clr = (u32)(fc[18] >> 16);
                u64 rf = spin_lock_irqsave(&frame_lock);
                int adm = kkeystore_r3_write_admit_locked(lba);
                if (adm) {
                    g_blk_inflight_r3_write = 1;
                    g_blk_inflight_r3_lba = lba;
                    g_blk_inflight_r3_phys = G_DMA_R3_BOUNCE;
                    if (clr) capstone_blk_clear_r3_inflight_locked(1);
                }
                spin_unlock_irqrestore(&frame_lock, rf);
                fc[19] = (u64)adm;
            } else if (act == 8) {
                u64 tgen = doms[(unsigned)fc[2]].dom_gen + 100ull;
                (void)kcap_test_leaf_v21_setup((u8 *)doms, sizeof doms, tbuf, sizeof tbuf, 2 | ((i64)fc[2] << 8), (i64)tgen);
                __atomic_store_n(&g_test_force_tlb_fail, 1, __ATOMIC_RELEASE);
                enqueue_reaper((unsigned)fc[2], tgen);
                (void)capstone_reaper_step();
            } else if (act == 9) fc[19] = (u64)capstone_try_finish_deferred_files();
            else if (act == 10) {
                (void)kkeystore_on_dom_cut2(DOM_FILES, doms[(unsigned)fc[2]].dom_gen + 1ull);
                cap_lc_lock();
                __atomic_store_n(&g_deferred_files_requeue_gen, 0ULL, __ATOMIC_RELEASE);
                __atomic_store_n(&g_deferred_files_slot, (int)fc[2], __ATOMIC_RELEASE);
                cap_lc_unlock();
                fc[19] = (u64)capstone_try_finish_deferred_files();
            } else if (act == 11) {
                cap_lc_lock();
                __atomic_store_n(&g_deferred_files_slot, -1, __ATOMIC_RELEASE);
                doms[(unsigned)fc[2]].quarantined = doms[(unsigned)fc[2]].used = 0;
                cap_lc_unlock();
            } else if (act == 12) {
                u64 fgen = doms[(unsigned)fc[2]].dom_gen, fcap = kkeystore_test_mint_files_cap(fgen), r1 = 99u, r2 = 99u;
                i64 ph = fcap ? upt_lookup(dom_pt((unsigned)fc[2]), PG, (i64)U_HEAP, 1) : -1;
                if (ph >= 0) {
                    (void)kcap_test_leaf_v21_setup((u8 *)doms, sizeof doms, pa_ptr((u64)ph), PG, 4, (i64)kkeystore_test_cur_gen());
                    i64 rc1 = kkeystore_syscall((unsigned)fc[2], DOM_FILES, fgen, fcap, KS_OP_AOSK_RESERVE, 0, 0, U_HEAP + 4080ULL, 24u, &r1);
                    kkeystore_test_reset_bitmap_ready();
                    i64 rc2 = kkeystore_syscall((unsigned)fc[2], DOM_FILES, fgen, fcap, KS_OP_AOSK_RECONCILE, 0, 0, U_HEAP + 4096ULL, 56u, &r2);
                    fc[19] = (u64)(rc1 == AOS_EFAULT && r1 == BOOT_ERR_CLEAN && rc2 == AOS_EFAULT && r2 == BOOT_ERR_CLEAN);
                } else fc[19] = 0;
            } else if (act == 13) {
                static u8 fake_sec[4096];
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
        int fse = (int)(i64)fc[2];
        u64 fm[10] = {vt[0], fc[19], (u64)g_init_exit_code, fc[6], fc[10], fc[7], fc[18],
                      kkeystore_r3_inflight_count(), fse >= 0 ? doms[(unsigned)fse].dom_gen : 0ull,
                      fse >= 0 ? (u64)doms[(unsigned)fse].svc_ready : 0ull};
        memcpy(tbuf, fm, sizeof fm);
        i64 tn = kcap_test_leaf_v21_fmt(tbuf, sizeof tbuf);
        if (tn > 0) uart_write((const char *)tbuf, (size_t)tn);
    }
#endif
    __atomic_store_n((u64 *)(st + ST_STOP), 1, __ATOMIC_RELEASE);
    if (ncpu > 1) (void)sched_stop_aps(all & ~1u);
    while (capstone_reaper_step()) {
    }
    if (g_init_exit_code != 0) cap_emit_log(3, (u64)(i64)g_init_exit_code, 0, 0, 0, 0, 0);
#ifdef CAPSTONE_W1_TESTS
    if (bi->test_mode == 207) {
        u8 pb[256];
        p64(pb, 0, 7);
        p64(pb, 8, g_test_afs_picker_reqs);
        p64(pb, 16, g_test_afs_picker_bump == 2 ? 1u : 0u);
        i64 pn = kcap_test_leaf_v21_fmt(pb, sizeof pb);
        if (pn > 0) uart_write((const char *)pb, (size_t)pn);
    }
#endif
    cap_emit_log(4, g_max_vcpu_tsc_skew_us, g_max_vcpu_tsc_rtt_us,
                 (u64)__atomic_load_n(&g_b1_logged, __ATOMIC_ACQUIRE),
                 (u64)g_b1_s1_us, (u64)g_b1_sp_us, (u64)g_b1_ff_us);
    poweroff(g_init_exit_code != 0);
}
