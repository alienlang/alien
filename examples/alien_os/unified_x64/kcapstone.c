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
        u64 *ctx = (u64 *)(st + ST_DOM((unsigned)slot) + D_CTX);
        ctx[F_RIP] = 0x401f0000ull; /* hardware #PF on sibling vCPU -> Cut-1 */
        __atomic_store_n((u32 *)(st + ST_DOM((unsigned)slot) + D_STATE), DS_RUNNABLE, __ATOMIC_SEQ_CST);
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
static char g_v21_reg_tag[48];
static volatile int g_v21_init_saw_files_ready;
static volatile int g_test_force_tlb_fail;

static inline u8 cap_in8(u16 port) {
    u8 v;
    __asm__ volatile("inb %1, %0" : "=a"(v) : "Nd"(port));
    return v;
}

static void capstone_read_reg_tag(void) {
    u32 n = 0;
    g_v21_reg_tag[0] = '\0';
    if ((cap_in8(0x3fd) & 1u) == 0u) return;
    u8 c0 = cap_in8(0x3f8);
    if (c0 != 'v') return;
    g_v21_reg_tag[n++] = (char)c0;
    while (n + 1u < sizeof g_v21_reg_tag) {
        if ((cap_in8(0x3fd) & 1u) == 0u) break;
        u8 ch = cap_in8(0x3f8);
        if (ch == '\n' || ch == '\r' || ch == '\0') break;
        g_v21_reg_tag[n++] = (char)ch;
    }
    g_v21_reg_tag[n] = '\0';
}

static int capstone_reg_is(const char *name) {
    for (u32 i = 0;; ++i) {
        if (g_v21_reg_tag[i] != name[i]) return 0;
        if (name[i] == '\0') return 1;
    }
}
#endif

/* Non-DMA .bss scratch & verification buffers (outside G_DMA). */
static u8 cap_verify_buf[CAP_MAX_ELF_BYTES + 4100];
static u8 cap_aosu1_buf[65540];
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

static void cap_zero_bytes(void *p, u64 n) {
    volatile u8 *b = (volatile u8 *)p;
    for (u64 i = 0; i < n; ++i) b[i] = 0;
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
    u8 diff = 0;
    for (u64 i = 0; i < n; ++i) diff |= (u8)(a[i] ^ b[i]);
    return diff == 0;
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

static int mem_lt(const u8 *a, const u8 *b, u64 n) {
    for (u64 i = 0; i < n; ++i) {
        if (a[i] < b[i]) return 1;
        if (a[i] > b[i]) return 0;
    }
    return 0;
}

static int str_eq_len(const char *s, const u8 *b, u64 n) {
    u64 i = 0;
    while (i < n && s[i]) {
        if ((u8)s[i] != b[i]) return 0;
        ++i;
    }
    return i == n && s[i] == 0;
}

static int is_zero32(const u8 *p) {
    u8 acc = 0;
    for (unsigned i = 0; i < 32; ++i) acc |= p[i];
    return acc == 0;
}

static u16 rd_u16(const u8 *p, u64 off) { return (u16)(p[off] | ((u16)p[off + 1] << 8)); }
u16 cap_rd_u16(const u8 *p, u64 off) { return rd_u16(p, off); }

static int dom_is_live_slot(unsigned s) {
    if (s >= ST_ND || !doms[s].used) return 0;
    u32 stv = __atomic_load_n((const u32 *)(st + ST_DOM(s) + D_STATE), __ATOMIC_SEQ_CST);
    return stv == DS_RUNNABLE || stv == DS_RUNNING || stv == DS_BLOCKED;
}
int cap_dom_is_live_slot(unsigned s) { return dom_is_live_slot(s); }

static const struct cap_svc_desc *find_svc_desc(u32 dom_id) {
    for (u32 i = 0; i < CAP_SVC_TABLE_LEN; ++i)
        if (CAP_SVC_TABLE[i].dom_id == dom_id) return &CAP_SVC_TABLE[i];
    return 0;
}

static const struct cap_svc_desc *find_svc_by_app_id(const u8 *app_id, u64 len) {
    for (u32 i = 0; i < CAP_SVC_TABLE_LEN; ++i)
        if (str_eq_len(CAP_SVC_TABLE[i].app_id, app_id, len)) return &CAP_SVC_TABLE[i];
    return 0;
}

static int find_live_slot_by_dom_id(u32 dom_id) {
    for (unsigned s = 0; s < ST_ND; ++s)
        if (doms[s].used && doms[s].dom_id == dom_id && dom_is_live_slot(s)) return (int)s;
    return -1;
}
int cap_find_live_slot_by_dom_id(u32 dom_id) { return find_live_slot_by_dom_id(dom_id); }

#include "kcapstone_afs.inc"

void cap_merge_prov_locked(unsigned slot, u32 hwm, u32 fhwm, u32 sinks) {
    if (slot >= ST_ND) return;
    if (afs_writer_frozen_locked((int)slot, &doms[slot], hwm, fhwm, sinks & 63u))
        g_afs_resv.prov_broken = 1;
    if (hwm > doms[slot].dom_hwm) doms[slot].dom_hwm = hwm;
    if (fhwm > doms[slot].dom_fhwm) doms[slot].dom_fhwm = fhwm;
    doms[slot].dom_sinks_ceil &= (sinks & 63u);
}

void cap_merge_ticket_pending_prov_locked(unsigned slot, const struct reply_ticket *t) {
    if (!t || slot >= ST_ND) return;
    if (t->req_prov_pending & PROV_PEND_OBJ) {
        u32 fhwm = t->pending_obj_foreign ? t->pending_obj_cls : 0u;
        cap_merge_prov_locked(slot, t->pending_obj_cls, fhwm, t->pending_obj_sinks);
    }
    if (t->req_prov_pending & PROV_PEND_PEER) {
        cap_merge_prov_locked(slot, t->pending_peer_cls, t->pending_peer_cls, t->pending_peer_sinks);
    }
}

static struct cap_snapshot *find_snap(u32 dom_id) {
    for (unsigned i = 0; i < CAP_MAX_SNAPS; ++i)
        if (g_snaps[i].valid && g_snaps[i].dom_id == dom_id) return &g_snaps[i];
    return 0;
}

/* ---- Bounded non-DMA disk range reader inside Slot A ---- */
static int blk_read_slot_bytes(u64 rel_off, u64 len, u8 *dst) {
    if (len == 0) return 1;
    if (rel_off > CAP_SLOT_A_CAP || len > CAP_SLOT_A_CAP - rel_off) return 0;
    u64 end_rel = rel_off + len;
    u64 sec_lo = rel_off / 512ull;
    u64 sec_hi = (end_rel + 511ull) / 512ull;
    if (sec_hi * 512ull > CAP_SLOT_A_CAP) return 0;
    u64 cur_sec = sec_lo;
    u64 dst_pos = 0;
    while (cur_sec < sec_hi) {
        u64 max_secs = G_DMA_STAGE_LEN / 512ull;
        u64 take_secs = sec_hi - cur_sec;
        if (take_secs > max_secs) take_secs = max_secs;
        if (blk_kernel_read_timeout(CAP_SLOT_A_SECTOR + cur_sec, take_secs * 512ull, 500) != 0) return 0;
        u64 chunk_lo = cur_sec * 512ull;
        u64 chunk_hi = (cur_sec + take_secs) * 512ull;
        u64 copy_lo = rel_off > chunk_lo ? rel_off : chunk_lo;
        u64 copy_hi = end_rel < chunk_hi ? end_rel : chunk_hi;
        if (copy_hi > copy_lo) {
            memcpy(dst + dst_pos, pa_ptr(G_DMA_STAGE) + (copy_lo - chunk_lo), copy_hi - copy_lo);
            dst_pos += copy_hi - copy_lo;
        }
        cur_sec += take_secs;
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
    if (nchunks == 1) { memcpy(out, cids[0], 32);
        return 1; }
    return cap_aosb1_node(cids, (i64)(nchunks * 32ull), out, 32, cap_scratch, 512) == 0;
}

/* ---- Exact rounded non-overlapping PT_LOAD page count check (<= 64 pages) ---- */
static int elf_verify_budget(const u8 *img, u64 len) {
    u64 nload = 0;
    if (dom_elf_plan(img, len, &nload) != 0) return 0;
    u64 phoff = g64(img, 32);
    i64 ph = elf_hdr_check(img, (i64)len);
    u64 pages = 0;
    for (i64 i = 0; i < ph; ++i) {
        if (elf_phdr_check(img, (i64)len, i) != 0) continue;
        u64 off = phoff + (u64)i * 56ull;
        u64 va = g64(img, off + 16);
        u64 msz = g64(img, off + 40);
        u64 lo = va & ~(PG - 1);
        u64 hi = (va + msz + PG - 1) & ~(PG - 1);
        pages += (hi - lo) / PG;
    }
    return pages > 0 && pages <= CAP_MAX_SNAP_FRAMES;
}

static int store_snapshot(u32 dom_id, const u8 *img, u64 len) {
    if (len == 0 || len > CAP_MAX_ELF_BYTES) return 0;
    unsigned idx = 0;
    while (idx < CAP_MAX_SNAPS && g_snaps[idx].valid) ++idx;
    if (idx >= CAP_MAX_SNAPS) return 0;
    u64 nf = (len + PG - 1) / PG;
    struct cap_snapshot *sn = &g_snaps[idx];
    memset(sn, 0, sizeof *sn);
    for (u64 i = 0; i < nf; ++i) {
        u64 pa = frame_alloc_raw(SNAP_OWNER);
        if (!pa) return 0;
        u64 take = len - i * PG < PG ? len - i * PG : PG;
        memcpy(pa_ptr(pa), img + i * PG, take);
        if (take < PG) memset(pa_ptr(pa) + take, 0, PG - take);
        sn->frames[i] = pa;
    }
    sn->dom_id = dom_id;
    sn->len = len;
    sn->nframes = nf;
    sn->valid = 1;
    return 1;
}

static void load_snapshot_to_buf(const struct cap_snapshot *sn, u8 *dst) {
    for (u64 i = 0; i < sn->nframes; ++i) {
        u64 take = sn->len - i * PG < PG ? sn->len - i * PG : PG;
        memcpy(dst + i * PG, pa_ptr(sn->frames[i]), take);
    }
}

/* ---- AOSA1 minimal parser: extracts app_id and first AppEntry (cid, size) ---- */
static int parse_aosa1_entry(const u8 *w, u64 n, u8 app_id_out[96], u64 *app_id_len, u8 entry_cid[32], u64 *entry_sz) {
    if (n < 8 + 2) return 0;
    if (w[0] != 'A' || w[1] != 'O' || w[2] != 'S' || w[3] != 'A' || w[4] != '1' || w[5] != 0) return 0;
    if (rd_u16(w, 6) != 1) return 0;
    u64 p = 8;
    u16 idl = rd_u16(w, p);
    p += 2;
    if (idl == 0 || idl > 96 || p + idl > n) return 0;
    memcpy(app_id_out, w + p, idl);
    *app_id_len = idl;
    p += idl;
    /* 6 x u32 (24) + 2 x u8 (2) + pub_kid (32) + 4 x u8 (4) + data_schema u16 (2) = 64 bytes */
    if (p + 64 + 2 > n) return 0;
    p += 64;
    u16 nent = rd_u16(w, p);
    p += 2;
    if (nent < 1 || p + 1 + 32 + 8 + 2 > n) return 0;
    if (w[p] != 2) return 0; /* ENT-ELF-X64 = 2 */
    memcpy(entry_cid, w + p + 1, 32);
    *entry_sz = g64(w, p + 33);
    return *entry_sz > 0 && *entry_sz <= CAP_MAX_ELF_BYTES;
}

/* ---- Service readiness & transitive AOSI1 dependency helpers ---- */
static int svc_in_active_manifest(u32 dom_id) {
    if (dom_id == DOM_BLK_DRV || dom_id == DOM_FILES) return 1;
    if (g_multi_caller && dom_id == DOM_PROBE) return 1;
    if (g_wave2_mode && (dom_id == DOM_DISPLAY || dom_id == DOM_ALIEN_PIC)) return 1;
    if (g_wave3_mode && dom_id == DOM_NIC_DRV) return 1;
    if (g_neg_probe_mode && dom_id == DOM_ALIEN_AI) return 1;
    return 0;
}

static int transitive_deps_ready(u32 dom_id, int depth) {
    if (depth > 8) return 0;
    const struct cap_svc_desc *sd = find_svc_desc(dom_id);
    if (!sd) return 1;
    for (u32 i = 0; i < sd->dep_count && i < 4; ++i) {
        u32 dep_id = sd->deps[i];
        int s = find_live_slot_by_dom_id(dep_id);
        if (s < 0) return 0;
        if (__atomic_load_n(&doms[s].svc_ready, __ATOMIC_SEQ_CST) != 1) return 0;
        if (!transitive_deps_ready(dep_id, depth + 1)) return 0;
    }
    return 1;
}

static int all_crit_ready(void) {
    static const u32 crit_w1[2] = {DOM_BLK_DRV, DOM_FILES};
    static const u32 crit_w2[3] = {DOM_BLK_DRV, DOM_FILES, DOM_DISPLAY};
    const u32 *crit = g_wave2_mode ? crit_w2 : crit_w1;
    unsigned n = g_wave2_mode ? 3u : 2u;
    for (unsigned i = 0; i < n; ++i) {
        int s = find_live_slot_by_dom_id(crit[i]);
        if (s < 0) return 0;
        if (__atomic_load_n(&doms[s].svc_ready, __ATOMIC_SEQ_CST) != 1) return 0;
    }
    return 1;
}

/* Clears svc_ready = 0 in topological BFS order across dying_dom_id and its transitive dependents. */
static void invalidate_dependents_bfs(u32 dying_dom_id) {
    u32 q[8];
    u8 seen[64] = {0};
    unsigned qh = 0, qt = 0;
    if (dying_dom_id < 64) {
        q[qt++] = dying_dom_id;
        seen[dying_dom_id] = 1;
    }
    while (qh < qt) {
        u32 cur = q[qh++];
        for (unsigned s = 0; s < ST_ND; ++s) {
            if (doms[s].used && doms[s].dom_id == cur)
                __atomic_store_n(&doms[s].svc_ready, 0, __ATOMIC_SEQ_CST);
        }
        for (u32 i = 0; i < CAP_SVC_TABLE_LEN; ++i) {
            const struct cap_svc_desc *sd = &CAP_SVC_TABLE[i];
            if (sd->dom_id >= 64 || seen[sd->dom_id]) continue;
            for (u32 k = 0; k < sd->dep_count && k < 4; ++k) {
                if (sd->deps[k] == cur) {
                    seen[sd->dom_id] = 1;
                    if (qt < 8) q[qt++] = sd->dom_id;
                    break;
                }
            }
        }
    }
}

/* ---- Certified domain spawn helper (from non-DMA verified snapshot) ---- */
static u32 svc_ep_slot_for(u32 dep_dom_id) {
    if (dep_dom_id == DOM_BLK_DRV) return CAP_EP_BLK_DRV;
    if (dep_dom_id == DOM_FILES) return CAP_EP_FILES;
    if (dep_dom_id == DOM_DISPLAY) return CAP_EP_DISPLAY;
    if (dep_dom_id == DOM_PROBE) return CAP_EP_PROBE;
    return 0;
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

static void as_destroy_capstone(unsigned d, int dma_reset_acked) {
    struct dom *m = &doms[d];
    u64 pool_detach[64];
    u64 dma_detach[64];
    u64 tables[4];
    u64 rf = spin_lock_irqsave(&frame_lock);
    tables[0] = m->pml4;
    tables[1] = m->pdpt;
    tables[2] = m->pd;
    tables[3] = m->pt;
    m->pml4 = m->pdpt = m->pd = m->pt = 0;
    m->cr3 = 0;
    __atomic_store_n(&m->loaded_cpu_mask, 0, __ATOMIC_RELEASE);
    spin_unlock_irqrestore(&frame_lock, rf);

    /* Fast path: walk doms[d].pt (512 PTEs) directly in O(mapped pages). */
    if (tables[3]) {
        const u64 *pt = (const u64 *)pa_ptr(tables[3]);
        unsigned pi = 0;
        while (pi < 512) {
            unsigned np = 0;
            rf = spin_lock_irqsave(&frame_lock);
            for (; pi < 512 && np < 64; ++pi) {
                u64 pte = pt[pi];
                if (!(pte & 1ull)) continue;
                u64 pa = pte & 0x000ffffffffff000ull;
                if (pa >= G_POOL && pa < G_POOL + G_POOL_FRAMES * PG) {
                    u64 f = (pa - G_POOL) / PG;
                    if (frame_owner[f] == d + 1) {
                        frame_owner[f] = KERNEL_RECLAIM;
                        pool_detach[np++] = pa;
                        if (m->pages > 0) __atomic_sub_fetch(&m->pages, 1, __ATOMIC_RELAXED);
                    }
                }
            }
            spin_unlock_irqrestore(&frame_lock, rf);
            if (np == 0) continue;
            for (unsigned i = 0; i < np; ++i) memset(pa_ptr(pool_detach[i]), 0, PG);
            rf = spin_lock_irqsave(&frame_lock);
            for (unsigned i = 0; i < np; ++i) frame_free_locked(pool_detach[i]);
            spin_unlock_irqrestore(&frame_lock, rf);
        }
    }

    /* Single-pass fallback cursor scan guarantees zero G_POOL frame leaks even if m->pages ever drifted. */
    u64 pool_cur = 0;
    u64 dma_cur = 0;
    int need_pool = 1;
    int need_dma = dma_reset_acked && !capstone_dma_quarantined();
    while (need_pool || need_dma) {
        unsigned np = 0, nd = 0;
        rf = spin_lock_irqsave(&frame_lock);
        if (need_pool) {
            for (; pool_cur < G_POOL_FRAMES && np < 64; ++pool_cur) {
                if (frame_owner[pool_cur] == d + 1) {
                    frame_owner[pool_cur] = KERNEL_RECLAIM;
                    pool_detach[np++] = G_POOL + pool_cur * PG;
                }
            }
            if (pool_cur >= G_POOL_FRAMES) need_pool = 0;
        }
        if (need_dma) {
            for (; dma_cur < G_DMA_USER_FRAMES && nd < 64; ++dma_cur) {
                if (dma_owner[dma_cur] == d + 1) {
                    dma_owner[dma_cur] = KERNEL_RECLAIM;
                    dma_detach[nd++] = G_DMA_USER + dma_cur * PG;
                }
            }
            if (dma_cur >= G_DMA_USER_FRAMES) need_dma = 0;
        }
        spin_unlock_irqrestore(&frame_lock, rf);
        if (np == 0 && nd == 0) break;
        for (unsigned i = 0; i < np; ++i) memset(pa_ptr(pool_detach[i]), 0, PG);
        for (unsigned i = 0; i < nd; ++i) memset(pa_ptr(dma_detach[i]), 0, PG);
        rf = spin_lock_irqsave(&frame_lock);
        for (unsigned i = 0; i < np; ++i) frame_free_locked(pool_detach[i]);
        for (unsigned i = 0; i < nd; ++i) dma_free_locked(dma_detach[i]);
        spin_unlock_irqrestore(&frame_lock, rf);
    }

    for (unsigned i = 0; i < 4; ++i)
        if (tables[i]) memset(pa_ptr(tables[i]), 0, PG);
    rf = spin_lock_irqsave(&frame_lock);
    for (unsigned i = 0; i < 4; ++i)
        if (tables[i]) frame_free_locked(tables[i]);
    spin_unlock_irqrestore(&frame_lock, rf);
}

/* Zero-double-copy ELF mapper directly from verified snapshot frames. */
static i64 dom_elf_map_snapshot(unsigned d, const struct cap_snapshot *sn) {
    if (sn->nframes == 0 || sn->len < 64) return AOS_EINVAL;
    const u8 *hdr = (const u8 *)pa_ptr(sn->frames[0]);
    u64 phoff = g64(hdr, 32);
    u16 phnum = rd_u16(hdr, 56);
    if (phoff + (u64)phnum * 56ull > PG) {
        load_snapshot_to_buf(sn, cap_verify_buf);
        return dom_elf_map(d, cap_verify_buf, sn->len);
    }
    i64 ph = elf_hdr_check(hdr, (i64)PG);
    if (ph <= 0) {
        load_snapshot_to_buf(sn, cap_verify_buf);
        return dom_elf_map(d, cap_verify_buf, sn->len);
    }
    for (i64 i = 0; i < ph; ++i) {
        u64 off = phoff + (u64)i * 56ull;
        if (g32(hdr, off) != 1u) continue; /* PT_LOAD only (already validated by elf_verify_budget) */
        u64 fl = g32(hdr, off + 4), fo = g64(hdr, off + 8), va = g64(hdr, off + 16);
        u64 fsz = g64(hdr, off + 32), msz = g64(hdr, off + 40);
        for (u64 pg = va & ~(PG - 1); pg < va + msz; pg += PG) {
            u64 lo = pg > va ? pg : va, hi = pg + PG < va + fsz ? pg + PG : va + fsz;
            u64 pa = (hi > lo) ? frame_alloc_raw((u8)(d + 1)) : frame_alloc((u8)(d + 1));
            if (!pa) return -13;
            if (hi > lo) {
                u64 dst_off = lo - pg;
                u64 rem = hi - lo;
                if (dst_off > 0) memset(pa_ptr(pa), 0, dst_off);
                u64 src_off = fo + (lo - va);
                while (rem > 0) {
                    u64 fi = src_off / PG;
                    u64 foff = src_off % PG;
                    u64 take = PG - foff < rem ? PG - foff : rem;
                    memcpy((u8 *)pa_ptr(pa) + dst_off, (const u8 *)pa_ptr(sn->frames[fi]) + foff, take);
                    dst_off += take;
                    src_off += take;
                    rem -= take;
                }
                if (dst_off < PG) memset((u8 *)pa_ptr(pa) + dst_off, 0, PG - dst_off);
            }
            /* Fresh BSS frames from frame_alloc are already zeroed. */
            i64 flags = ((fl & 2) ? 1 : 0) | ((fl & 1) ? 2 : 0);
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
    if (dom_id != DOM_INIT && !svc_in_active_manifest(dom_id)) return AOS_EPERM;
    if (find_live_slot_by_dom_id(dom_id) >= 0) return AOS_EBUSY;
    if (dom_id == DOM_FILES) {
        if (__atomic_load_n(&g_deferred_files_slot, __ATOMIC_ACQUIRE) >= 0) return AOS_EBUSY;
        u64 rf_chk = spin_lock_irqsave(&sched_lock);
        int files_dying = 0;
        for (unsigned k = 0; k < ST_ND; ++k)
            if (doms[k].used && doms[k].dom_id == DOM_FILES) { files_dying = 1; break; }
        spin_unlock_irqrestore(&sched_lock, rf_chk);
        if (files_dying) return AOS_EBUSY;
    }
    /* Pre-check transitive AOSI1 readiness BEFORE allocating/minting caps. */
    if (dom_id != DOM_INIT && !transitive_deps_ready(dom_id, 0)) return AOS_ESTALE;

    const struct cap_svc_desc *sd = find_svc_desc(dom_id);
    const struct boot_info_cap *bi_sp = (const struct boot_info_cap *)(uintptr_t)G_BOOT_INFO;
    int tpm_on = (bi_sp->flags & G_BOOT_INFO_FLAG_TPM) != 0;
    u32 init_caps = (1u << CAP_CONSOLE) | (1u << CAP_SPAWN) |
                    (tpm_on ? (1u << CAP_KEYSTORE) : (1u << CAP_FLOOR));
    u32 capmask = dom_id == DOM_INIT ? init_caps : (sd ? sd->cap_mask : 0);
    if (tpm_on && dom_id == DOM_FILES) capmask |= (1u << CAP_KEYSTORE);

    int slot = -1;
    u64 rf = spin_lock_irqsave(&sched_lock);
    for (unsigned k = 0; k < ST_ND && slot < 0; ++k)
        if (!doms[k].used && !doms[k].quarantined && g32(st, ST_DOM(k) + D_STATE) == DS_FREE) slot = (int)k;
    if (slot >= 0) {
        memset(&doms[slot], 0, sizeof doms[slot]);
        doms[slot].used = 1;
        doms[slot].dom_id = dom_id;
    }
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
    m->parent = parent_slot;
    m->entry = g64((const u8 *)pa_ptr(sn->frames[0]), 24);
    m->arg[0] = dom_id;
    m->arg[1] = g_wave3_mode ? (g_neg_probe_mode ? 4ull : 3ull) : (u64)(g_wave2_mode ? 2 : g_multi_caller);
    m->arg[2] = g_aosu1_svn;
    m->role_kind = dom_id == DOM_INIT ? 1u : (sd ? sd->role_kind : 2u);
    m->untrusted = dom_id == DOM_INIT ? 0u : (sd ? sd->untrusted : 0u);
    m->dom_hwm = 0;
    m->dom_fhwm = 0;
    m->dom_sinks_ceil = 63u;
    memset(m->ring32, 0, sizeof m->ring32);
    p32(m->ring32, 8, 15u);
    fpu_scrub((unsigned)slot);

    u64 new_gen = __atomic_add_fetch(&g_next_dom_gen, 1, __ATOMIC_SEQ_CST);
    m->dom_gen = new_gen;

    /* Mint manifest-derived capabilities under PermitLock. */
    u64 prf = spin_lock_irqsave(&permit_lock);
    u8 *caps = caps_of((unsigned)slot);
    memset(caps, 0, CAPS_DOM);
    static const u8 rrights[8] = {AOS_R_USE | AOS_R_WRITE, AOS_R_USE | AOS_R_GRANT, AOS_R_USE | AOS_R_WRITE,
                                  AOS_R_USE | AOS_R_WRITE, AOS_R_USE, AOS_R_USE, AOS_R_USE, AOS_R_USE};
    for (unsigned k = 0; k < 8; ++k) {
        if (capmask & (1u << k))
            cap_mint(caps, CAPS_DOM, objs, OBJS_LEN, (i64)(k | ((u64)k << 32)), rrights[k]);
    }
    if (capmask & (1u << CAP_FLOOR)) {
        cap_mint(caps, CAPS_DOM, objs, OBJS_LEN, (i64)(CAP_FLOOR | ((u64)OBJ_FLOOR << 32)), AOS_R_USE | AOS_R_WRITE);
    }
    if (capmask & (1u << CAP_KEYSTORE)) {
        u8 ks_rights = (dom_id == DOM_INIT) ? (AOS_R_USE | AOS_R_WRITE | AOS_R_GRANT) : (AOS_R_USE | AOS_R_WRITE);
        cap_mint(caps, CAPS_DOM, objs, OBJS_LEN, (i64)(CAP_KEYSTORE | ((u64)OBJ_KEYSTORE << 32)), ks_rights);
        if (dom_id == DOM_INIT) kkeystore_bind_init_gen(new_gen);
    }
    if (capmask & (1u << CAP_GPU)) {
        cap_mint(caps, CAPS_DOM, objs, OBJS_LEN, (i64)(CAP_GPU | ((u64)OBJ_GPU << 32)), AOS_R_USE | AOS_R_WRITE);
    }
    if (capmask & (1u << CAP_INP)) {
        cap_mint(caps, CAPS_DOM, objs, OBJS_LEN, (i64)(CAP_INP | ((u64)OBJ_INP << 32)), AOS_R_USE);
    }
    if (g_wave3_mode) {
        int want_nb = 0;
        for (u32 ci = 0; ci < CAP_POLICY_C5_SUMMARY_LEN; ++ci) {
            if (CAP_POLICY_C5_SUMMARY[ci].dom_id == dom_id) {
                want_nb = g_neg_probe_mode ? CAP_POLICY_C5_SUMMARY[ci].has_netbroker_neg
                                           : CAP_POLICY_C5_SUMMARY[ci].has_netbroker_primary;
                break;
            }
        }
        if (want_nb) {
            cap_mint(caps, CAPS_DOM, objs, OBJS_LEN, (i64)(CAP_EP_NETBROKER | ((u64)OBJ_NETBROKER << 32)), AOS_R_SEND);
        }
    }
    if (obj_init(objs, OBJS_LEN, OBJ_DOM(slot), slot, 8) != 0) panic("capstone dom obj");
    cap_mint(caps, CAPS_DOM, objs, OBJS_LEN, (i64)(CAP_SELF | ((u64)OBJ_DOM(slot) << 32)), AOS_R_USE | AOS_R_RECV);
    if (sd) {
        for (u32 i = 0; i < sd->dep_count && i < 4; ++i) {
            int ds = find_live_slot_by_dom_id(sd->deps[i]);
            u32 ep_slot = svc_ep_slot_for(sd->deps[i]);
            if (ds >= 0 && ep_slot >= 16)
                cap_mint(caps, CAPS_DOM, objs, OBJS_LEN, (i64)(ep_slot | ((u64)OBJ_DOM(ds) << 32)), AOS_R_SEND);
        }
    }
    if (parent_slot >= 0) {
        cap_mint(caps_of((unsigned)parent_slot), CAPS_DOM, objs, OBJS_LEN,
                 (i64)(CAP_CHILD | ((u64)OBJ_DOM(slot) << 32)), AOS_R_SEND | AOS_R_KILL);
        u32 ep_slot = svc_ep_slot_for(dom_id);
        if (ep_slot >= 16)
            cap_mint(caps_of((unsigned)parent_slot), CAPS_DOM, objs, OBJS_LEN,
                     (i64)(ep_slot | ((u64)OBJ_DOM(slot) << 32)), AOS_R_SEND);
    }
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
        memset(caps_of((unsigned)slot), 0, CAPS_DOM);
        if (parent_slot >= 0) {
            u8 *pcaps = caps_of((unsigned)parent_slot);
            if (g64(pcaps, CAP_CHILD * 32) == (u64)OBJ_DOM(slot)) memset(pcaps + CAP_CHILD * 32, 0, 32);
            u32 ep_slot = svc_ep_slot_for(dom_id);
            if (ep_slot >= 16 && ep_slot < CAP_SLOTS && g64(pcaps, ep_slot * 32) == (u64)OBJ_DOM(slot))
                memset(pcaps + ep_slot * 32, 0, 32);
        }
        spin_unlock_irqrestore(&permit_lock, prf);
        as_destroy_capstone((unsigned)slot, 0);
        rf = spin_lock_irqsave(&sched_lock);
        doms[slot].used = 0;
        spin_unlock_irqrestore(&sched_lock, rf);
        return AOS_ESTALE;
    }
    u8 *e = st + ST_DOM(slot);
    memset(e, 0, D_CTX);
    p32(e, D_AFF, all);
    p64(e, D_CR3, m->cr3);
    dom_ctx_reset((unsigned)slot);
#ifdef CAPSTONE_W1_TESTS
    p32(e, D_STATE, g_test_spawn_parked ? DS_BLOCKED : DS_RUNNABLE);
#else
    p32(e, D_STATE, DS_RUNNABLE);
#endif
    spin_unlock_irqrestore(&sched_lock, rf);
    kick_idle_cpus();
    return (i64)(((u64)slot << 52) | (new_gen & ((1ull << 52) - 1)));
}

/* ---- ReplyTicket TTL & expiration helpers ---- */
static u64 ticket_ttl_ns(u32 dst_dom_id, u16 opcode) {
    if (dst_dom_id == DOM_DISPLAY && opcode == OP_UI_POLL_GESTURE) return 1000000000ull;
    if (dst_dom_id == DOM_DISPLAY && opcode == OP_UI_CONSENT_REQ) return 5000000000ull;
    if (dst_dom_id == DOM_FILES && (opcode == OP_FS_CREATE || opcode == OP_FS_WRITE ||
                                    (opcode >= OP_FS_DELETE && opcode <= OP_FS_SNAP_DELETE)))
        return 2000000000ull;
    if (dst_dom_id == DOM_KERNEL && (opcode == OP_NET_UDP_DIAL_SEND || opcode == OP_NET_CONSENT_UDP_SEND))
        return 2000000000ull;
    return 500000000ull;
}
u64 cap_ticket_ttl_ns(u32 dst_dom_id, u16 opcode) { return ticket_ttl_ns(dst_dom_id, opcode); }

static void wake_slot_under_framelock(unsigned s) {
    u64 srf = spin_lock_irqsave(&sched_lock);
    if (doms[s].ipc_wait && g32(st, ST_DOM(s) + D_STATE) == DS_BLOCKED) {
        doms[s].ipc_wait = 0;
        sched_wake(st, ST_LEN, s);
        kick_idle_cpus();
    }
    spin_unlock_irqrestore(&sched_lock, srf);
}
void cap_wake_slot_under_framelock(unsigned s) { wake_slot_under_framelock(s); }

void capstone_inp_wake_slot(unsigned slot) {
    if (slot >= ST_ND) return;
    u64 srf = spin_lock_irqsave(&sched_lock);
    if (__atomic_load_n(&doms[slot].used, __ATOMIC_ACQUIRE) &&
        __atomic_load_n(&doms[slot].inp_wait, __ATOMIC_ACQUIRE) &&
        g32(st, ST_DOM(slot) + D_STATE) == DS_BLOCKED) {
        __atomic_store_n(&doms[slot].inp_wait, 0, __ATOMIC_RELEASE);
        sched_wake(st, ST_LEN, slot);
        kick_idle_cpus();
    }
    spin_unlock_irqrestore(&sched_lock, srf);
}

void capstone_timer_tick(void) {
    u64 now = clock_ns();
    u64 rf = spin_lock_irqsave(&frame_lock);
    for (unsigned i = 0; i < REPLY_TICKET_CAP; ++i) {
        struct reply_ticket *t = &g_tickets[i];
        if (t->state == TICKET_LIVE && now > t->expires_ns) {
            afs_ticket_expired_framelocked(t);
            t->state = TICKET_EXPIRED_PENDING;
            t->err_code = (u8)CAP_ERR_DEV_TIMEOUT;
            int rs = find_live_slot_by_dom_id(t->req_dom_id);
            if (rs >= 0 && doms[rs].dom_gen == t->req_dom_gen) wake_slot_under_framelock((unsigned)rs);
        } else if (t->state == TICKET_ORPHAN && now > t->expires_ns) {
            t->state = TICKET_FREE; /* no completion: the drain is unprovable until a driver reset */
            g_ticket_slot_ep[i]++;
            g_afs_frontier_poison = 1;
        }
    }
    spin_unlock_irqrestore(&frame_lock, rf);
    if (g_wave3_mode) netbroker_timer_tick(now);
    /* Also wake any domain blocked in SYS_INP_RECV(flags & 1) past its 500 ms deadline. */
    for (unsigned s = 0; s < ST_ND; ++s) {
        if (__atomic_load_n(&doms[s].used, __ATOMIC_ACQUIRE) &&
            __atomic_load_n(&doms[s].inp_wait, __ATOMIC_ACQUIRE)) {
            u64 dl = __atomic_load_n(&doms[s].inp_deadline_ns, __ATOMIC_ACQUIRE);
            if (dl != 0 && now >= dl) capstone_inp_wake_slot(s);
        }
    }
}

/* ---- Two-Cut SMP Quiescence Reaper ---- */
static void enqueue_reaper(unsigned slot, u64 dom_gen) {
    u64 rf = spin_lock_irqsave(&g_reaper_lock);
    u32 next = (g_reaper_tail + 1u) % CAP_REAPER_Q_CAP;
    if (next == g_reaper_head) {
        spin_unlock_irqrestore(&g_reaper_lock, rf);
        panic("capstone reaper queue overflow");
    }
    g_reaper_q[g_reaper_tail].slot = slot;
    g_reaper_q[g_reaper_tail].dom_gen = dom_gen;
    __atomic_store_n(&g_reaper_tail, next, __ATOMIC_RELEASE);
    spin_unlock_irqrestore(&g_reaper_lock, rf);
    kick_cpu(0);
}

static void cut1_end_locked(unsigned d, int why, int code) {
    u32 s = g32(st, ST_DOM(d) + D_STATE);
    if (!doms[d].used || s == DS_DYING || s == DS_DEAD || s == DS_FREE) return;
    doms[d].end = why;
    doms[d].exit_code = code;
    if (doms[d].dom_id == DOM_ALIEN_PIC) {
        __atomic_store_n(&g_last_pic_exit_status, (why == END_EXIT) ? 1u : 2u, __ATOMIC_RELEASE);
    }
    __atomic_store_n((u32 *)(st + ST_DOM(d) + D_STATE), DS_DYING, __ATOMIC_SEQ_CST);
    if (((const struct boot_info_cap *)(uintptr_t)G_BOOT_INFO)->flags & G_BOOT_INFO_FLAG_TPM)
        kkeystore_on_dom_cut1(doms[d].dom_id, doms[d].dom_gen);
    invalidate_dependents_bfs(doms[d].dom_id);
    afs_cut1_halt(d, doms[d].dom_id);
    __atomic_add_fetch(&g_svc_inval_epoch, 1, __ATOMIC_SEQ_CST);
    const struct cap_svc_desc *sd = find_svc_desc(doms[d].dom_id);
    if (!sd || sd->crit || why != END_EXIT || code != 0) {
        u32 cur_h = __atomic_load_n(&g_health_state, __ATOMIC_SEQ_CST);
        if (cur_h == HEALTH_ADVANCING) {
            __atomic_store_n(&g_health_dirty, 1, __ATOMIC_SEQ_CST);
        } else if (cur_h == HEALTH_NOT_READY || cur_h == HEALTH_LIVE) {
            if (!__atomic_compare_exchange_n(&g_health_state, &cur_h, HEALTH_INVALIDATED, 0, __ATOMIC_SEQ_CST,
                                             __ATOMIC_SEQ_CST) &&
                cur_h == HEALTH_ADVANCING)
                __atomic_store_n(&g_health_dirty, 1, __ATOMIC_SEQ_CST);
        }
    }
    enqueue_reaper(d, doms[d].dom_gen);
    if (why == END_FAULT || (why == END_EXIT && code != 0)) {
        print("CAPSTONE_DOM_END dom_id=");
        num(doms[d].dom_id);
        kv("why", (u64)why);
        kv("code", (u64)code);
        print("\n");
    }
    if (doms[d].dom_id == DOM_INIT && (int)d == g_init_slot) {
        g_init_exit_code = (why == END_EXIT) ? code : 1;
        __atomic_store_n(&g_init_done, 1, __ATOMIC_RELEASE);
        __atomic_store_n((u64 *)(st + ST_STOP), 1, __ATOMIC_RELEASE);
        for (unsigned k = 0; k < ncpu; ++k) kick_cpu(k);
    }
}

void capstone_cut1_fault(u64 *f, unsigned c, u64 vec) {
#ifdef CAPSTONE_W1_TESTS
    /* Calibrate AP rdtsc() into BSP's TSC frame using the min-RTT boot probe offset. */
    __asm__ volatile("lfence" ::: "memory");
    u64 pf_cyc = rdtsc();
    __asm__ volatile("lfence" ::: "memory");
    i64 off_cyc = (c < MAX_CPUS) ? g_ap_tsc_offset_cyc[c] : 0;
    u64 bsp_cyc = (u64)((i64)pf_cyc - off_cyc);
    u64 dt = bsp_cyc >= boot_tsc ? (bsp_cyc - boot_tsc) : 0ull;
    u64 pf_ns = dt / tsc_khz * 1000000ull + dt % tsc_khz * 1000000ull / tsc_khz;
#endif
    u64 rf = spin_lock_irqsave(&sched_lock);
    i64 d = (i64)g64(st, ST_CPU(c) + P_CUR);
    if (d >= 0) {
        u64 cr2 = 0;
        __asm__ volatile("mov %%cr2, %0" : "=r"(cr2));
        doms[d].fvec = vec;
        doms[d].fcr2 = cr2;
        doms[d].frip = f[F_RIP];
        doms[d].moved = vec == 14 && upt_lookup(dom_pt((unsigned)d), PG, (i64)(cr2 & ~(PG - 1)), 0) == -2;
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
        u64 dying_cr3 = doms[(unsigned)df].cr3;
        int on_cpu = 0;
        for (unsigned c = 0; c < ncpu; ++c) {
            if ((i64)g64(st, ST_CPU(c) + P_CUR) == (i64)df ||
                (dying_cr3 && __atomic_load_n(&percpu[c].cr3, __ATOMIC_ACQUIRE) == dying_cr3)) {
                on_cpu = 1;
                kick_cpu(c);
            }
        }
        u64 act = __atomic_load_n(&doms[(unsigned)df].active_syscalls, __ATOMIC_SEQ_CST);
        u32 infl = __atomic_load_n(&doms[(unsigned)df].ipc_in_flight, __ATOMIC_SEQ_CST);
        if (on_cpu || act != 0 || infl != 0) return 0;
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
            u64 srf = spin_lock_irqsave(&sched_lock);
            __atomic_store_n((u32 *)(st + ST_DOM((unsigned)df2) + D_STATE), DS_FREE, __ATOMIC_SEQ_CST);
            doms[(unsigned)df2].used = 0;
            doms[(unsigned)df2].ipc_closed = 0;
            spin_unlock_irqrestore(&sched_lock, srf);
        }
        cap_lc_unlock();
    }
    return ks_did;
}

int capstone_reaper_step(void) {
    int ks_did = capstone_try_finish_deferred_files();
    u64 qrf = spin_lock_irqsave(&g_reaper_lock);
    if (g_reaper_head == g_reaper_tail) {
        spin_unlock_irqrestore(&g_reaper_lock, qrf);
        /* M-1: return 1 ONLY when deferred files Cut-2 made progress (ks_did == 2);
         * return 0 when ks_did == 1 (waiting on g_r3_inflight_writes / mutex) so BSP
         * yields to sti;hlt and delivers VirtIO-Blk IOAPIC IRQs on CPU 0! */
        return (ks_did == 2) ? 1 : 0;
    }
    struct reaper_item it = g_reaper_q[g_reaper_head];
    g_reaper_head = (g_reaper_head + 1u) % CAP_REAPER_Q_CAP;
    spin_unlock_irqrestore(&g_reaper_lock, qrf);

    unsigned slot = it.slot;
    u64 dying_gen = it.dom_gen;
    u32 dying_id = doms[slot].dom_id;
    int is_blk_drv = (dying_id == DOM_BLK_DRV);
    int is_nic_drv = (dying_id == DOM_NIC_DRV);

    /* Cut 2 Step 1: close IPC, release requester tickets, close HW driver under FrameLock IRQ-save. */
    u64 rf = spin_lock_irqsave(&frame_lock);
    doms[slot].ipc_closed = 1;
    for (unsigned i = 0; i < REPLY_TICKET_CAP; ++i) {
        struct reply_ticket *t = &g_tickets[i];
        if (t->state != TICKET_FREE && t->state != TICKET_ORPHAN && t->req_dom_id == dying_id &&
            t->req_dom_gen == dying_gen) {
            if (afs_reap_ticket_framelocked(t, dying_id)) continue;
            t->state = TICKET_FREE;
            g_ticket_slot_ep[i]++;
        }
    }
    if (is_blk_drv) afs_blk_reset_framelocked(dying_gen);
    if (is_blk_drv) capstone_blk_close_locked(dying_gen);
    if (is_nic_drv) netbroker_nic_close_locked(dying_gen);
    spin_unlock_irqrestore(&frame_lock, rf);

    /* Wait <= 500 ms for CPU/CR3 switch (actual percpu[c].cr3), active_syscalls == 0, and ipc_in_flight == 0. */
    u64 dying_cr3 = doms[slot].cr3;
    u64 t0 = rdtsc(), lim = 500ull * tsc_khz;
    int quiesced = 1;
    for (unsigned c = 0; c < ncpu; ++c)
        if ((i64)g64(st, ST_CPU(c) + P_CUR) == (i64)slot ||
            (dying_cr3 && __atomic_load_n(&percpu[c].cr3, __ATOMIC_ACQUIRE) == dying_cr3))
            kick_cpu(c);
    while (1) {
        int on_cpu = 0;
        for (unsigned c = 0; c < ncpu; ++c)
            if ((i64)g64(st, ST_CPU(c) + P_CUR) == (i64)slot ||
                (dying_cr3 && __atomic_load_n(&percpu[c].cr3, __ATOMIC_ACQUIRE) == dying_cr3))
                on_cpu = 1;
        u64 act = __atomic_load_n(&doms[slot].active_syscalls, __ATOMIC_SEQ_CST);
        u32 infl = __atomic_load_n(&doms[slot].ipc_in_flight, __ATOMIC_SEQ_CST);
        if (!on_cpu && act == 0 && infl == 0) break;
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

    if (!quiesced) {
        doms[slot].quarantined = 1;
        if (dying_id == DOM_FILES || is_blk_drv) {
            u64 qrf = spin_lock_irqsave(&frame_lock);
            u64 qprf = spin_lock_irqsave(&permit_lock);
            int fs = find_live_slot_by_dom_id(DOM_FILES);
            afs_fence_latch_locked(dying_id == DOM_FILES ? dying_gen : (fs >= 0 ? doms[fs].dom_gen : 0));
            afs_cut1_latched_locked(slot);
            spin_unlock_irqrestore(&permit_lock, qprf);
            spin_unlock_irqrestore(&frame_lock, qrf);
        }
        if (dying_id == DOM_FILES) {
            /* Opus M-2: schedule deferred Files Cut-2 + AOSK abort so once active_syscalls drains,
             * AOSK abort (g_r3_bitmap_ready = 0, g_aosk_tx_token = 0) and slot release complete cleanly! */
            if (((const struct boot_info_cap *)(uintptr_t)G_BOOT_INFO)->flags & G_BOOT_INFO_FLAG_TPM)
                (void)kkeystore_on_dom_cut2(DOM_FILES, dying_gen);
            rf = spin_lock_irqsave(&frame_lock);
            for (unsigned i = 0; i < REPLY_TICKET_CAP; ++i) {
                struct reply_ticket *t = &g_tickets[i];
                if (t->state == TICKET_LIVE && t->dst_dom_id == dying_id && t->dst_dom_gen == dying_gen) {
                    t->state = TICKET_EXPIRED_PENDING;
                    t->err_code = (u8)CAP_ERR_DEV_FAULT;
                    int rs = find_live_slot_by_dom_id(t->req_dom_id);
                    if (rs >= 0 && doms[rs].dom_gen == t->req_dom_gen) wake_slot_under_framelock((unsigned)rs);
                }
            }
            spin_unlock_irqrestore(&frame_lock, rf);
            if (!tlb_failed) {
                cap_lc_lock();
                __atomic_store_n(&g_deferred_files_requeue_gen, dying_gen, __ATOMIC_RELEASE);
                __atomic_store_n(&g_deferred_files_slot, (int)slot, __ATOMIC_RELEASE);
                cap_lc_unlock();
            }
        }
        if (is_nic_drv) netbroker_nic_cut2_post(slot, dying_gen, 0);
        if (is_blk_drv) {
            int reset_ok = (capstone_blk_reset_sync(500) == 0);
            rf = spin_lock_irqsave(&frame_lock);
            if (reset_ok) capstone_blk_clear_r3_inflight_locked(1);
            capstone_blk_quarantine_latch_locked();
            for (unsigned i = 0; i < REPLY_TICKET_CAP; ++i) {
                struct reply_ticket *t = &g_tickets[i];
                if (t->state == TICKET_LIVE && t->dst_dom_id == dying_id && t->dst_dom_gen == dying_gen) {
                    t->state = TICKET_EXPIRED_PENDING;
                    t->err_code = (u8)CAP_ERR_DEV_FAULT;
                    int rs = find_live_slot_by_dom_id(t->req_dom_id);
                    if (rs >= 0 && doms[rs].dom_gen == t->req_dom_gen) wake_slot_under_framelock((unsigned)rs);
                }
            }
            spin_unlock_irqrestore(&frame_lock, rf);
        }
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
    if (dying_id == DOM_DISPLAY) {
        obj_revoke_all(objs, OBJS_LEN, OBJ_GPU);
        obj_revoke_all(objs, OBJS_LEN, OBJ_INP);
        g_ev_m_gen++;
        for (unsigned i = 0; i < CONSENT_TICKET_CAP; ++i) {
            if (g_consent_tickets[i].state == CTICKET_ARMED) {
                g_consent_tickets[i].state = CTICKET_CANCELLED;
                g_consent_tickets[i].cancelled = 1;
            }
        }
    }
    for (unsigned s = 0; s < 32; ++s) {
        if (g_consent_bind[s].active && g_consent_bind[s].dst_dom_id == dying_id &&
            g_consent_bind[s].dst_dom_gen == dying_gen) {
            u32 prev_id = g_consent_bind[s].dst_dom_id;
            u64 prev_gen = g_consent_bind[s].dst_dom_gen;
            (void)cap32_revoke_slot(g_cap32_tbl, CAP32_LEN, (i64)s);
            memset(&g_consent_bind[s], 0, sizeof g_consent_bind[s]);
            g_consent_bind[s].dst_dom_id = prev_id;
            g_consent_bind[s].dst_dom_gen = prev_gen;
        }
    }
    for (unsigned i = 0; i < CONSENT_TICKET_CAP; ++i) {
        struct consent_ticket *tk = &g_consent_tickets[i];
        if (tk->state == CTICKET_ARMED &&
            ((tk->req_dom_id == dying_id && tk->req_dom_gen == dying_gen) ||
             (tk->owner_dom_id == dying_id && tk->owner_dom_gen == dying_gen))) {
            tk->state = CTICKET_CANCELLED;
            tk->cancelled = 1;
        }
    }
    /* Files death fences all three Spaces; a driver death revokes the live Files generation's store authority. */
    if (dying_id == DOM_FILES) afs_fence_latch_locked(dying_gen);
    if (is_blk_drv) {
        int fs = find_live_slot_by_dom_id(DOM_FILES);
        afs_fence_latch_locked(fs >= 0 ? doms[fs].dom_gen : 0);
    }
    if (dying_id == DOM_FILES || is_blk_drv) afs_cut1_latched_locked(slot);
    spin_unlock_irqrestore(&permit_lock, prf);
    spin_unlock_irqrestore(&frame_lock, s2rf);

    /* Cut 2 Step 3: HW driver reset / display emergency overlay takeover & callee ticket fault expiry. */
    int dma_reset_acked = 0;
    if (is_blk_drv) {
        capstone_blk_clear_owner(slot);
        if (capstone_blk_reset_sync(500) == 0) dma_reset_acked = 1;
        rf = spin_lock_irqsave(&frame_lock);
        if (dma_reset_acked) capstone_blk_clear_r3_inflight_locked(1);
        else capstone_blk_quarantine_latch_locked();
        spin_unlock_irqrestore(&frame_lock, rf);
    }
    if (is_nic_drv) {
        netbroker_nic_cut2_post(slot, dying_gen, 1);
    }
    /* Clear any input wait state for ANY dying slot (especially display) before slot release. */
    capstone_inp_clear_waiter(slot);
    if (dying_id == DOM_DISPLAY) {
        (void)capstone_gpu_emergency_takeover(500);
    }
    int ks_cut2_done = 1;
    if (((const struct boot_info_cap *)(uintptr_t)G_BOOT_INFO)->flags & G_BOOT_INFO_FLAG_TPM)
        ks_cut2_done = kkeystore_on_dom_cut2(dying_id, dying_gen);
    rf = spin_lock_irqsave(&frame_lock);
    for (unsigned i = 0; i < REPLY_TICKET_CAP; ++i) {
        struct reply_ticket *t = &g_tickets[i];
        if (t->state == TICKET_LIVE && t->dst_dom_id == dying_id && t->dst_dom_gen == dying_gen) {
            t->state = TICKET_EXPIRED_PENDING;
            t->err_code = (u8)CAP_ERR_DEV_FAULT;
            int rs = find_live_slot_by_dom_id(t->req_dom_id);
            if (rs >= 0 && doms[rs].dom_gen == t->req_dom_gen) wake_slot_under_framelock((unsigned)rs);
        }
    }

    /* Cut 2 Step 4: Two-phase IPC ring retirement preserving committed replies + lock-safe frame scrub.
     * Reclaim moved pages attached to unread requests from dying sender in surviving receivers' rings
     * in bounded batches (zero truncation even if > 32 pages). */
    u64 ipc_detach[32];
    for (;;) {
        unsigned n_ipc = 0;
        for (unsigned t = 0; t < ST_ND && n_ipc < 32; ++t) {
            if (!doms[t].used || t == slot) continue;
            u8 *ring = doms[t].ring32;
            u32 head = g32(ring, 0);
            u32 tail = g32(ring, 4);
            u32 mask = g32(ring, 8);
            u32 used = (tail - head) & 0xffffffffu;
            if (mask != 15u || used > 16u) continue;
            for (u32 i = 0; i < used && n_ipc < 32; ++i) {
                u64 off = 16ull + (((u64)((head + i) & 15u)) << 5);
                u16 stv = rd_u16(ring, off + 12ull);
                u64 msg = g64(ring, off);
                u32 sid = g32(ring, off + 8ull);
                u64 sgen = g64(ring, off + 16ull);
                if (stv == 1u && ((msg >> 62) & 1ull) == 0ull && sid == dying_id && sgen == dying_gen) {
                    afs_unread_request_retired_framelocked(dying_id, dying_gen, g64(ring, off + 24ull));
                    /* Retire this ring entry & clear its move-slot index BEFORE dropping frame_lock
                     * so no subsequent batch can steal a live sender's reused move slot! */
                    u8 mk = ring[off + 14ull];
                    ring[off + 12ull] = 3u;
                    ring[off + 13ull] = 0u;
                    ring[off + 14ull] = 0u;
                    if (mk >= 1u && mk <= 16u && doms[t].move_slot_state[mk - 1u] == MOVE_SLOT_PUBLISHED &&
                        doms[t].move_pa[mk - 1u]) {
                        u64 pa = doms[t].move_pa[mk - 1u];
                        doms[t].move_pa[mk - 1u] = 0;
                        doms[t].move_slot_state[mk - 1u] = MOVE_SLOT_FREE;
                        if (pa >= G_POOL && pa < G_POOL + G_POOL_FRAMES * PG) {
                            frame_owner[(pa - G_POOL) / PG] = KERNEL_RECLAIM;
                            if (doms[t].pages > 0) __atomic_sub_fetch(&doms[t].pages, 1, __ATOMIC_RELAXED);
                            ipc_detach[n_ipc++] = pa;
                        }
                    }
                }
            }
        }
        if (n_ipc == 0) break;
        spin_unlock_irqrestore(&frame_lock, rf);
        for (unsigned i = 0; i < n_ipc; ++i) memset(pa_ptr(ipc_detach[i]), 0, PG);
        rf = spin_lock_irqsave(&frame_lock);
        for (unsigned i = 0; i < n_ipc; ++i) frame_free_locked(ipc_detach[i]);
    }
    for (unsigned t = 0; t < ST_ND; ++t) {
        if (!doms[t].used || t == slot) continue;
        (void)ipc_retire32(doms[t].ring32, 528, (i64)dying_id, (i64)dying_gen);
    }
    /* Detach any unread moved pages sitting in the dying domain's own receive ring (<= 16). */
    unsigned n_ipc = 0;
    for (unsigned k = 0; k < 16; ++k) {
        if (doms[slot].move_slot_state[k] == MOVE_SLOT_PUBLISHED && doms[slot].move_pa[k]) {
            u64 pa = doms[slot].move_pa[k];
            doms[slot].move_pa[k] = 0;
            doms[slot].move_slot_state[k] = MOVE_SLOT_FREE;
            if (pa >= G_POOL && pa < G_POOL + G_POOL_FRAMES * PG && n_ipc < 32) {
                frame_owner[(pa - G_POOL) / PG] = KERNEL_RECLAIM;
                ipc_detach[n_ipc++] = pa;
            }
        }
    }
    spin_unlock_irqrestore(&frame_lock, rf);

    for (unsigned i = 0; i < n_ipc; ++i) memset(pa_ptr(ipc_detach[i]), 0, PG);
    rf = spin_lock_irqsave(&frame_lock);
    for (unsigned i = 0; i < n_ipc; ++i) frame_free_locked(ipc_detach[i]);
    spin_unlock_irqrestore(&frame_lock, rf);

    as_destroy_capstone(slot, dma_reset_acked);

    /* Cut 2 Step 5: Release slot under SchedLock (deferring files slot until kkeystore Cut-2 completes). */
    if (dying_id == DOM_FILES && !ks_cut2_done) {
        __atomic_store_n(&g_deferred_files_requeue_gen, 0ULL, __ATOMIC_RELEASE);
        __atomic_store_n(&g_deferred_files_slot, (int)slot, __ATOMIC_RELEASE);
    } else {
        u64 srf = spin_lock_irqsave(&sched_lock);
        __atomic_store_n((u32 *)(st + ST_DOM(slot) + D_STATE), DS_FREE, __ATOMIC_SEQ_CST);
        doms[slot].used = 0;
        doms[slot].ipc_closed = 0;
        spin_unlock_irqrestore(&sched_lock, srf);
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
    memset(&out, 0, sizeof out);
    u64 prf = spin_lock_irqsave(&permit_lock);
    out.boot_id = g_boot_id;
    out.dom_id = doms[d].dom_id;
    out.dom_gen = doms[d].dom_gen;
    out.ready_ver = doms[d].ready_ver;
    const struct cap_svc_desc *sd = find_svc_desc(doms[d].dom_id);
    if (sd) {
        out.dep_count = sd->dep_count;
        for (u32 i = 0; i < sd->dep_count && i < 4; ++i) {
            out.deps[i].dep_dom_id = sd->deps[i];
            int ds = find_live_slot_by_dom_id(sd->deps[i]);
            if (ds >= 0) {
                out.deps[i].dep_dom_gen = doms[ds].dom_gen;
                out.deps[i].dep_ready_ver = doms[ds].ready_ver;
            }
        }
    } else if (doms[d].dom_id == DOM_INIT) {
        u32 idx = 0;
        int fs = find_live_slot_by_dom_id(DOM_FILES);
        if (fs >= 0) {
            out.deps[idx].dep_dom_id = DOM_FILES;
            out.deps[idx].dep_dom_gen = doms[fs].dom_gen;
            out.deps[idx].dep_ready_ver = doms[fs].ready_ver;
#ifdef CAPSTONE_W1_TESTS
            if (doms[fs].ready_ver > 0)
                __atomic_store_n(&g_v21_init_saw_files_ready, 1, __ATOMIC_RELEASE);
#endif
            ++idx;
        }
        if (g_wave2_mode) {
            int ds = find_live_slot_by_dom_id(DOM_DISPLAY);
            if (ds >= 0) {
                out.deps[idx].dep_dom_id = DOM_DISPLAY;
                out.deps[idx].dep_dom_gen = doms[ds].dom_gen;
                out.deps[idx].dep_ready_ver = doms[ds].ready_ver;
                ++idx;
            }
            int ps = find_live_slot_by_dom_id(DOM_ALIEN_PIC);
            if (ps >= 0) {
                out.deps[idx].dep_dom_id = DOM_ALIEN_PIC;
                out.deps[idx].dep_dom_gen = doms[ps].dom_gen;
                out.deps[idx].dep_ready_ver = doms[ps].ready_ver;
                ++idx;
            }
            if (g_wave3_mode && idx < 4) {
                int ns = find_live_slot_by_dom_id(DOM_NIC_DRV);
                if (ns >= 0) {
                    out.deps[idx].dep_dom_id = DOM_NIC_DRV;
                    out.deps[idx].dep_dom_gen = doms[ns].dom_gen;
                    out.deps[idx].dep_ready_ver = doms[ns].ready_ver;
                    ++idx;
                }
            }
            out.res = __atomic_load_n(&g_last_pic_exit_status, __ATOMIC_ACQUIRE);
        }
        out.dep_count = idx;
    }
    spin_unlock_irqrestore(&permit_lock, prf);
    return dom_copy_to_user(d, out_va, &out, sizeof out) ? 0 : AOS_EFAULT;
}

/* Shared critical-service health gate for V2.1 KS_OP_COUNTER_ADVANCE (Neon H4), matching V1 sys_floor_op
 * without holding lifecycle_lock across TPM CRB I/O (Opus M-3). */
int cap_health_begin_advance(void) {
    spin_lock(&lifecycle_lock);
    u32 exp_h = HEALTH_LIVE;
    __atomic_store_n(&g_health_dirty, 0, __ATOMIC_SEQ_CST);
    if (!__atomic_compare_exchange_n(&g_health_state, &exp_h, HEALTH_ADVANCING, 0, __ATOMIC_SEQ_CST,
                                     __ATOMIC_SEQ_CST)) {
        spin_unlock(&lifecycle_lock);
        return 0;
    }
    if (!all_crit_ready() || __atomic_load_n(&g_health_dirty, __ATOMIC_SEQ_CST)) {
        __atomic_store_n(&g_health_state, HEALTH_INVALIDATED, __ATOMIC_SEQ_CST);
        spin_unlock(&lifecycle_lock);
        return 0;
    }
    spin_unlock(&lifecycle_lock);
    return 1;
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
    if (doms[d].dom_id != DOM_INIT || cap_obj_permit(d, cap, op == FLOOR_OP_ADVANCE ? (AOS_R_USE | AOS_R_WRITE) : AOS_R_USE) != (i64)OBJ_FLOOR) {
        f[F_RAX] = (u64)AOS_EPERM;
        return;
    }
    if (op == FLOOR_OP_READ) {
        if (floor_rd32(FLOOR_REG_MAGIC) != FLOOR_MAGIC_LE) {
            f[F_RAX] = (u64)AOS_EIO;
            f[F_RDX] = OUTCOME_ISSUED_INDETERMINATE;
            return;
        }
        u32 cur = floor_rd32(FLOOR_REG_CUR_SVN);
        __atomic_store_n(&g_floor_svn, cur, __ATOMIC_RELEASE);
        f[F_RAX] = cur;
        f[F_RDX] = OUTCOME_CLEAN_NONE;
        return;
    }
    if (op != FLOOR_OP_ADVANCE) {
        f[F_RAX] = (u64)AOS_EINVAL;
        return;
    }
    spin_lock(&lifecycle_lock);
    u32 cur_floor = floor_rd32(FLOOR_REG_CUR_SVN);
    u32 exp_h = HEALTH_LIVE;
    __atomic_store_n(&g_health_dirty, 0, __ATOMIC_SEQ_CST);
    if (g_aosu1_svn <= cur_floor ||
        !__atomic_compare_exchange_n(&g_health_state, &exp_h, HEALTH_ADVANCING, 0, __ATOMIC_SEQ_CST, __ATOMIC_SEQ_CST)) {
        spin_unlock(&lifecycle_lock);
        f[F_RAX] = (u64)AOS_EPERM;
        f[F_RDX] = OUTCOME_CLEAN_NONE;
        return;
    }
    /* Recheck critical-service health & dirty flag right before FloorPort MMIO ADVANCE. */
    if (!all_crit_ready() || __atomic_load_n(&g_health_dirty, __ATOMIC_SEQ_CST)) {
        __atomic_store_n(&g_health_state, HEALTH_INVALIDATED, __ATOMIC_SEQ_CST);
        spin_unlock(&lifecycle_lock);
        f[F_RAX] = (u64)AOS_EPERM;
        f[F_RDX] = OUTCOME_CLEAN_NONE;
        return;
    }
    /* Release all spinlocks (only LifecycleLock held) before FloorPort MMIO host I/O. */
    floor_wr32(FLOOR_REG_ADVANCE, g_aosu1_svn);
    u32 st_reg = floor_rd32(FLOOR_REG_STATUS);
    u32 after_svn = floor_rd32(FLOOR_REG_CUR_SVN);
    if (st_reg == FLOOR_STATUS_OK && after_svn == g_aosu1_svn) {
        __atomic_store_n(&g_floor_svn, after_svn, __ATOMIC_RELEASE);
        __atomic_store_n(&g_health_state, HEALTH_COMMITTED, __ATOMIC_SEQ_CST);
        spin_unlock(&lifecycle_lock);
        f[F_RAX] = after_svn;
        f[F_RDX] = OUTCOME_COMMITTED;
        return;
    }
    __atomic_store_n(&g_health_state, HEALTH_INVALIDATED, __ATOMIC_SEQ_CST);
    spin_unlock(&lifecycle_lock);
    f[F_RAX] = (u64)AOS_EIO;
    f[F_RDX] = OUTCOME_ISSUED_INDETERMINATE;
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

static i64 sys_svc_ready(unsigned d, u64 obs_va, u64 store_gen) {
    const struct cap_svc_desc *sd = find_svc_desc(doms[d].dom_id);
    if (!sd) return AOS_EPERM;
    if (doms[d].dom_id == DOM_FILES && store_gen == 0) return AOS_EINVAL;
    if (doms[d].dom_id != DOM_FILES && store_gen != 0) return AOS_EINVAL;
    struct svc_ready_obs obs;
    u8 root3[32]; /* Files (V1 & V2.1): the mounted Space-3 root, declared right after the observation block */
    memset(&obs, 0, sizeof obs);
    memset(root3, 0, sizeof root3);
    int need_root3 = (doms[d].dom_id == DOM_FILES);
    if (obs_va != 0) {
        u64 need_len = sizeof obs + (need_root3 ? sizeof root3 : 0);
        if (obs_va < U_HEAP || obs_va >= U_HEAP_END || need_len > U_HEAP_END - obs_va) return AOS_EINVAL;
        if (!dom_copy_from_user(d, &obs, obs_va, sizeof obs)) return AOS_EFAULT;
        if (need_root3 && !dom_copy_from_user(d, root3, obs_va + sizeof obs, sizeof root3)) return AOS_EFAULT;
    }
    if (obs.dep_count != sd->dep_count) return AOS_EINVAL;

    spin_lock(&lifecycle_lock);
    u64 frf = spin_lock_irqsave(&frame_lock); /* Files' final readiness transition reads the AlienFS store state */
    u64 prf = spin_lock_irqsave(&permit_lock);
    u64 ep0 = __atomic_load_n(&g_svc_inval_epoch, __ATOMIC_SEQ_CST);

    /* Pre-check direct dependencies and transitive closure. */
    int ok = dom_is_live_slot(d);
    for (u32 i = 0; ok && i < sd->dep_count && i < 4; ++i) {
        if (obs.deps[i].dep_dom_id != sd->deps[i]) ok = 0;
        int ds = find_live_slot_by_dom_id(sd->deps[i]);
        if (ds < 0 || __atomic_load_n(&doms[ds].svc_ready, __ATOMIC_SEQ_CST) != 1 ||
            doms[ds].dom_gen != obs.deps[i].dep_dom_gen || doms[ds].ready_ver != obs.deps[i].dep_ready_ver)
            ok = 0;
    }
    if (ok && !transitive_deps_ready(doms[d].dom_id, 0)) ok = 0;
    if (!ok) {
        spin_unlock_irqrestore(&permit_lock, prf);
        spin_unlock_irqrestore(&frame_lock, frf);
        spin_unlock(&lifecycle_lock);
        return AOS_ESTALE;
    }

#ifdef CAPSTONE_W1_TESTS
    /* Wave-1 test hook (NEG-3c, interleaving A): inject Cut-1 death BEFORE svc_ready = 1 store. */
    if (g_test_svc_ready_kill_slot >= 0) {
        unsigned ks = (unsigned)g_test_svc_ready_kill_slot;
        g_test_svc_ready_kill_slot = -1;
        spin_unlock_irqrestore(&permit_lock, prf);
        u64 srf = spin_lock_irqsave(&sched_lock);
        cut1_end_locked(ks, END_FAULT, -1);
        spin_unlock_irqrestore(&sched_lock, srf);
        prf = spin_lock_irqsave(&permit_lock);
    }
#endif

    /* Dekker-style seq_cst store-then-recheck against concurrent Cut-1 death. */
    __atomic_store_n(&doms[d].svc_ready, 1, __ATOMIC_SEQ_CST);

#ifdef CAPSTONE_W1_TESTS
    /* Wave-1 test hook (NEG-3c, interleaving B): inject Cut-1 death AFTER svc_ready = 1 store and BEFORE recheck. */
    if (g_test_svc_ready_post_store_kill_slot >= 0) {
        unsigned ks = (unsigned)g_test_svc_ready_post_store_kill_slot;
        g_test_svc_ready_post_store_kill_slot = -1;
        spin_unlock_irqrestore(&permit_lock, prf);
        u64 srf = spin_lock_irqsave(&sched_lock);
        cut1_end_locked(ks, END_FAULT, -1);
        spin_unlock_irqrestore(&sched_lock, srf);
        prf = spin_lock_irqsave(&permit_lock);
    }
#endif
    int post_ok = dom_is_live_slot(d) && __atomic_load_n(&doms[d].svc_ready, __ATOMIC_SEQ_CST) == 1 &&
                  __atomic_load_n(&g_svc_inval_epoch, __ATOMIC_SEQ_CST) == ep0;
    for (u32 i = 0; post_ok && i < sd->dep_count && i < 4; ++i) {
        int ds = find_live_slot_by_dom_id(sd->deps[i]);
        if (ds < 0 || __atomic_load_n(&doms[ds].svc_ready, __ATOMIC_SEQ_CST) != 1 ||
            doms[ds].dom_gen != obs.deps[i].dep_dom_gen || doms[ds].ready_ver != obs.deps[i].dep_ready_ver)
            post_ok = 0;
    }
    if (post_ok && !transitive_deps_ready(doms[d].dom_id, 0)) post_ok = 0;
    if (post_ok && doms[d].dom_id == DOM_FILES && !afs_ready_commit_locked(d, store_gen, root3)) post_ok = 0;
    if (!post_ok) {
        __atomic_store_n(&doms[d].svc_ready, 0, __ATOMIC_SEQ_CST);
        spin_unlock_irqrestore(&permit_lock, prf);
        spin_unlock_irqrestore(&frame_lock, frf);
        spin_unlock(&lifecycle_lock);
        return AOS_ESTALE;
    }

    u64 rver = __atomic_add_fetch(&doms[d].ready_ver, 1, __ATOMIC_SEQ_CST);
    if (doms[d].dom_id == DOM_ALIEN_PIC && !__atomic_load_n(&g_b1_spawn_done_ns, __ATOMIC_RELAXED))
        __atomic_store_n(&g_b1_spawn_done_ns, clock_ns(), __ATOMIC_RELEASE);
    if (doms[d].dom_id == DOM_BLK_DRV) rebind_files_blk_cap_locked(d);
    if (all_crit_ready()) {
        u32 exp_h = HEALTH_NOT_READY;
        __atomic_compare_exchange_n(&g_health_state, &exp_h, HEALTH_LIVE, 0, __ATOMIC_SEQ_CST, __ATOMIC_SEQ_CST);
    }
    spin_unlock_irqrestore(&permit_lock, prf);
    spin_unlock_irqrestore(&frame_lock, frf);
    spin_unlock(&lifecycle_lock);
    return (i64)rver;
}

/* ---- Certified 3-Step SYS_IPC_SEND_MOVE & SYS_IPC_RECV/WAIT ---- */
static void sys_ipc_send_cap(unsigned d, u64 *f) {
    u64 cap = f[F_RDI], msg = f[F_RSI], va = f[F_RDX], rtok = f[F_R10];
    u64 afs_desc_word = (doms[d].dom_id == DOM_FILES) ? f[F_R8] : 0; /* Files reply policy descriptor */
    f[F_RDX] = 0;
    if (msg & (1ull << 63)) {
        f[F_RAX] = (u64)AOS_EINVAL;
        return;
    }
    int is_reply = (int)((msg >> 62) & 1u);
    u16 opcode = (u16)(msg & 0xffffu);
    u16 req_flags = (u16)((msg >> 16) & 0xffffu);
    int oneway = !is_reply && ((req_flags & IPC_FLAG_ONEWAY) != 0);
    if (oneway) {
        f[F_RAX] = (u64)AOS_EPERM; /* one-way reserved for kernel-only OP_NIC_TX_RX_CTRL */
        return;
    }
    if (va && va >= U_DMA && va < U_DMA_END) {
        f[F_RAX] = (u64)AOS_EPERM;
        return;
    }
    if (va && ((va & (PG - 1)) || va < U_HEAP || va >= U_HEAP_END)) {
        f[F_RAX] = (u64)AOS_EINVAL;
        return;
    }

    /* Step 1: Pre-tombstone validation & generation-owned reservation under FrameLock IRQ-save. */
    int dst_slot = -1;
    u64 dst_gen = 0;
    int t_idx = -1;
    u64 cap_obj_ep = 0, cap_slot_ep = 0;
    if (!is_reply) {
        u64 prf = spin_lock_irqsave(&permit_lock);
        i64 oid = (cap < CAP_SLOTS && cap_check(caps_of(d), CAPS_DOM, objs, OBJS_LEN, (i64)cap, AOS_R_SEND) == 1)
                      ? (i64)g64(caps_of(d), cap * 32)
                      : -1;
        if (oid == OBJ_NETBROKER) {
            spin_unlock_irqrestore(&permit_lock, prf);
            netbroker_handle_send_from_user(d, f, cap, msg, va);
            return;
        }
        if (oid >= OBJ_DOM(0) && oid < OBJ_DOM(ST_ND)) {
            dst_slot = (int)(oid - OBJ_DOM(0));
            cap_obj_ep = g64(caps_of(d), cap * 32 + 8);
            cap_slot_ep = g32(caps_of(d), cap * 32 + 20);
        }
        spin_unlock_irqrestore(&permit_lock, prf);
        if (dst_slot < 0 || dst_slot == (int)d) {
            f[F_RAX] = (u64)AOS_EPERM;
            return;
        }
    }

    u64 rf = spin_lock_irqsave(&frame_lock);
    if (is_reply) {
        if (cap != 0 || rtok == 0) {
            spin_unlock_irqrestore(&frame_lock, rf);
            f[F_RAX] = (u64)AOS_EINVAL;
            return;
        }
        u64 now = clock_ns();
        for (unsigned i = 0; i < REPLY_TICKET_CAP; ++i) {
            struct reply_ticket *t = &g_tickets[i];
            if (t->state == TICKET_ORPHAN && t->reply_tok == rtok && t->dst_dom_id == doms[d].dom_id &&
                t->dst_dom_gen == doms[d].dom_gen) {
                /* Drained completion of a dead Files generation: retired once, never data, and only on the kernel's
                 * own evidence that the request never reached the device or that its used-ring completion was
                 * observed; a driver reply alone never drains an issued request. */
                int drained = !t->afs_dev_issued || t->afs_dev_done != 0;
                if (drained) {
                    t->state = TICKET_FREE;
                    g_ticket_slot_ep[i]++;
                }
                spin_unlock_irqrestore(&frame_lock, rf);
                f[F_RAX] = (u64)(drained ? AOS_EREVOKED : AOS_EAGAIN);
                return;
            }
            if (t->state == TICKET_LIVE && t->reply_tok == rtok) {
                if (now > t->expires_ns || t->dst_dom_id != doms[d].dom_id || t->dst_dom_gen != doms[d].dom_gen) {
                    spin_unlock_irqrestore(&frame_lock, rf);
                    f[F_RAX] = (u64)AOS_EREVOKED;
                    return;
                }
                t_idx = (int)i;
                if (t->req_dom_id == DOM_KERNEL) {
                    i64 kg = doms[d].dom_id == DOM_FILES ? afs_kernel_reply_gate_locked(d, msg) : 0;
                    spin_unlock_irqrestore(&frame_lock, rf);
                    if (kg != 0) {
                        f[F_RAX] = (u64)kg; /* fenced or unready Files: no broker fetch success */
                        return;
                    }
                    netbroker_handle_reply_from_files(d, f, msg, va, rtok, t_idx);
                    return;
                }
                dst_slot = find_live_slot_by_dom_id(t->req_dom_id);
                dst_gen = t->req_dom_gen;
                break;
            }
        }
        if (t_idx < 0) {
            spin_unlock_irqrestore(&frame_lock, rf);
            f[F_RAX] = (u64)AOS_EREVOKED;
            return;
        }
        if (dst_slot < 0 || doms[dst_slot].dom_gen != dst_gen) {
            spin_unlock_irqrestore(&frame_lock, rf);
            f[F_RAX] = (u64)AOS_ESTALE;
            return;
        }
    } else {
        dst_gen = doms[dst_slot].dom_gen;
        i64 ag = afs_request_gate_locked(d, &doms[dst_slot], opcode, msg, va, 0, 0);
        if (ag != 0) {
            spin_unlock_irqrestore(&frame_lock, rf);
            f[F_RAX] = (u64)ag;
            return;
        }
        /* Check per-requester ReplyTicket quota headroom (<= 8 counting LIVE + EXPIRED_PENDING). */
        unsigned occ = 0;
        for (unsigned i = 0; i < REPLY_TICKET_SHARED; ++i) {
            if (g_tickets[i].state != TICKET_FREE && g_tickets[i].req_dom_id == doms[d].dom_id &&
                g_tickets[i].req_dom_gen == doms[d].dom_gen)
                ++occ;
        }
        if (occ >= REPLY_TICKET_QUOTA) {
            spin_unlock_irqrestore(&frame_lock, rf);
            f[F_RAX] = (u64)AOS_ENOMEM;
            return;
        }
    }

    struct dom *dst = &doms[dst_slot];
    if (dst->ipc_closed || !dom_is_live_slot((unsigned)dst_slot) || dst->dom_gen != dst_gen) {
        spin_unlock_irqrestore(&frame_lock, rf);
        f[F_RAX] = (u64)AOS_ESTALE;
        return;
    }
    u32 used_ring = (g32(dst->ring32, 4) - g32(dst->ring32, 0)) & 0xffffffffu;
    if (used_ring + dst->ring_reserved >= 16u) {
        spin_unlock_irqrestore(&frame_lock, rf);
        f[F_RAX] = (u64)AOS_ENOMEM;
        return;
    }
    int move_k = -1;
    if (va) {
        for (unsigned k = 0; k < 16; ++k) {
            if (dst->move_slot_state[k] == MOVE_SLOT_FREE) {
                move_k = (int)k;
                break;
            }
        }
        if (move_k < 0) {
            spin_unlock_irqrestore(&frame_lock, rf);
            f[F_RAX] = (u64)AOS_ENOMEM;
            return;
        }
        dst->move_slot_state[move_k] = MOVE_SLOT_RESERVED;
        dst->move_slot_owner_gen[move_k] = dst_gen;
    }
    dst->ring_reserved++;
    dst->ipc_in_flight++;
    spin_unlock_irqrestore(&frame_lock, rf);

    /* Step 2: Tombstone & shootdown (for moved pages, outside FrameLock). */
    u64 moved_pa = 0;
    if (va) {
        i64 pa = upt_lookup(dom_pt(d), PG, (i64)va, 1);
        if (pa < 0 || pa < (i64)G_POOL || pa >= (i64)(G_POOL + G_POOL_FRAMES * PG) ||
            frame_owner[((u64)pa - G_POOL) / PG] != d + 1) {
            rf = spin_lock_irqsave(&frame_lock);
            dst->ring_reserved--;
            dst->ipc_in_flight--;
            if (dst->move_slot_owner_gen[move_k] == dst_gen) dst->move_slot_state[move_k] = MOVE_SLOT_FREE;
            spin_unlock_irqrestore(&frame_lock, rf);
            f[F_RAX] = (u64)(pa == -2 ? AOS_ERR_MOVED : AOS_EFAULT);
            return;
        }
        if (upt_tomb(dom_pt(d), PG, (i64)va) != pa) panic("capstone upt_tomb");
        invlpg(va);
        if (ncpu > 1) {
            u32 mask = __atomic_load_n(&doms[d].loaded_cpu_mask, __ATOMIC_ACQUIRE) & ((1u << ncpu) - 1u) & ~(1u << cpu_id());
            if (mask != 0) {
                i64 tw = cap_tlb_shoot_sync(mask, va);
                if (tw < 0) {
                    print("CAPSTONE_TLB_WAIT_TIMEOUT tlb_wait\n");
                    rf = spin_lock_irqsave(&frame_lock);
                    dst->ring_reserved--;
                    dst->ipc_in_flight--;
                    if (dst->move_slot_owner_gen[move_k] == dst_gen) dst->move_slot_state[move_k] = MOVE_SLOT_FREE;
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
        }
        rf = spin_lock_irqsave(&frame_lock);
        frame_owner[((u64)pa - G_POOL) / PG] = KERNEL_TRANSIT;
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
    u64 now_ms = now_ns / 1000000ull;
    if (now_ms < 1) now_ms = 1;

    i64 err = 0;
    u64 eg_args[19];
    memset(eg_args, 0, sizeof eg_args);
    if (!is_reply) {
        i64 live_oid = (cap < CAP_SLOTS && cap_check(caps_of(d), CAPS_DOM, objs, OBJS_LEN, (i64)cap, AOS_R_SEND) == 1)
                           ? (i64)g64(caps_of(d), cap * 32)
                           : -1;
        i64 live_obj_ep = obj_get_epoch(objs, OBJS_LEN, OBJ_DOM(dst_slot));
        u64 live_slot_ep = cap < CAP_SLOTS ? g32(caps_of(d), cap * 32 + 20) : 0;
        eg_args[0] = (live_oid == OBJ_DOM(dst_slot)) ? 1 : 0;
        eg_args[1] = dom_is_live_slot((unsigned)dst_slot) ? 1 : 0;
        eg_args[2] = g_boot_id;
        eg_args[3] = g_boot_id;
        eg_args[4] = doms[d].dom_id;
        eg_args[5] = doms[d].dom_id;
        eg_args[6] = doms[d].dom_gen;
        eg_args[7] = doms[d].dom_gen;
        eg_args[8] = cap_obj_ep;
        eg_args[9] = live_obj_ep > 0 ? (u64)live_obj_ep : 0;
        eg_args[10] = cap_slot_ep ? cap_slot_ep : 1;
        eg_args[11] = live_slot_ep ? live_slot_ep : 1;
        eg_args[12] = 4; /* SINK-IPC-LOCAL */
        eg_args[13] = doms[d].dom_hwm;
        eg_args[14] = doms[d].dom_fhwm;
        eg_args[15] = doms[d].dom_sinks_ceil;
        eg_args[16] = 4;
        eg_args[17] = now_ms;
        eg_args[18] = 0;
        if (doms[d].ipc_closed || dst->ipc_closed || !dom_is_live_slot((unsigned)dst_slot) || dst->dom_gen != dst_gen)
            err = AOS_ESTALE;
        else if (live_oid != OBJ_DOM(dst_slot) || (u64)live_obj_ep != cap_obj_ep || live_slot_ep != cap_slot_ep)
            err = AOS_EREVOKED;
        else if (cap_egress_allowed(eg_args, sizeof eg_args) != 1)
            err = AOS_EPERM;
    } else {
        struct reply_ticket *t = &g_tickets[t_idx];
        eg_args[0] = (t->state == TICKET_LIVE) ? 1 : 0;
        eg_args[1] = 1;
        eg_args[2] = t->boot_id;
        eg_args[3] = g_boot_id;
        eg_args[4] = t->dst_dom_id;
        eg_args[5] = doms[d].dom_id;
        eg_args[6] = t->dst_dom_gen;
        eg_args[7] = doms[d].dom_gen;
        eg_args[8] = t->reply_tok;
        eg_args[9] = t->reply_tok;
        eg_args[10] = t->slot_ep;
        eg_args[11] = g_ticket_slot_ep[t_idx];
        eg_args[12] = 4;
        eg_args[13] = doms[d].dom_hwm;
        eg_args[14] = doms[d].dom_fhwm;
        eg_args[15] = doms[d].dom_sinks_ceil;
        eg_args[16] = 4;
        eg_args[17] = now_ms;
        eg_args[18] = t->lease_exp_ms;
        if (t->state != TICKET_LIVE || now_ns > t->expires_ns || t->reply_tok != rtok ||
            t->dst_dom_id != doms[d].dom_id || t->dst_dom_gen != doms[d].dom_gen)
            err = AOS_EREVOKED;
        else if (dst->ipc_closed || !dom_is_live_slot((unsigned)dst_slot) || dst->dom_gen != dst_gen)
            err = AOS_ESTALE;
        else if (cap_egress_allowed(eg_args, sizeof eg_args) != 1)
            err = AOS_EPERM;
    }

    struct afs_fold afs_fo;
    memset(&afs_fo, 0, sizeof afs_fo);
    if (err == 0)
        err = is_reply ? afs_reply_gate_locked(d, dst_slot, dst, &g_tickets[t_idx], msg, afs_desc_word, moved_pa, &afs_fo)
                       : afs_request_gate_locked(d, dst, opcode, msg, va, moved_pa, 1);
    if (err == 0 && dst->dom_id != DOM_FILES && capstone_afs_writer_reserved_locked(d))
        err = AOS_EAGAIN; /* the reserved writer's egress is frozen until SPACE_MUT_END */
    int carries_hint = !(is_reply && doms[d].dom_id == DOM_FILES && dst->dom_id != DOM_BLK_DRV);
    /* Neon H1: enforce sender's dom_sinks_ceil across local IPC (never widen to 63u). */
    u32 send_sinks = doms[d].dom_sinks_ceil & 63u;
    if (err == 0 && carries_hint &&
        afs_writer_frozen_locked(dst_slot, dst, doms[d].dom_hwm & 7u, doms[d].dom_fhwm & 7u, send_sinks))
        err = AOS_EAGAIN; /* reserved writer's provenance is frozen until SPACE_MUT_END */

    u64 out_tok = is_reply ? rtok : 0;
    int alloc_ti = -1;
    if (err == 0 && !is_reply) {
        unsigned occ = 0;
        for (unsigned i = 0; i < REPLY_TICKET_SHARED; ++i) {
            if (g_tickets[i].state != TICKET_FREE && g_tickets[i].req_dom_id == doms[d].dom_id &&
                g_tickets[i].req_dom_gen == doms[d].dom_gen)
                ++occ;
            else if (g_tickets[i].state == TICKET_FREE && alloc_ti < 0)
                alloc_ti = (int)i;
        }
        if (occ >= REPLY_TICKET_QUOTA || alloc_ti < 0) err = AOS_ENOMEM;
    }

    if (err != 0) {
        spin_unlock_irqrestore(&permit_lock, prf);
        dst->ring_reserved--;
        dst->ipc_in_flight--;
        if (move_k >= 0 && dst->move_slot_owner_gen[move_k] == dst_gen) dst->move_slot_state[move_k] = MOVE_SLOT_FREE;
        if (moved_pa) frame_owner[(moved_pa - G_POOL) / PG] = KERNEL_RECLAIM;
        spin_unlock_irqrestore(&frame_lock, rf);
        spin_unlock(&prov_lock);
        if (moved_pa) {
            memset(pa_ptr(moved_pa), 0, PG);
            rf = spin_lock_irqsave(&frame_lock);
            frame_free_locked(moved_pa);
            spin_unlock_irqrestore(&frame_lock, rf);
        }
        f[F_RAX] = (u64)err;
        return;
    }

    if (!is_reply) {
        out_tok = ++g_next_reply_tok;
        u64 ttl = ticket_ttl_ns(dst->dom_id, opcode);
        u64 exp_ns = now_ns + ttl;
        u64 exp_ms = (exp_ns + 999999ull) / 1000000ull;
        if (exp_ms < 1) exp_ms = 1;
        struct reply_ticket *nt = &g_tickets[alloc_ti];
        memset(nt, 0, sizeof *nt);
        nt->state = TICKET_LIVE;
        nt->err_code = 0;
        nt->opcode = opcode;
        nt->req_tag = (u16)((msg >> 48) & 0x3fffu);
        nt->req_dom_id = doms[d].dom_id;
        nt->dst_dom_id = dst->dom_id;
        nt->boot_id = g_boot_id;
        nt->req_dom_gen = doms[d].dom_gen;
        nt->dst_dom_gen = dst->dom_gen;
        nt->reply_tok = out_tok;
        nt->slot_ep = ++g_ticket_slot_ep[alloc_ti];
        nt->expires_ns = exp_ns;
        nt->lease_exp_ms = exp_ms;
        afs_ticket_admit_locked(nt, d, dst, moved_pa, msg, opcode);
    } else if (afs_fo.queue) {
        g_tickets[t_idx].state = TICKET_QUEUED; /* rechecked when the caller receives it */
    } else {
        g_tickets[t_idx].state = TICKET_FREE;
        g_ticket_slot_ep[t_idx]++;
    }
    afs_commit_locked(is_reply && afs_fo.queue ? &g_tickets[t_idx] : 0, &afs_fo);

    u8 desc[32];
    memset(desc, 0, sizeof desc);
    p64(desc, 0, msg);
    p32(desc, 8, doms[d].dom_id);
    desc[14] = move_k >= 0 ? (u8)(move_k + 1) : 0;
    /* A Files reply to a client in V1 mode carries only the kernel-checked object-policy fold above, never Files' own
     * accumulated class hint (which aggregates every client and would taint unrelated callers). */
    if (carries_hint) {
        desc[15] = (u8)((doms[d].dom_hwm & 7u) | ((doms[d].dom_fhwm & 7u) << 3));
        cap_merge_prov_locked((unsigned)dst_slot, doms[d].dom_hwm & 7u, doms[d].dom_fhwm & 7u, send_sinks);
    }
    p64(desc, 16, doms[d].dom_gen);
    p64(desc, 24, out_tok);

    if (ipc_ring_push32(dst->ring32, 528, desc, 32) != 0) panic("ipc_ring_push32");
    dst->ring_reserved--;
    dst->ipc_in_flight--;
    if (moved_pa) {
        frame_owner[(moved_pa - G_POOL) / PG] = (u8)(dst_slot + 1);
        __atomic_add_fetch(&dst->pages, 1, __ATOMIC_RELAXED);
        dst->move_pa[move_k] = moved_pa;
        dst->move_slot_state[move_k] = MOVE_SLOT_PUBLISHED;
    }
    spin_unlock_irqrestore(&permit_lock, prf);
    wake_slot_under_framelock((unsigned)dst_slot);
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&prov_lock);

    f[F_RAX] = 0;
    f[F_RDX] = is_reply ? 0 : out_tok;
}

/* Coupled FrameLock -> SchedLock wait transition with DS_DYING recheck (caller holds frame_lock + sched_lock). */
static int ipc_wait_transition_sched_locked(unsigned d) {
    u32 stv = g32(st, ST_DOM(d) + D_STATE);
    if (stv != DS_RUNNING && stv != DS_RUNNABLE) return 0;
    doms[d].ipc_wait = 1;
    sched_set(st, ST_LEN, d, DS_BLOCKED);
    return 1;
}

/* Discards a dequeued reply the receive-time AlienFS recheck refused (prov_lock + frame_lock held on entry, both
 * released here): its page is never mapped (scrubbed and freed) and the caller gets the kernel-synthesized page-less
 * completion `syn`. */
static int afs_recv_discard(unsigned d, u64 *f, const u8 *out, u64 rf, u64 syn) {
    u8 mk = out[14];
    u64 pa = 0, rtok = g64(out, 24);
    if (mk >= 1 && mk <= 16) {
        unsigned k = (unsigned)(mk - 1);
        pa = doms[d].move_pa[k];
        doms[d].move_pa[k] = 0;
        doms[d].move_slot_state[k] = MOVE_SLOT_FREE;
        doms[d].move_slots &= ~(1u << k);
        if (pa >= G_POOL && pa < G_POOL + G_POOL_FRAMES * PG && frame_owner[(pa - G_POOL) / PG] == d + 1) {
            frame_owner[(pa - G_POOL) / PG] = KERNEL_RECLAIM;
            __atomic_sub_fetch(&doms[d].pages, 1, __ATOMIC_RELAXED);
        } else {
            pa = 0;
        }
    }
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&prov_lock);
    if (pa) {
        memset(pa_ptr(pa), 0, PG);
        rf = spin_lock_irqsave(&frame_lock);
        frame_free_locked(pa);
        spin_unlock_irqrestore(&frame_lock, rf);
    }
    f[F_RAX] = syn;
    f[F_RDX] = ((u64)DOM_KERNEL << 32) | (rtok & 0xffffu);
    f[F_R10] = rtok;
    f[F_R8] = 0;
    f[F_R9] = 0;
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
    for (unsigned i = 0; i < REPLY_TICKET_CAP; ++i) {
        struct reply_ticket *t = &g_tickets[i];
        if (t->state == TICKET_EXPIRED_PENDING && t->req_dom_id == doms[d].dom_id && t->req_dom_gen == doms[d].dom_gen) {
            struct reply_ticket snap_t = *t;
            u64 rtok = t->reply_tok;
            u64 syn_msg = IPC_MSG_IS_REPLY | (u64)t->opcode | ((u64)t->err_code << 16) |
                          ((u64)(OUTCOME_ISSUED_INDETERMINATE << 1) << 32) | ((u64)(t->req_tag & 0x3fffu) << 48);
            t->state = TICKET_FREE;
            g_ticket_slot_ep[i]++;
            if (snap_t.req_prov_pending != 0 && dom_is_live_slot(d) && doms[d].dom_gen == snap_t.req_dom_gen)
                cap_merge_ticket_pending_prov_locked(d, &snap_t);
            spin_unlock_irqrestore(&frame_lock, rf);
            spin_unlock(&prov_lock);
            f[F_RAX] = syn_msg;
            f[F_RDX] = ((u64)DOM_KERNEL << 32) | (rtok & 0xffffu);
            f[F_R10] = rtok;
            f[F_R8] = 0;
            f[F_R9] = 0;
            return 0;
        }
    }

    /* 2. Dequeue next LIVE IpcDesc32, skipping RETIRED entries (final Cut-1 halt check, page map, and provenance
     * fold are atomic under prov_lock -> frame_lock -> sched_lock so concurrent NetBroker egress never observes
     * pre-delivery provenance after mapping AND Cut 1 can never halt Files between validation and upt_map). */
    u8 out[32];
    if (ipc_take32(doms[d].ring32, 528, out, 32) == 0) {
        u8 mk = out[14];
        u64 move_va = 0;
        u64 pa = 0;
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
                u64 *ctx = (u64 *)(st + ST_DOM((unsigned)rslot) + D_CTX);
                ctx[F_RIP] = 0x401f0000ull;
                __atomic_store_n((u32 *)(st + ST_DOM((unsigned)rslot) + D_STATE), DS_RUNNABLE, __ATOMIC_SEQ_CST);
                for (unsigned k = 1; k < ncpu; ++k) kick_cpu(k);
            }
        }
#endif
        if (mk >= 1 && mk <= 16) {
            unsigned k = (unsigned)(mk - 1);
            pa = doms[d].move_pa[k];
            doms[d].move_pa[k] = 0;
            if (pa) {
                move_va = U_MOVE + (u64)k * PG;
                AFS_HELD(sched_lock);
#ifdef CAPSTONE_W1_TESTS
                if (fold_ti >= 0) {
                    if (__atomic_load_n(&sched_lock, __ATOMIC_RELAXED)) g_test_recv_held_bits |= 2u;
                    if (!capstone_afs_halted_schedlocked()) g_test_recv_held_bits |= 8u;
                    g_test_recv_seq_map = __atomic_load_n(&g_test_sched_lock_seq, __ATOMIC_RELAXED);
                }
#endif
                if (upt_map(dom_pt(d), PG, (i64)move_va, (i64)pa, 1) != 0) {
                    if (fold_ti >= 0) { /* never delivered: no fold, the queued ticket retires */
                        g_tickets[fold_ti].state = TICKET_FREE;
                        g_ticket_slot_ep[fold_ti]++;
                    }
                    doms[d].move_slot_state[k] = MOVE_SLOT_FREE;
                    doms[d].move_slots &= ~(1u << k);
                    if (pa >= G_POOL && pa < G_POOL + G_POOL_FRAMES * PG &&
                        frame_owner[(pa - G_POOL) / PG] == d + 1) {
                        frame_owner[(pa - G_POOL) / PG] = KERNEL_RECLAIM;
                        __atomic_sub_fetch(&doms[d].pages, 1, __ATOMIC_RELAXED);
                    } else {
                        pa = 0;
                    }
                    spin_unlock_irqrestore(&sched_lock, srf);
                    spin_unlock_irqrestore(&frame_lock, rf);
                    spin_unlock(&prov_lock);
                    if (pa) {
                        memset(pa_ptr(pa), 0, PG);
                        rf = spin_lock_irqsave(&frame_lock);
                        frame_free_locked(pa);
                        spin_unlock_irqrestore(&frame_lock, rf);
                    }
                    f[F_RAX] = (u64)AOS_EFAULT;
                    return 0;
                }
                doms[d].move_slot_state[k] = MOVE_SLOT_MAPPED;
                doms[d].move_slots |= 1u << k;
            } else {
                doms[d].move_slot_state[k] = MOVE_SLOT_FREE;
                doms[d].move_slots &= ~(1u << k);
            }
        }
        if (fold_ti >= 0) afs_recv_fold_prov_framelocked(d, fold_ti, g64(out, 24));
        spin_unlock_irqrestore(&sched_lock, srf);
        spin_unlock_irqrestore(&frame_lock, rf);
        spin_unlock(&prov_lock);

        u64 rtok = g64(out, 24);
        f[F_RAX] = g64(out, 0);
        f[F_RDX] = ((u64)g32(out, 8) << 32) | (rtok & 0xffffu);
        f[F_R10] = rtok;
        f[F_R8] = move_va;
        f[F_R9] = g64(out, 16);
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
    if ((va & (PG - 1)) || n == 0 || n > 32) return AOS_EINVAL;
    int heap = va >= U_HEAP && va < U_HEAP_END && n <= (U_HEAP_END - va) / PG;
    int move = va >= U_MOVE && va < U_MOVE_END && n <= (U_MOVE_END - va) / PG;
    if (!heap && !(nr == SYS_MEM_UNMAP && move)) return AOS_EINVAL;
    if (nr == SYS_MEM_ALLOC_PAGES) {
        for (u64 i = 0; i < n; ++i, va += PG)
            if (dom_map_fresh(d, va, 1) != 0) return i ? (i64)i : AOS_ENOMEM;
        return (i64)n;
    }
    u8 *pt = dom_pt(d);
    u64 freed[32];
    unsigned nf = 0;
    u64 rf = spin_lock_irqsave(&frame_lock);
    if (move) {
        for (u64 i = 0; i < n; ++i) {
            unsigned k = (unsigned)(((va + i * PG) - U_MOVE) / PG);
            if (doms[d].move_slot_state[k] == MOVE_SLOT_RESERVED || doms[d].move_slot_state[k] == MOVE_SLOT_PUBLISHED) {
                spin_unlock_irqrestore(&frame_lock, rf);
                return AOS_EBUSY;
            }
        }
    }
    for (u64 i = 0; i < n; ++i, va += PG) {
        i64 pa = upt_lookup(pt, PG, (i64)va, 0);
        if (pa == -2) p64(pt, ((va >> 12) & 511) * 8, 0);
        if (pa >= 0) {
            tlb_unmap(pt, PG, (i64)va);
            invlpg(va);
            if (pa >= (i64)G_POOL && pa < (i64)(G_POOL + G_POOL_FRAMES * PG) && frame_owner[((u64)pa - G_POOL) / PG] == d + 1) {
                frame_owner[((u64)pa - G_POOL) / PG] = KERNEL_RECLAIM;
                freed[nf++] = (u64)pa;
                __atomic_sub_fetch(&doms[d].pages, 1, __ATOMIC_RELAXED);
            }
        }
        if (move) {
            unsigned k = (unsigned)((va - U_MOVE) / PG);
            doms[d].move_slot_state[k] = MOVE_SLOT_FREE;
            doms[d].move_slots &= ~(1u << k);
        }
    }
    spin_unlock_irqrestore(&frame_lock, rf);
    for (unsigned i = 0; i < nf; ++i) memset(pa_ptr(freed[i]), 0, PG);
    rf = spin_lock_irqsave(&frame_lock);
    for (unsigned i = 0; i < nf; ++i) frame_free_locked(freed[i]);
    spin_unlock_irqrestore(&frame_lock, rf);
    return (i64)n;
}

static i64 sys_dma_cap(unsigned d, u64 slot, u64 va) {
    if (cap_obj_permit(d, slot, AOS_R_USE) != OBJ_DMA) return AOS_EPERM;
    if ((va & (PG - 1)) || va < U_DMA || va >= U_DMA_END) return AOS_EINVAL;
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
static u64 g_blk_probe_phys;
static int g_blk_probe_dom_slot = -1;
static u64 g_blk_probe_dom_gen;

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
    g_blk_probe_phys = 0;
    g_blk_probe_dom_slot = -1;
    g_blk_probe_dom_gen = 0;
}

static i64 sys_blk_io_cap(unsigned d, u64 *f) {
    u64 cap = f[F_RDI], op = f[F_RSI], arg = f[F_RDX], va = f[F_R10];
    if (op == NET_OP_TX_IDX || op == NET_OP_RX_IDX) {
        if (doms[d].dom_id != DOM_NIC_DRV || cap_obj_permit(d, cap, AOS_R_USE) != OBJ_NET) return AOS_EPERM;
        return netbroker_sys_net_idx(d, doms[d].dom_gen, op, arg);
    }
    if (op == BLK_OP_INIT) {
        if (doms[d].dom_id != DOM_BLK_DRV || cap_obj_permit(d, cap, AOS_R_USE) != OBJ_BLK) return AOS_EPERM;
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
    i64 need = (op == BLK_OP_WRITE || op == BLK_OP_FLUSH) ? (AOS_R_USE | AOS_R_WRITE) : AOS_R_USE;
    if (cap_obj_permit(d, cap, need) != OBJ_BLK) return AOS_EPERM;
    const struct boot_info_cap *bi_b = (const struct boot_info_cap *)(uintptr_t)G_BOOT_INFO;
    int tpm_mode = (bi_b->flags & G_BOOT_INFO_FLAG_TPM) != 0;
    u64 phys = 0;
    if (op == BLK_OP_READ || op == BLK_OP_WRITE) {
        i64 pa = upt_lookup(dom_pt(d), PG, (i64)va, op == BLK_OP_READ);
        if (pa < 0 || pa < (i64)G_DMA_USER || pa >= (i64)(G_DMA_USER + G_DMA_USER_FRAMES * PG) ||
            dma_owner[((u64)pa - G_DMA_USER) / PG] != d + 1)
            return AOS_EFAULT;
        phys = (u64)pa;
    }
    if (op == BLK_OP_WRITE && tpm_mode) {
        if (arg < 8208ull || (arg & 7ull) != 0 || arg > 16384ull - 8ull) return AOS_EPERM;
        u32 rel_lba = (u32)((arg - 8208ull) / 8ull);
        /* Opus H2 / M2: atomically validate ownership, admit write, snapshot U_DMA into kernel-owned
         * G_DMA_R3_BOUNCE, and mark g_blk_inflight_r3_write under frame_lock BEFORE submitting DMA! */
        u64 rf = spin_lock_irqsave(&frame_lock);
        if (dma_owner[(phys - G_DMA_USER) / PG] != d + 1) {
            spin_unlock_irqrestore(&frame_lock, rf);
            return AOS_EFAULT;
        }
        if (g_blk_inflight_r3_write || g_blk_inflight_r3_flush) {
            spin_unlock_irqrestore(&frame_lock, rf);
            return AOS_EBUSY;
        }
        if (!kkeystore_r3_write_admit_locked(rel_lba)) {
            spin_unlock_irqrestore(&frame_lock, rf);
            return AOS_EPERM;
        }
        memcpy(pa_ptr(G_DMA_R3_BOUNCE), pa_ptr(phys), PG);
        g_blk_inflight_r3_write = 1;
        g_blk_inflight_r3_lba = rel_lba;
        g_blk_inflight_r3_phys = G_DMA_R3_BOUNCE;
        spin_unlock_irqrestore(&frame_lock, rf);
        i64 rc = capstone_blk_io(d, doms[d].dom_gen, op, arg, G_DMA_R3_BOUNCE, f[F_R8]);
        if (rc != 0) {
            rf = spin_lock_irqsave(&frame_lock);
            if (g_blk_inflight_r3_write) {
                g_blk_inflight_r3_write = 0;
                kkeystore_r3_invalidate_lba_locked(rel_lba);
                kkeystore_r3_write_done_locked();
            }
            spin_unlock_irqrestore(&frame_lock, rf);
            (void)capstone_try_finish_deferred_files();
            kick_cpu(0);
        }
        return rc;
    }
    if (op == BLK_OP_FLUSH && tpm_mode) {
        u64 rf = spin_lock_irqsave(&frame_lock);
        if (g_blk_inflight_r3_write || g_blk_inflight_r3_flush) {
            spin_unlock_irqrestore(&frame_lock, rf);
            return AOS_EBUSY;
        }
        g_blk_inflight_r3_flush = 1;
        spin_unlock_irqrestore(&frame_lock, rf);
        i64 rc = capstone_blk_io(d, doms[d].dom_gen, op, arg, phys, f[F_R8]);
        if (rc != 0) {
            rf = spin_lock_irqsave(&frame_lock);
            g_blk_inflight_r3_flush = 0;
            spin_unlock_irqrestore(&frame_lock, rf);
        }
        return rc;
    }
    int armed_probe = 0;
    if (op == BLK_OP_READ && doms[d].dom_id == DOM_BLK_DRV &&
        __atomic_load_n(&doms[d].svc_ready, __ATOMIC_ACQUIRE) == 0 && arg == 8208ull) {
        u64 rf = spin_lock_irqsave(&frame_lock);
        if (dma_owner[(phys - G_DMA_USER) / PG] == d + 1) {
            g_blk_probe_phys = phys;
            g_blk_probe_dom_slot = (int)d;
            g_blk_probe_dom_gen = doms[d].dom_gen;
            armed_probe = 1;
        }
        spin_unlock_irqrestore(&frame_lock, rf);
    }
    i64 rc = capstone_blk_io(d, doms[d].dom_gen, op, arg, phys, f[F_R8]); /* R8: the Files request token served */
    if (armed_probe && rc != 0) {
        u64 rf = spin_lock_irqsave(&frame_lock);
        if (g_blk_probe_dom_slot == (int)d && g_blk_probe_dom_gen == doms[d].dom_gen) {
            g_blk_probe_phys = 0;
            g_blk_probe_dom_slot = -1;
            g_blk_probe_dom_gen = 0;
        }
        spin_unlock_irqrestore(&frame_lock, rf);
    }
    if (op == BLK_OP_STATUS && (rc == 1 || rc == AOS_EIO)) {
        int was_w = 0, was_f = 0;
        u32 w_lba = 0;
        u64 w_phys = 0;
        u64 rf = spin_lock_irqsave(&frame_lock);
        if (g_blk_inflight_r3_write) {
            was_w = 1;
            w_lba = g_blk_inflight_r3_lba;
            w_phys = g_blk_inflight_r3_phys;
        }
        if (g_blk_inflight_r3_flush) {
            was_f = 1;
            g_blk_inflight_r3_flush = 0;
        }
        spin_unlock_irqrestore(&frame_lock, rf);
        if (was_w) {
            /* Hash & record the EXACT kernel-owned G_DMA_R3_BOUNCE snapshot BEFORE releasing write drain!
             * If STATUS failed (rc != 1), invalidate g_r3_tx_writes[w_lba] (+ disk slot if lba < 2). */
            if (rc == 1) kkeystore_r3_on_blk_write(w_lba, (const u8 *)pa_ptr(w_phys));
            rf = spin_lock_irqsave(&frame_lock);
            if (g_blk_inflight_r3_write) {
                g_blk_inflight_r3_write = 0;
                if (rc != 1) kkeystore_r3_invalidate_lba_locked(w_lba);
                kkeystore_r3_write_done_locked();
            }
            spin_unlock_irqrestore(&frame_lock, rf);
            (void)capstone_try_finish_deferred_files();
            kick_cpu(0);
        }
        if (was_f && rc == 1) kkeystore_r3_on_blk_flush();
        rf = spin_lock_irqsave(&frame_lock);
        if (g_blk_probe_phys != 0 && g_blk_probe_dom_slot == (int)d &&
            g_blk_probe_dom_gen == doms[d].dom_gen) {
            u64 pphys = g_blk_probe_phys;
            g_blk_probe_phys = 0;
            g_blk_probe_dom_slot = -1;
            g_blk_probe_dom_gen = 0;
            if (rc == 1 && doms[d].dom_id == DOM_BLK_DRV &&
                __atomic_load_n(&doms[d].svc_ready, __ATOMIC_ACQUIRE) == 0 &&
                pphys >= G_DMA_USER && pphys < G_DMA_USER + G_DMA_USER_FRAMES * PG &&
                dma_owner[(pphys - G_DMA_USER) / PG] == d + 1) {
                /* One-time blk_drv startup IRQ self-test compatibility for encrypted AOSKBLK1 or fresh
                 * blank V2.1 Region 3 (does NOT alter disk; files later reads raw unmodified disk bytes). */
                u8 *p = (u8 *)pa_ptr(pphys);
                if (mem_eq(p, (const u8 *)"AOSKBLK1", 8)) {
                    p[3] = 'B';
                } else if (tpm_mode) {
                    int all0 = 1, allff = 1;
                    for (u32 i = 0; i < 64u; ++i) {
                        if (p[i] != 0x00u) all0 = 0;
                        if (p[i] != 0xffu) allff = 0;
                    }
                    if (all0 || allff) {
                        p[0] = 'A'; p[1] = 'O'; p[2] = 'S'; p[3] = 'B';
                    }
                }
            }
        }
        spin_unlock_irqrestore(&frame_lock, rf);
    }
    return rc;
}

static int sys_irq_wait_cap(unsigned d, unsigned c, u64 *f) {
    i64 oid = cap_obj_permit(d, f[F_RDI], AOS_R_USE);
    if (oid != OBJ_IRQ_BLK && oid != OBJ_IRQ_NET) {
        f[F_RAX] = (u64)AOS_EPERM;
        return 0;
    }
    unsigned which = (oid == OBJ_IRQ_NET) ? 1u : 0u;
    u64 srf = spin_lock_irqsave(&sched_lock);
    if (!dom_is_live_slot(d)) {
        resched_locked(f, c);
        spin_unlock_irqrestore(&sched_lock, srf);
        stop_if_idle_now(c);
        return 1;
    }
    i64 n = irq_take(which, d);
    if (n != 0) {
        spin_unlock_irqrestore(&sched_lock, srf);
        f[F_RAX] = (u64)n;
        return 0;
    }
    doms[d].irq_wait = 1;
    sched_set(st, ST_LEN, d, DS_BLOCKED);
    f[F_RIP] -= 2;
    resched_locked(f, c);
    spin_unlock_irqrestore(&sched_lock, srf);
    stop_if_idle_now(c);
    return 1;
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

    if (op == CAP32_OP_TICKET_CREATE) {
        if (caller_id != DOM_DISPLAY) return AOS_EPERM;
        if (arg < U_HEAP || arg >= U_HEAP_END || sizeof(struct consent_ticket_req) > U_HEAP_END - arg) return AOS_EINVAL;
        struct consent_ticket_req req;
        if (!dom_copy_from_user(d, &req, arg, sizeof req)) return AOS_EFAULT;
        if (req.reserved != 0 || req.space_id < 1 || req.space_id > 3 || req.owner_dom_id != DOM_FILES ||
            req.obj_id == 0 || req.obj_meta_epoch == 0 || req.req_dom_id == 0 || req.req_dom_id == DOM_FILES ||
            req.dest_port == 0 || req.proto == 0)
            return AOS_EINVAL;
        u64 confirm_ms = clock_ns() / 1000000ull;
        if (req.expiry_ms <= confirm_ms || req.expiry_ms > confirm_ms + 5000ull) return AOS_EINVAL;

        u64 prf = spin_lock_irqsave(&permit_lock);
        /* The store halt joins the Space epochs at this final gate, serialized with Cut 1 (sched_lock) while
         * permit_lock is held through publication, so a Files / blk_drv death closes it at the same boundary. */
        if ((g_space_epoch[req.space_id] & 1ull) != 0 || g_space_needs_reconcile[req.space_id] ||
            capstone_afs_halt_serialized()) {
            spin_unlock_irqrestore(&permit_lock, prf);
            return AOS_EAGAIN;
        }
        if (req.picker_space_epoch != g_space_epoch[req.space_id] ||
            req.presented_egress_epoch != g_live_egress_epoch || req.ev_m_gen != g_ev_m_gen) {
            spin_unlock_irqrestore(&permit_lock, prf);
            return AOS_ESTALE;
        }
        int rslot = find_live_slot_by_dom_id(req.req_dom_id);
        int oslot = find_live_slot_by_dom_id(req.owner_dom_id);
        if (rslot < 0 || doms[rslot].dom_gen != req.req_dom_gen || oslot < 0) {
            spin_unlock_irqrestore(&permit_lock, prf);
            return AOS_ESTALE;
        }
        int free_i = -1;
        for (unsigned i = 0; i < CONSENT_TICKET_CAP; ++i) {
            if (g_consent_tickets[i].state == CTICKET_FREE) {
                free_i = (int)i;
                break;
            }
        }
        if (free_i < 0) {
            for (unsigned i = 0; i < CONSENT_TICKET_CAP; ++i) {
                if (g_consent_tickets[i].state != CTICKET_ARMED || confirm_ms > g_consent_tickets[i].expiry_ms) {
                    g_consent_tickets[i].state = CTICKET_FREE;
                    free_i = (int)i;
                    break;
                }
            }
        }
        if (free_i < 0) {
            spin_unlock_irqrestore(&permit_lock, prf);
            return AOS_ENOMEM;
        }
#ifdef CAPSTONE_W1_TESTS
        afs_test_cut1_pause_wait();
#endif
        /* Hold sched_lock across the Cut-1 halt check and ticket publication (permit_lock -> sched_lock). */
        u64 srf = spin_lock_irqsave(&sched_lock);
        if (capstone_afs_halted_schedlocked()) {
            spin_unlock_irqrestore(&sched_lock, srf);
            spin_unlock_irqrestore(&permit_lock, prf);
            return AOS_EAGAIN;
        }
        struct consent_ticket *tk = &g_consent_tickets[free_i];
        memset(tk, 0, sizeof *tk);
        tk->state = CTICKET_ARMED;
        tk->cancelled = 0;
        tk->ticket_id = ++g_next_consent_tid;
        tk->boot_id = g_boot_id;
        tk->req_dom_id = req.req_dom_id;
        tk->owner_dom_id = req.owner_dom_id;
        tk->req_dom_gen = req.req_dom_gen;
        tk->owner_dom_gen = doms[oslot].dom_gen;
        tk->display_dom_gen = doms[d].dom_gen;
        tk->space_id = req.space_id;
        tk->obj_id = req.obj_id;
        tk->obj_ver = req.obj_ver;
        tk->expiry_ms = req.expiry_ms;
        tk->confirm_ms = confirm_ms;
        tk->presented_egress_epoch = req.presented_egress_epoch;
        tk->picker_space_epoch = req.picker_space_epoch;
        tk->obj_meta_epoch = req.obj_meta_epoch;
        tk->sink = req.sink;
        tk->dest_ip = req.dest_ip;
        tk->dest_port = req.dest_port;
        tk->proto = req.proto;
        tk->ev_m_gen = req.ev_m_gen;
        memcpy(tk->photo_cid, req.photo_cid, 32);
        u64 tid = tk->ticket_id;
        spin_unlock_irqrestore(&sched_lock, srf);
        spin_unlock_irqrestore(&permit_lock, prf);
        return (i64)tid;
    }

    if (op == CAP32_OP_MINT) {
        if (caller_id != DOM_FILES) return AOS_EPERM;
        if (arg < U_HEAP || arg >= U_HEAP_END || sizeof(struct cap32_mint_req) > U_HEAP_END - arg) return AOS_EINVAL;
        struct cap32_mint_req req;
        if (!dom_copy_from_user(d, &req, arg, sizeof req)) return AOS_EFAULT;
        if (req.space_id < 1 || req.space_id > 3 || req.ticket_id == 0) return AOS_EINVAL;

        u64 prf = spin_lock_irqsave(&permit_lock);
        /* The store halt joins the Space epochs at this final gate, serialized with Cut 1 (sched_lock) while
         * permit_lock is held through publication, so a Files / blk_drv death closes it at the same boundary. */
        if ((g_space_epoch[req.space_id] & 1ull) != 0 || g_space_needs_reconcile[req.space_id] ||
            capstone_afs_halt_serialized()) {
            spin_unlock_irqrestore(&permit_lock, prf);
            return AOS_EAGAIN;
        }
        struct consent_ticket *tk = 0;
        for (unsigned i = 0; i < CONSENT_TICKET_CAP; ++i) {
            if (g_consent_tickets[i].state != CTICKET_FREE && g_consent_tickets[i].ticket_id == req.ticket_id) {
                tk = &g_consent_tickets[i];
                break;
            }
        }
        if (!tk) {
            spin_unlock_irqrestore(&permit_lock, prf);
            return AOS_EREVOKED;
        }
        u64 now_ms = clock_ns() / 1000000ull;
        int rslot = find_live_slot_by_dom_id(tk->req_dom_id);
        int dslot = find_live_slot_by_dom_id(DOM_DISPLAY);
        int bound_match = (req.dst_dom_id == tk->req_dom_id && req.dst_dom_gen == tk->req_dom_gen &&
                           req.space_id == tk->space_id && req.obj_id == tk->obj_id && req.obj_ver == tk->obj_ver &&
                           req.expiry_ms == tk->expiry_ms && req.sink == tk->sink && req.dest_ip == tk->dest_ip &&
                           mem_eq(req.photo_cid, tk->photo_cid, 32));
        u64 mint_args[36];
        mint_args[0] = caller_id;
        mint_args[1] = tk->owner_dom_id;
        mint_args[2] = tk->req_dom_id;
        mint_args[3] = 1ull; /* PHOTO-PICK */
        mint_args[4] = 3ull; /* CONFIRMED */
        mint_args[5] = 1ull; /* ALLOW */
        mint_args[6] = rslot >= 0 ? 1ull : 0ull;
        mint_args[7] = tk->req_dom_gen;
        mint_args[8] = rslot >= 0 ? doms[rslot].dom_gen : 0ull;
        mint_args[9] = tk->boot_id;
        mint_args[10] = g_boot_id;
        mint_args[11] = tk->owner_dom_gen;
        mint_args[12] = doms[d].dom_gen;
        mint_args[13] = rslot >= 0 ? 1ull : 0ull;
        mint_args[14] = tk->obj_id;
        mint_args[15] = (u64)bound_match;
        mint_args[16] = (tk->space_id == 2 && tk->obj_id >= 1) ? 1ull : 0ull;
        mint_args[17] = now_ms;
        mint_args[18] = tk->expiry_ms;
        mint_args[19] = tk->confirm_ms;
        mint_args[20] = 5000ull;
        mint_args[21] = 1ull;
        mint_args[22] = 0ull;
        mint_args[23] = capstone_display_quarantined() ? 1ull : 0ull;
        mint_args[24] = tk->state == CTICKET_ARMED ? 1ull : 0ull;
        mint_args[25] = tk->cancelled ? 1ull : 0ull;
        mint_args[26] = tk->display_dom_gen;
        mint_args[27] = dslot >= 0 ? doms[dslot].dom_gen : 0ull;
        mint_args[28] = tk->ev_m_gen;
        mint_args[29] = g_ev_m_gen;
        mint_args[30] = tk->presented_egress_epoch;
        mint_args[31] = g_live_egress_epoch;
        mint_args[32] = tk->picker_space_epoch;
        mint_args[33] = g_space_epoch[tk->space_id];
        mint_args[34] = tk->obj_meta_epoch;
        mint_args[35] = req.obj_meta_epoch;

        if (capstone_consent_mint_admit(mint_args, sizeof mint_args) != 1) {
            i64 err = AOS_EPERM;
            if (tk->state != CTICKET_ARMED || tk->cancelled || now_ms > tk->expiry_ms) err = AOS_EREVOKED;
            else if (rslot < 0 || doms[rslot].dom_gen != tk->req_dom_gen || dslot < 0 ||
                     doms[dslot].dom_gen != tk->display_dom_gen || doms[d].dom_gen != tk->owner_dom_gen ||
                     tk->ev_m_gen != g_ev_m_gen || tk->presented_egress_epoch != g_live_egress_epoch ||
                     tk->picker_space_epoch != g_space_epoch[tk->space_id] || req.obj_meta_epoch != tk->obj_meta_epoch)
                err = AOS_ESTALE;
            spin_unlock_irqrestore(&permit_lock, prf);
            return err;
        }

        /* Authoritative binding pre-check BEFORE allocating/minting any Cap32 slot (zero slot leak). */
        if (tk->dest_port == 0 || tk->proto == 0 || tk->ev_m_gen != g_ev_m_gen ||
            tk->picker_space_epoch != g_space_epoch[tk->space_id]) {
            spin_unlock_irqrestore(&permit_lock, prf);
            return AOS_ESTALE;
        }

        /* Select free non-saturated Cap32 slot BEFORE mutating ticket state (all-or-nothing publication).
         * Reclaim any expired unused Cap32 handles under PermitLock before returning AOS_ENOMEM. */
        int free_slot = -1;
        for (unsigned s = 0; s < 32; ++s) {
            u16 fl = rd_u16(g_cap32_tbl, (u64)s * 32ull + 26ull);
            u32 se = g32(g_cap32_tbl, (u64)s * 32ull + 20ull);
            if ((fl & CAP32_FLAG_LIVE) == 0 && se < 2147483646u) {
                free_slot = (int)s;
                break;
            }
        }
        if (free_slot < 0) {
            for (unsigned s = 0; s < 32; ++s) {
                u16 fl = rd_u16(g_cap32_tbl, (u64)s * 32ull + 26ull);
                u32 se = g32(g_cap32_tbl, (u64)s * 32ull + 20ull);
                if ((fl & CAP32_FLAG_LIVE) != 0 && g_consent_bind[s].active && now_ms > g_consent_bind[s].expiry_ms &&
                    se < 2147483645u) {
                    (void)cap32_revoke_slot(g_cap32_tbl, CAP32_LEN, (i64)s);
                    memset(&g_consent_bind[s], 0, sizeof g_consent_bind[s]);
                    free_slot = (int)s;
                    break;
                }
            }
        }
        if (free_slot < 0) {
            spin_unlock_irqrestore(&permit_lock, prf);
            return AOS_ENOMEM;
        }
        /* Authoritative binding: validate dest_port, proto, ev_m_gen, and picker_space_epoch BEFORE mutating
         * g_cap32_tbl so a stale/invalid ticket never leaks a live Cap32 slot. */
        if (tk->dest_port == 0 || tk->proto == 0 || tk->ev_m_gen != g_ev_m_gen ||
            tk->picker_space_epoch != g_space_epoch[tk->space_id]) {
            spin_unlock_irqrestore(&permit_lock, prf);
            return AOS_ESTALE;
        }
#ifdef CAPSTONE_W1_TESTS
        afs_test_cut1_pause_wait();
#endif
        /* Hold sched_lock across the Cut-1 halt check and final Cap32 mint publication (permit_lock -> sched_lock). */
        u64 srf = spin_lock_irqsave(&sched_lock);
        if (capstone_afs_halted_schedlocked()) {
            spin_unlock_irqrestore(&sched_lock, srf);
            spin_unlock_irqrestore(&permit_lock, prf);
            return AOS_EAGAIN;
        }
        i64 h = cap32_mint(g_cap32_tbl, CAP32_LEN, objs, OBJS_LEN,
                           (i64)((u64)free_slot | ((u64)OBJ_CONSENT << 32)),
                           (i64)((u64)AOS_R_USE | ((u64)(CAP32_FLAG_LIVE | CAP32_FLAG_ONESHOT) << 32)));
        if (h < 0) {
            spin_unlock_irqrestore(&sched_lock, srf);
            spin_unlock_irqrestore(&permit_lock, prf);
            return AOS_ENOMEM;
        }
        tk->state = CTICKET_PUBLISHED;
        struct consent_bind *cb = &g_consent_bind[free_slot];
        memset(cb, 0, sizeof *cb);
        cb->active = 1;
        cb->dst_dom_id = tk->req_dom_id;
        cb->dst_dom_gen = tk->req_dom_gen;
        cb->space_id = tk->space_id;
        cb->obj_id = tk->obj_id;
        cb->obj_ver = tk->obj_ver;
        cb->obj_meta_epoch = tk->obj_meta_epoch;
        cb->expiry_ms = tk->expiry_ms;
        cb->presented_egress_epoch = tk->presented_egress_epoch;
        cb->picker_space_epoch = tk->picker_space_epoch;
        cb->sink = tk->sink;
        cb->dest_ip = tk->dest_ip;
        cb->dest_port = tk->dest_port;
        cb->proto = tk->proto;
        memcpy(cb->photo_cid, tk->photo_cid, 32);
        spin_unlock_irqrestore(&sched_lock, srf);
        spin_unlock_irqrestore(&permit_lock, prf);
        return h;
    }

    if (op == CAP32_OP_REVOKE) {
        if (caller_id != DOM_INIT && caller_id != DOM_FILES) return AOS_EPERM;
        u64 slot = arg & 0xffffffffull;
        u64 gen = arg >> 32;
        if (slot >= 32 || gen == 0) return AOS_EINVAL;
        u64 prf = spin_lock_irqsave(&permit_lock);
        u16 fl = rd_u16(g_cap32_tbl, slot * 32ull + 26ull);
        u32 cur_ep = g32(g_cap32_tbl, slot * 32ull + 20ull);
        if ((fl & CAP32_FLAG_LIVE) == 0 || (u64)cur_ep != gen) {
            spin_unlock_irqrestore(&permit_lock, prf);
            return AOS_EREVOKED;
        }
        (void)cap32_revoke_slot(g_cap32_tbl, CAP32_LEN, (i64)slot);
        memset(&g_consent_bind[slot], 0, sizeof g_consent_bind[slot]);
        spin_unlock_irqrestore(&permit_lock, prf);
        return 0;
    }

    if (op == CAP32_OP_SNAPSHOT_EGRESS) {
        if (caller_id != DOM_DISPLAY) return AOS_EPERM;
        if (arg < U_HEAP || arg >= U_HEAP_END || sizeof(struct egress_snapshot) > U_HEAP_END - arg) return AOS_EINVAL;
        struct egress_snapshot snap;
        memset(&snap, 0, sizeof snap);
        u64 prf = spin_lock_irqsave(&permit_lock);
        snap.egress_epoch = g_live_egress_epoch;
        snap.dest_ip = 0x0a2a0001u; /* 10.42.0.1 */
        snap.dest_port = 4242u;
        snap.proto = 17u; /* UDP */
        snap.zone_mask = 2u; /* LAN */
        snap.max_req_bytes = 1400u;
        snap.flags = 1u;
        snap.ev_m_gen = g_ev_m_gen;
        spin_unlock_irqrestore(&permit_lock, prf);
        return dom_copy_to_user(d, arg, &snap, sizeof snap) ? 0 : AOS_EFAULT;
    }

    if (op == CAP32_OP_STORE_FENCE) return caller_id == DOM_FILES ? afs_store_fence_op(d) : AOS_EPERM;

    if (op == CAP32_OP_TICKET_PROV) return caller_id == DOM_FILES ? afs_ticket_prov(d, arg, aux) : AOS_EPERM;
    if (op == CAP32_OP_POLICY_INFO) return caller_id == DOM_FILES ? afs_policy_info(d, arg) : AOS_EPERM;

    if ((op >= CAP32_OP_SPACE_MUT_BEGIN && op <= CAP32_OP_SNAPSHOT_SPACE_EPOCH) || op == CAP32_OP_SPACE_MUT_PLAN) {
        if (caller_id != DOM_FILES) return AOS_EPERM;
        return afs_space_op(d, op, arg, aux);
    }

    return AOS_EINVAL;
}

/* ---- Wave-2 Syscall 21: SYS_GPU_COMMIT ---- */
static i64 sys_gpu_commit(unsigned d, u64 gpu_cap, u64 band, u64 rect_xy, u64 rect_wh, u64 buf_va) {
    if (band > 1) return AOS_EINVAL;
    i64 need = band == 0 ? AOS_R_USE : (AOS_R_USE | AOS_R_WRITE);
    if (band == 1 && doms[d].dom_id != DOM_DISPLAY) return AOS_EPERM;
    if (cap_obj_permit(d, gpu_cap, need) != (i64)OBJ_GPU) return AOS_EPERM;
    if (capstone_display_quarantined()) return AOS_EIO;
    if ((rect_xy >> 32) != 0 || (rect_wh >> 32) != 0) return AOS_EINVAL;

    u32 rx = (u32)(rect_xy & 0xffffu);
    u32 ry = (u32)((rect_xy >> 16) & 0xffffu);
    u32 rw = (u32)(rect_wh & 0xffffu);
    u32 rh = (u32)((rect_wh >> 16) & 0xffffu);
    i64 lim = (i64)VGPU_W | ((i64)(band == 0 ? VGPU_CLIENT_H : VGPU_OVL_H) << 16);
    if (vgpu_rect_safe((i64)rect_xy, (i64)rect_wh, lim) != 1) return AOS_EINVAL;

    u64 total_bytes = (u64)rw * (u64)rh * 4ull;
    if (total_bytes == 0 || buf_va < U_HEAP || buf_va >= U_HEAP_END || total_bytes > U_HEAP_END - buf_va)
        return AOS_EINVAL;

    /* Pre-validate every user page in [buf_va, buf_va + total_bytes) before acquiring GpuLock. */
    u64 pg_lo = buf_va & ~(PG - 1);
    u64 pg_hi = (buf_va + total_bytes + PG - 1) & ~(PG - 1);
    u8 *pt = dom_pt(d);
    for (u64 pg = pg_lo; pg < pg_hi; pg += PG) {
        if (upt_lookup(pt, PG, (i64)pg, 0) < 0) return AOS_EFAULT;
    }
    i64 cr = capstone_gpu_commit_user(d, (u32)band, rx, ry, rw, rh, buf_va, 500);
    if (cr == 0 && g_b1_boot_ns != 0) {
        if (band == 0) {
            __atomic_store_n(&g_b1_seen_client, 1, __ATOMIC_RELEASE);
        } else if (band == 1 && __atomic_load_n(&g_b1_seen_client, __ATOMIC_ACQUIRE) &&
                   !__atomic_exchange_n(&g_b1_logged, 1, __ATOMIC_ACQ_REL)) {
            u64 flush_ns = clock_ns();
            u64 sp_end = __atomic_load_n(&g_b1_spawn_done_ns, __ATOMIC_ACQUIRE);
            g_b1_s1_us = (g_b1_stage1_done_ns > g_b1_boot_ns)
                             ? (i64)((g_b1_stage1_done_ns - g_b1_boot_ns) / 1000ull)
                             : -1;
            g_b1_sp_us = (sp_end > g_b1_stage1_done_ns)
                             ? (i64)((sp_end - g_b1_stage1_done_ns) / 1000ull)
                             : -1;
            g_b1_ff_us = (flush_ns > g_b1_boot_ns)
                             ? (i64)((flush_ns - g_b1_boot_ns) / 1000ull)
                             : -1;
        }
    }
    return cr;
}

/* ---- Wave-2 Syscall 22: SYS_INP_RECV ---- */
static int sys_inp_recv(unsigned d, unsigned c, u64 *f) {
    u64 inp_cap = f[F_RDI], out_va = f[F_RSI], flags = f[F_RDX];
    if (doms[d].dom_id != DOM_DISPLAY || cap_obj_permit(d, inp_cap, AOS_R_USE) != (i64)OBJ_INP) {
        f[F_RAX] = (u64)AOS_EPERM;
        return 0;
    }
    if (out_va < U_HEAP || out_va >= U_HEAP_END || sizeof(struct cap_inp_event) > U_HEAP_END - out_va) {
        f[F_RAX] = (u64)AOS_EINVAL;
        return 0;
    }
    /* Verify writable user buffer. */
    u64 pg_lo = out_va & ~(PG - 1);
    u64 pg_hi = (out_va + sizeof(struct cap_inp_event) + PG - 1) & ~(PG - 1);
    for (u64 pg = pg_lo; pg < pg_hi; pg += PG) {
        if (upt_lookup(dom_pt(d), PG, (i64)pg, 1) < 0) {
            f[F_RAX] = (u64)AOS_EFAULT;
            return 0;
        }
    }

    struct cap_inp_event ev;
    if ((flags & 1ull) == 0) {
        doms[d].inp_restarted = 0;
        __atomic_store_n(&doms[d].inp_deadline_ns, 0ull, __ATOMIC_RELEASE);
        if (!capstone_inp_try_pop(&ev)) {
            f[F_RAX] = (u64)AOS_EAGAIN;
            return 0;
        }
        f[F_RAX] = dom_copy_to_user(d, out_va, &ev, sizeof ev) ? 0 : (u64)AOS_EFAULT;
        return 0;
    }

    u64 now = clock_ns();
    if (!doms[d].inp_restarted) {
        __atomic_store_n(&doms[d].inp_deadline_ns, now + 500000000ull, __ATOMIC_RELEASE);
    }
    u64 dl = __atomic_load_n(&doms[d].inp_deadline_ns, __ATOMIC_ACQUIRE);
    if (capstone_inp_try_pop(&ev)) {
        doms[d].inp_restarted = 0;
        __atomic_store_n(&doms[d].inp_deadline_ns, 0ull, __ATOMIC_RELEASE);
        capstone_inp_clear_waiter(d);
        f[F_RAX] = dom_copy_to_user(d, out_va, &ev, sizeof ev) ? 0 : (u64)AOS_EFAULT;
        return 0;
    }
    if (now >= dl) {
        doms[d].inp_restarted = 0;
        __atomic_store_n(&doms[d].inp_deadline_ns, 0ull, __ATOMIC_RELEASE);
        capstone_inp_clear_waiter(d);
        f[F_RAX] = (u64)AOS_EIO;
        return 0;
    }
    u64 srf = 0;
    if (capstone_inp_arm_wait(d, &ev, &srf)) {
        doms[d].inp_restarted = 0;
        __atomic_store_n(&doms[d].inp_deadline_ns, 0ull, __ATOMIC_RELEASE);
        f[F_RAX] = dom_copy_to_user(d, out_va, &ev, sizeof ev) ? 0 : (u64)AOS_EFAULT;
        return 0;
    }
    if (dom_is_live_slot(d)) {
        doms[d].inp_restarted = 1;
        f[F_RIP] -= 2;
    }
    resched_locked(f, c);
    spin_unlock_irqrestore(&sched_lock, srf);
    stop_if_idle_now(c);
    return 1;
}

int capstone_syscall_dispatch(unsigned d, unsigned c, u64 *f) {
    u64 entry_gen = doms[d].dom_gen;
    __atomic_add_fetch(&doms[d].active_syscalls, 1, __ATOMIC_SEQ_CST);
    u32 st0 = __atomic_load_n((const u32 *)(st + ST_DOM(d) + D_STATE), __ATOMIC_SEQ_CST);
    if (st0 != DS_RUNNING || doms[d].dom_gen != entry_gen) {
        __atomic_sub_fetch(&doms[d].active_syscalls, 1, __ATOMIC_SEQ_CST);
        u64 srf = spin_lock_irqsave(&sched_lock);
        resched_locked(f, c);
        spin_unlock_irqrestore(&sched_lock, srf);
        ++percpu[c].sysret_slow;
        return 0;
    }

    u64 nr = f[F_RAX];
    int sw = 0;
    switch (nr) {
    case SYS_YIELD: {
        f[F_RAX] = 0;
        u64 srf = spin_lock_irqsave(&sched_lock);
        resched_locked(f, c);
        spin_unlock_irqrestore(&sched_lock, srf);
        sw = 1;
        break;
    }
    case SYS_EXIT: {
        u64 srf = spin_lock_irqsave(&sched_lock);
        cut1_end_locked(d, END_EXIT, (int)f[F_RDI]);
        resched_locked(f, c);
        spin_unlock_irqrestore(&sched_lock, srf);
        sw = 1;
        break;
    }
    case SYS_IPC_SEND_MOVE:
#ifdef CAPSTONE_W1_TESTS
        /* AlienFS cut model: kill only Files between a completed block write and its flush submission. */
        if (g_test_files_cut_flush && doms[d].dom_id == DOM_FILES && f[F_RDI] == CAP_EP_BLK_DRV &&
            (u16)(f[F_RSI] & 0xffffu) == OP_BLK_FLUSH && --g_test_files_cut_flush == 0) {
            /* Volatile/durable sector model: only the masked 512 B sectors of the unflushed block survive the cut. */
            if (g_test_files_cut_mask)
                __asm__ volatile("outw %0, %1" ::"a"((u16)g_test_files_cut_mask), "d"((u16)0x5f0));
            g_test_files_cut_mask = 0;
            u64 srf = spin_lock_irqsave(&sched_lock);
            cut1_end_locked(d, END_FAULT, -1);
            resched_locked(f, c);
            spin_unlock_irqrestore(&sched_lock, srf);
            sw = 1;
            break;
        }
        if (g_test_files_fail_flush && doms[d].dom_id == DOM_FILES && f[F_RDI] == CAP_EP_BLK_DRV &&
            (u16)(f[F_RSI] & 0xffffu) == OP_BLK_FLUSH && --g_test_files_fail_flush == 0) {
            f[F_RAX] = (u64)AOS_EIO;
            break;
        }
        if (g_test_afs_picker_bump && doms[d].dom_id == DOM_DISPLAY && f[F_RDI] == CAP_EP_FILES &&
            (u16)(f[F_RSI] & 0xffffu) == OP_FS_PICKER_LIST && f[F_RDX]) {
            /* Live Display walker: a Space-2 dependency change between pages (the epoch moves to the next even value
             * once, at the first continuation page) must discard the partial view and restart the walk. */
            u8 pq[24];
            g_test_afs_picker_reqs++;
            if (dom_copy_from_user(d, pq, f[F_RDX] + 72, sizeof pq) && g64(pq, 8) != 0 && g_test_afs_picker_bump == 1) {
                u64 prf = spin_lock_irqsave(&permit_lock);
                g_space_epoch[2] += 2;
                spin_unlock_irqrestore(&permit_lock, prf);
                g_test_afs_picker_bump = 2;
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
        i64 oid = cap_obj_permit(d, f[F_RDI], AOS_R_KILL);
        if (oid < OBJ_DOM(0) || oid >= OBJ_DOM(ST_ND)) {
            f[F_RAX] = (u64)AOS_EPERM;
            break;
        }
        unsigned t = (unsigned)(oid - OBJ_DOM(0));
        u64 srf = spin_lock_irqsave(&sched_lock);
        if (!dom_is_live_slot(t)) {
            spin_unlock_irqrestore(&sched_lock, srf);
            f[F_RAX] = (u64)AOS_ESTALE;
            break;
        }
        cut1_end_locked(t, END_KILLED, -1);
        if (t == d) {
            resched_locked(f, c);
            spin_unlock_irqrestore(&sched_lock, srf);
            sw = 1;
        } else {
            for (unsigned k = 0; k < ncpu; ++k)
                if ((i64)g64(st, ST_CPU(k) + P_CUR) == (i64)t) kick_cpu(k);
            spin_unlock_irqrestore(&sched_lock, srf);
            f[F_RAX] = 0;
        }
        break;
    }
    case SYS_CAP_INSPECT: {
        u64 slot = f[F_RDI];
        u64 prf = spin_lock_irqsave(&permit_lock);
        i64 r = AOS_EPERM;
        if (slot < CAP_SLOTS && cap_check(caps_of(d), CAPS_DOM, objs, OBJS_LEN, (i64)slot, 0) == 1) {
            r = (i64)((g64(caps_of(d), slot * 32) << 32) | g32(caps_of(d), slot * 32 + 16));
        }
        spin_unlock_irqrestore(&permit_lock, prf);
        f[F_RAX] = (u64)r;
        break;
    }
    case SYS_IRQ_REGISTER:
    case SYS_IRQ_ACK: {
        i64 oid = cap_obj_permit(d, f[F_RDI], AOS_R_USE);
        if (oid == OBJ_IRQ_BLK) f[F_RAX] = (u64)capstone_blk_irq_gate(0, d, doms[d].dom_gen, nr == SYS_IRQ_ACK);
        else if (oid == OBJ_IRQ_NET) f[F_RAX] = (u64)capstone_net_irq_gate(d, doms[d].dom_gen, nr == SYS_IRQ_ACK);
        else f[F_RAX] = (u64)AOS_EPERM;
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
        if ((doms[d].dom_id != DOM_INIT && doms[d].dom_id != DOM_FILES) ||
            cap_obj_permit(d, CAP_KEYSTORE, AOS_R_USE) != OBJ_KEYSTORE) {
            f[F_RAX] = (u64)AOS_EPERM;
            f[F_RDX] = BOOT_ERR_CLEAN;
            break;
        }
        if (doms[d].dom_id == DOM_FILES) {
            i64 ksg = afs_keystore_gate(d, f[F_RSI]);
            if (ksg != 0) {
                f[F_RAX] = (u64)ksg;
                f[F_RDX] = BOOT_ERR_CLEAN;
                break;
            }
        }
#ifdef CAPSTONE_W1_TESTS
        if (g_test_v21_ks_cut_op != 0u && doms[d].dom_id == DOM_FILES && f[F_RSI] == (u64)g_test_v21_ks_cut_op) {
            g_test_v21_ks_cut_op = 0u;
            u64 srf = spin_lock_irqsave(&sched_lock);
            cut1_end_locked(d, END_FAULT, -1);
            resched_locked(f, c);
            spin_unlock_irqrestore(&sched_lock, srf);
            sw = 1;
            break;
        }
        if (g_test_v21_ks_fail_op != 0u && doms[d].dom_id == DOM_FILES && f[F_RSI] == (u64)g_test_v21_ks_fail_op) {
            g_test_v21_ks_fail_op = 0u;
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

/* ---- Boot Stage 1: full verified boot from AOSC -> AOSSLOT1 -> Ed25519 -> AOSU1 -> AOSB1 -> vdev_reset -> init ---- */
_Noreturn void capstone_boot_stage1(void) {
    g_b1_boot_ns = clock_ns();
#ifdef CAPSTONE_W1_TESTS
    capstone_read_reg_tag();
#endif
    /* 1. Verify G_BOOT_INFO & G_FLOOR_MMIO. */
    const struct boot_info_cap *bi = (const struct boot_info_cap *)(uintptr_t)G_BOOT_INFO;
    static const u8 bi_magic[8] = {'A', 'O', 'S', 'B', 'I', '1', 0, 0};
    if (!mem_eq(bi->magic, bi_magic, 8) || bi->version != 1 || !(bi->flags & G_BOOT_INFO_FLAG_CAPSTONE))
        boot_err("ERR_CORRUPT", "boot_info");
#if defined(CAPSTONE_V21_REQUIRE_TPM) && CAPSTONE_V21_REQUIRE_TPM
    if (!(bi->flags & G_BOOT_INFO_FLAG_TPM)) boot_err("ERR_TPM_FAULT", "tpm_required");
#endif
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
    const u8 *aosc = 0;
    if (v0 == 0 && v1 == 0) {
        u64 s0 = g64(cap_aosc_buf, 8), s1 = g64(cap_aosc_buf + 4096, 8);
        if (s0 == s1 && !mem_eq(cap_aosc_buf, cap_aosc_buf + 4096, 128)) boot_err("ERR_CORRUPT", "aosc_conflict");
        aosc = s1 > s0 ? (cap_aosc_buf + 4096) : cap_aosc_buf;
    } else if (v0 == 0) aosc = cap_aosc_buf;
    else if (v1 == 0) aosc = cap_aosc_buf + 4096;
    else boot_err("ERR_CORRUPT", "aosc_invalid");
    i64 active_slot = cap_aosc_check(aosc, 128);
    if (active_slot < 0) boot_err("ERR_CORRUPT", "aosc_not_bootable");
    if (active_slot != 0) boot_err("ERR_CORRUPT", "aosc_slot_b_unsupported");
    u8 aosc_release_a[32];
    memcpy(aosc_release_a, aosc + 32, 32);

    /* 3. Incremental pre-authentication AOSSLOT1 check: read ONLY sector 16 (512 B) FIRST! */
    u8 sec0[512];
    if (blk_kernel_read_timeout(CAP_SLOT_A_SECTOR, 512, 500) != 0) boot_err("ERR_DEV_FAULT", "slot_hdr_read");
    memcpy(sec0, pa_ptr(G_DMA_STAGE), 512);
    u32 n1 = g32(sec0, 8);
    u8 frame20[20];
    memcpy(frame20, sec0, 8);
    p32(frame20, 8, n1);
    p32(frame20, 12, 0);
    p32(frame20, 16, 0);
    if (cap_aosslot1_frame_check(frame20, 20, (i64)CAP_SLOT_A_CAP) < 0 || n1 == 0 || n1 > 65536)
        boot_err("ERR_CORRUPT", "slot_frame");

    /* Reuse sec0[12..512) and coalesce remainder of AOSU1_wire + u32(n2) + typical 1-sig SigBlock + u32(n3)
     * into ONE bounded non-DMA read strictly within [0, CAP_SLOT_A_CAP) (only after n1 passed frame check!). */
    u64 want1 = (u64)n1 + 4ull;
    u64 from_sec0 = want1 < 500ull ? want1 : 500ull;
    memcpy(cap_aosu1_buf, sec0 + 12, from_sec0);
    u64 rem1 = want1 - from_sec0;
    u64 sig_pref = 0;
    if (rem1 > 0) {
        u64 rd_off = 12ull + from_sec0;
        u64 slot_rem = CAP_SLOT_A_CAP - rd_off;
        u64 fetch_len = rem1 + 3410ull; /* 1-entry SigBlock (3406 B) + u32(n3) (4 B) */
        if (fetch_len > slot_rem) fetch_len = slot_rem;
        if (fetch_len > sizeof cap_verify_buf) fetch_len = sizeof cap_verify_buf;
        if (fetch_len < rem1 || !blk_read_slot_bytes(rd_off, fetch_len, cap_verify_buf))
            boot_err("ERR_CORRUPT", "aosu1_read");
        memcpy(cap_aosu1_buf + from_sec0, cap_verify_buf, rem1);
        sig_pref = fetch_len - rem1;
    } else {
        sig_pref = 500ull - from_sec0;
        if (sig_pref > 0) memcpy(cap_verify_buf, sec0 + 12 + from_sec0, sig_pref);
    }
    u32 n2 = g32(cap_aosu1_buf, n1);
    p32(frame20, 12, n2);
    if (cap_aosslot1_frame_check(frame20, 20, (i64)CAP_SLOT_A_CAP) < 0 || n2 == 0 || n2 > 54481)
        boot_err("ERR_CORRUPT", "slot_frame");

    /* Copy prefetched SigBlock + u32(n3) bytes from non-DMA buffer and read any tail if multi-sig. */
    u64 want_sig = (u64)n2 + 4ull;
    u64 from_pref = sig_pref < want_sig ? sig_pref : want_sig;
    if (from_pref > 0) memcpy(cap_sig_buf, cap_verify_buf + rem1, from_pref);
    if (want_sig > from_pref && !blk_read_slot_bytes(16ull + (u64)n1 + from_pref, want_sig - from_pref,
                                                     cap_sig_buf + from_pref))
        boot_err("ERR_CORRUPT", "sig_read");
    u32 n3 = g32(cap_sig_buf, n2);
    p32(frame20, 16, n3);
    i64 payload_base = cap_aosslot1_frame_check(frame20, 20, (i64)CAP_SLOT_A_CAP);
    if (payload_base < 0 || n3 != 0) boot_err("ERR_CORRUPT", "slot_frame");

    /* 4. Verify sha256(AOSU1_wire) == AOSC.release_a and canonical SigBlock + Ed25519 signature. */
    u8 aosu1_hash[32];
    if (cap_sha256(cap_aosu1_buf, (i64)n1, aosu1_hash, 32, cap_scratch, 512) != 0) boot_err("ERR_CORRUPT", "sha256");
    if (!mem_eq(aosu1_hash, aosc_release_a, 32)) boot_err("ERR_CORRUPT", "release_digest");

    u8 sig_cnt = cap_sig_buf[0];
    if (sig_cnt < 1 || sig_cnt > 16 || (u64)n2 != 1ull + 3405ull * (u64)sig_cnt)
        boot_err("ERR_CORRUPT", "sigblock_frame");
    for (unsigned i = 1; i < sig_cnt; ++i) {
        const u8 *prev = cap_sig_buf + 1 + (u64)(i - 1) * 3405ull;
        const u8 *cur = cap_sig_buf + 1 + (u64)i * 3405ull;
        if (!mem_lt(prev, cur, 32)) boot_err("ERR_CORRUPT", "sigblock_order");
    }

    u8 stmt[40];
    memcpy(stmt, "AOSTS1\0", 7);
    stmt[7] = 2u; /* BPK_KIND_RELEASE */
    memcpy(stmt + 8, aosu1_hash, 32);
    u64 sig_entries_5x[16 * 5];
    memset(sig_entries_5x, 0, sizeof sig_entries_5x);
    u64 n_valid = 0;
    int ed_fail = 0;
    int pq_fail = 0;
    u64 prev_ord = 0;
#if CAP_PQ_STAGE1_ACTIVE
    g_pq_verify_cycles = 0;
    g_pq_verify_count = 0;
    if ((((u64)(uintptr_t)cap_pq_scratch) & 4095ull) != 0ull ||
        (u64)(uintptr_t)cap_pq_scratch + sizeof cap_pq_scratch > G_POOL)
        boot_err("ERR_CORRUPT", "pq_scratch_bounds");
#endif
    for (unsigned i = 0; i < sig_cnt; ++i) {
        const u8 *ent = cap_sig_buf + 1 + (u64)i * 3405ull;
        u64 ord_id = 0;
        if (i > 0) {
            const u8 *prev = cap_sig_buf + 1 + (u64)(i - 1) * 3405ull;
            if (mem_lt(prev, ent, 32)) ord_id = prev_ord + 1ull;
            else if (mem_eq(prev, ent, 32)) ord_id = prev_ord;
            else ord_id = 0ull;
        }
        prev_ord = ord_id;
        int is_rel_key = mem_eq(ent, CAP_AOST1_KEY_ID, 32);
        int is_plat_key = mem_eq(ent, CAP_AOST1_PLAT_KEY_ID, 32);
        u64 is_known = (is_rel_key || is_plat_key) ? 1ull : 0ull;
        u64 is_rel = is_rel_key ? 1ull : 0ull;
        u64 ed_ok = 0ull;
        u64 pq_ok = 0ull;
        if (is_rel_key) {
            u8 pksig[96];
            memcpy(pksig, CAP_AOST1_ED_PK, 32);
            memcpy(pksig + 32, ent + 32, 64);
            ed_ok = (cap_ed25519_verify(pksig, 96, stmt, 40, cap_scratch, sizeof cap_scratch) == 1) ? 1ull : 0ull;
            cap_zero_bytes(pksig, sizeof pksig);
            if (!ed_ok) {
                ed_fail = 1;
            }
#if CAP_PQ_STAGE1_ACTIVE
            else {
                p32(cap_pq_msg_and_sig, 0, 40u);
                memcpy(cap_pq_msg_and_sig + 4, stmt, 40);
                memcpy(cap_pq_msg_and_sig + 44, ent + 96, 3309);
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
        sig_entries_5x[(u64)i * 5ull + 0ull] = ord_id;
        sig_entries_5x[(u64)i * 5ull + 1ull] = is_known;
        sig_entries_5x[(u64)i * 5ull + 2ull] = is_rel;
        sig_entries_5x[(u64)i * 5ull + 3ull] = ed_ok;
        sig_entries_5x[(u64)i * 5ull + 4ull] = pq_ok;
        if (is_known && is_rel && ed_ok && (CAP_PQ_STAGE1_ACTIVE ? pq_ok : 1ull)) ++n_valid;
    }
    if (kkeystore_stage1_verify_sigs(1, (u64)sig_cnt, (u64)CAP_THR_RELEASE,
                                     sig_entries_5x, CAP_PQ_STAGE1_ACTIVE) != 1) {
        if (ed_fail) boot_err("ERR_SIG", "ed25519");
        if (pq_fail) boot_err("ERR_PQ_SIG", "mldsa65");
        boot_err("ERR_SIG", "threshold");
    }
    (void)cap_rdtsc_ser;

    /* 5. Parse & validate signed AOSU1_wire + Root 3 cap_ba_release_admit + kernel_cid + 6 policy digests. */
    if (n1 < 389 || mem_eq(cap_aosu1_buf, (const u8 *)"AOSU1\0", 6) == 0 || rd_u16(cap_aosu1_buf, 6) != 1)
        boot_err("ERR_CORRUPT", "aosu1_hdr");
    u8 rel_kind = cap_aosu1_buf[8];
    u8 rel_tier = cap_aosu1_buf[9];
    u32 rel_epoch = g32(cap_aosu1_buf, 10);
    u32 rel_class = g32(cap_aosu1_buf, 14);
    u32 rel_svn = g32(cap_aosu1_buf, 26);
    u32 rel_min_s1 = g32(cap_aosu1_buf, 30);
    const u8 *kernel_cid = cap_aosu1_buf + 51;
    u64 kernel_sz = g64(cap_aosu1_buf, 83);
    const u8 *init_cid = cap_aosu1_buf + 91;
    u64 init_sz = g64(cap_aosu1_buf, 123);
    const u8 *d_aosp1 = cap_aosu1_buf + 131;
    const u8 *d_aosbs1 = cap_aosu1_buf + 163;
    const u8 *d_aosn1 = cap_aosu1_buf + 195;
    const u8 *d_aosi1 = cap_aosu1_buf + 227;
    const u8 *d_aosd1 = cap_aosu1_buf + 259;
    const u8 *d_aosh1 = cap_aosu1_buf + 291;
    const u8 *d_tpkg = cap_aosu1_buf + 323;
    const u8 *d_nrec = cap_aosu1_buf + 355;

    if (!is_zero32(d_tpkg) || !is_zero32(d_nrec)) boot_err("ERR_CORRUPT", "non_rotation");

    if (bi->flags & G_BOOT_INFO_FLAG_TPM) {
#ifdef CAPSTONE_W1_TESTS
        if (bi->test_mode == 2106ull) boot_err("ERR_PQ_SIG", "inject_pq_reject");
#endif
        const char *tpm_err = "ERR_TPM_FAULT", *tpm_reason = "tpm_init";
        if (ktpm_stage1_init(aosu1_hash, rel_svn, (u8)CAP_PQ_STAGE1_ACTIVE,
                             &tpm_err, &tpm_reason) != 0)
            boot_err(tpm_err, tpm_reason);
        g_floor_svn = g_tpm_effective_svn;
        kkeystore_init_root(rel_svn);
#ifdef CAPSTONE_W1_TESTS
        if (bi->test_mode == 203ull || bi->test_mode == 204ull || bi->test_mode == 205ull)
            ktpm_run_w1_test(bi->test_mode, aosu1_hash, rel_svn);
        if (bi->test_mode >= 2100ull && bi->test_mode <= 2105ull)
            kkeystore_run_v21_test(bi->test_mode - 2000ull, rel_svn);
        if (capstone_reg_is("v21_reg_gen1"))
            kkeystore_run_v21_genesis_crash_setup(rel_svn);
        if (capstone_reg_is("v21_reg_gen1_sb"))
            kkeystore_run_v21_gen1_sb_crash_setup(rel_svn);
        if (capstone_reg_is("v21_reg_h2h4"))
            kkeystore_run_v21_test(106ull, rel_svn);
#endif
    }
    if (rel_svn < g_floor_svn) {
        print("CAPSTONE_STAGE1_ROLLBACK");
        kv("svn", rel_svn);
        kv("floor", g_floor_svn);
        print("\n");
        boot_err("ERR_ROLLBACK", "svn_below_floor");
    }
    u64 ba_args[18] = {
        n_valid, CAP_THR_RELEASE, 0, 0, 0,
        rel_kind, 1, rel_epoch, CAP_TRUST_EPOCH,
        rel_svn, g_floor_svn, 4294967295ull,
        rel_class, CAP_DEVICE_CLASS, rel_tier, CAP_TIER,
        rel_min_s1, 1
    };
    if (cap_ba_release_admit(ba_args, sizeof ba_args) != 1) boot_err("ERR_CORRUPT", "release_admit");
    if (!mem_eq(kernel_cid, bi->kernel_sha256, 32)) boot_err("ERR_CORRUPT", "kernel_cid");
    if (!mem_eq(d_aosp1, CAP_DIGEST_AOSP1, 32) || !mem_eq(d_aosbs1, CAP_DIGEST_AOSBS1, 32) ||
        !mem_eq(d_aosd1, CAP_DIGEST_AOSD1, 32) || !mem_eq(d_aosh1, CAP_DIGEST_AOSH1, 32))
        boot_err("ERR_CORRUPT", "policy_digest");
    afs_boot_verify_policy(d_aosp1, d_aosbs1);
    if (mem_eq(d_aosi1, CAP_DIGEST_AOSI1, 32) && mem_eq(d_aosn1, CAP_DIGEST_AOSN1, 32)) {
        g_multi_caller = 0;
        g_wave2_mode = 1;
        g_wave3_mode = 1;
        g_neg_probe_mode = 0;
    } else if (mem_eq(d_aosi1, CAP_DIGEST_AOSI1_NEG, 32) && mem_eq(d_aosn1, CAP_DIGEST_AOSN1_NEG, 32)) {
        g_multi_caller = 0;
        g_wave2_mode = 1;
        g_wave3_mode = 1;
        g_neg_probe_mode = 1;
    } else if (mem_eq(d_aosn1, CAP_DIGEST_AOSN1, 32)) {
        g_wave3_mode = 0;
        g_neg_probe_mode = 0;
        if (mem_eq(d_aosi1, CAP_DIGEST_AOSI1_W1, 32)) {
            g_multi_caller = 0;
            g_wave2_mode = 0;
        } else if (mem_eq(d_aosi1, CAP_DIGEST_AOSI1_MC, 32)) {
            g_multi_caller = 1;
            g_wave2_mode = 0;
        } else if (mem_eq(d_aosi1, CAP_DIGEST_AOSI1_W2, 32)) {
            g_multi_caller = 0;
            g_wave2_mode = 1;
        } else {
            boot_err("ERR_CORRUPT", "policy_digest_aosi1");
        }
    } else {
        boot_err("ERR_CORRUPT", "policy_digest");
    }

    u64 region_len = CAP_SLOT_A_CAP - (u64)payload_base;
    if (kernel_sz == 0 || init_sz == 0 || init_sz > CAP_MAX_ELF_BYTES || kernel_sz > region_len ||
        init_sz > region_len - kernel_sz)
        boot_err("ERR_CORRUPT", "payload_bounds");

    /* 6 & 7. Pre-validate SysBundleRefs & tail in non-DMA AOSU1_wire, then coalesce init + all bundles into
     * ONE bounded non-DMA transfer when total payload fits in cap_verify_buf (zero DMA verification). */
    u16 app_cnt = rd_u16(cap_aosu1_buf, 387);
    u64 pre_ap = 389;
    u64 pre_expect_off = kernel_sz + init_sz;
    for (u16 i = 0; i < app_cnt; ++i) {
        if (pre_ap + 2 > n1) boot_err("ERR_CORRUPT", "app_row");
        u16 slen = rd_u16(cap_aosu1_buf, pre_ap);
        pre_ap += 2;
        if (slen == 0 || slen > 96 || pre_ap + slen + 48 > n1) boot_err("ERR_CORRUPT", "app_row");
        pre_ap += slen;
        u64 boff = g64(cap_aosu1_buf, pre_ap + 32);
        u64 blen = g64(cap_aosu1_buf, pre_ap + 40);
        pre_ap += 48;
        if (boff != pre_expect_off || blen < 4 || boff > region_len || blen > region_len - boff)
            boot_err("ERR_CORRUPT", "bundle_bounds");
        if (blen > sizeof cap_verify_buf) boot_err("ERR_CORRUPT", "bundle_too_big");
        pre_expect_off += blen;
    }
    if (pre_ap + 2 > n1) boot_err("ERR_CORRUPT", "aosu1_tail");
    u16 pre_vlen = rd_u16(cap_aosu1_buf, pre_ap);
    if (pre_ap + 2 + pre_vlen != n1) boot_err("ERR_CORRUPT", "aosu1_trailing");

    u64 total_payload = pre_expect_off - kernel_sz;
    int batched = (total_payload <= sizeof cap_verify_buf);
    if (batched) {
        if (!blk_read_slot_bytes((u64)payload_base + kernel_sz, total_payload, cap_verify_buf))
            boot_err("ERR_CORRUPT", "init_read");
    }

    /* 6. Verify init ELF over non-DMA copy (AOSB1 Merkle + ELF budget) and store snapshot. */
    if (!batched && !blk_read_slot_bytes((u64)payload_base + kernel_sz, init_sz, cap_verify_buf))
        boot_err("ERR_CORRUPT", "init_read");
    u8 got_cid[32];
    if (!aosb1_merkle_cid(cap_verify_buf, init_sz, got_cid) || !mem_eq(got_cid, init_cid, 32))
        boot_err("ERR_CORRUPT", "init_cid");
    if (!elf_verify_budget(cap_verify_buf, init_sz)) boot_err("ERR_CORRUPT", "init_elf");
    if (!store_snapshot(DOM_INIT, cap_verify_buf, init_sz)) boot_err("ERR_LIMIT", "init_snap");

    /* 7. Verify every bundle AOSA1 + AOSB1 Merkle + ELF budget from non-DMA copy, store snapshots. */
    u64 ap = 389;
    u64 expect_off = kernel_sz + init_sz;
    u64 seen_dom_mask = 0;
    for (u16 i = 0; i < app_cnt; ++i) {
        u16 slen = rd_u16(cap_aosu1_buf, ap);
        ap += 2;
        const u8 *aid = cap_aosu1_buf + ap;
        ap += slen;
        const u8 *aosa1_dig = cap_aosu1_buf + ap;
        u64 boff = g64(cap_aosu1_buf, ap + 32);
        u64 blen = g64(cap_aosu1_buf, ap + 40);
        ap += 48;
        expect_off += blen;

        const u8 *bbuf = cap_verify_buf;
        if (batched) {
            bbuf = cap_verify_buf + (boff - kernel_sz);
        } else {
            if (!blk_read_slot_bytes((u64)payload_base + boff, blen, cap_verify_buf))
                boot_err("ERR_CORRUPT", "bundle_read");
        }
        u32 aosa1_len = g32(bbuf, 0);
        if (aosa1_len == 0 || aosa1_len > 4096 || 4ull + aosa1_len > blen) boot_err("ERR_CORRUPT", "aosa1_bounds");
        const u8 *aosa1_wire = bbuf + 4;
        u8 aosa1_hash[32];
        if (cap_sha256(aosa1_wire, (i64)aosa1_len, aosa1_hash, 32, cap_scratch, 512) != 0 ||
            !mem_eq(aosa1_hash, aosa1_dig, 32))
            boot_err("ERR_CORRUPT", "aosa1_digest");

        u8 parsed_aid[96], ent_cid[32];
        u64 parsed_aid_len = 0, ent_sz = 0;
        if (!parse_aosa1_entry(aosa1_wire, aosa1_len, parsed_aid, &parsed_aid_len, ent_cid, &ent_sz))
            boot_err("ERR_CORRUPT", "aosa1_parse");
        if (parsed_aid_len != slen || !mem_eq(parsed_aid, aid, slen)) boot_err("ERR_CORRUPT", "aosa1_appid");
        if (4ull + (u64)aosa1_len + ent_sz != blen) boot_err("ERR_CORRUPT", "bundle_size");
        const struct cap_svc_desc *sd = find_svc_by_app_id(aid, slen);
        if (!sd || sd->dom_id >= 64 || (seen_dom_mask & (1ull << sd->dom_id)))
            boot_err("ERR_CORRUPT", sd ? "dup_dom_id" : "unknown_app_id");
        seen_dom_mask |= 1ull << sd->dom_id;

        const u8 *ent_elf = bbuf + 4 + aosa1_len;
        if (!aosb1_merkle_cid(ent_elf, ent_sz, got_cid) || !mem_eq(got_cid, ent_cid, 32))
            boot_err("ERR_CORRUPT", "bundle_merkle");
        if (!elf_verify_budget(ent_elf, ent_sz)) boot_err("ERR_CORRUPT", "bundle_elf");
        if (!store_snapshot(sd->dom_id, ent_elf, ent_sz)) boot_err("ERR_LIMIT", "bundle_snap");
    }
    (void)expect_off;

    /* 8. Clean VirtIO-Blk handoff: preload Region-3 A/B slots in TPM mode BEFORE resetting device! */
    if (bi->flags & G_BOOT_INFO_FLAG_TPM) kkeystore_stage1_preload_r3();
    if (capstone_blk_reset_sync(500) != 0) boot_err("ERR_DEV_TIMEOUT", "vdev_reset");

    g_aosu1_svn = rel_svn;
    if (obj_init(objs, OBJS_LEN, OBJ_NETBROKER, 255, OBJ_KIND_NETBROKER) != 0) panic("netbroker obj");
    if (obj_init(objs, OBJS_LEN, OBJ_CONSENT, 255, OBJ_CONSENT) != 0) panic("consent obj");
    if (obj_init(objs, OBJS_LEN, OBJ_GPU, 255, OBJ_GPU) != 0) panic("gpu obj");
    if (obj_init(objs, OBJS_LEN, OBJ_INP, 255, OBJ_INP) != 0) panic("inp obj");
    if (obj_init(objs, OBJS_LEN, OBJ_FLOOR, 255, OBJ_FLOOR) != 0) panic("floor obj");
    if (obj_init(objs, OBJS_LEN, OBJ_KEYSTORE, 255, OBJ_KEYSTORE) != 0) panic("keystore obj");
    memset(g_cap32_tbl, 0, sizeof g_cap32_tbl);
    memset(g_consent_bind, 0, sizeof g_consent_bind);
    memset(g_consent_tickets, 0, sizeof g_consent_tickets);
    g_live_egress_epoch = 1;
    g_ev_m_gen = 1;
    g_space_epoch[1] = g_space_epoch[2] = g_space_epoch[3] = 2;
    if (g_wave2_mode) {
        if (!capstone_gpu_boot_init()) boot_err("ERR_DEV_FAULT", "gpu_init");
        capstone_inp_boot_init();
    }
    if (g_wave3_mode) {
        netbroker_boot_init();
    }

    print("CAPSTONE_STAGE1_OK svn=");
    num(g_aosu1_svn);
    kv("floor", g_floor_svn);
    kv("apps", app_cnt);
    kv("multi", (u64)g_multi_caller);
    print("\n");
#if CAP_PQ_STAGE1_ACTIVE
    print("CAP_PQ1_VERIFIED cyc=");
    num(g_pq_verify_cycles);
    kv("sigs", g_pq_verify_count);
    kv("pcr13_pq", (bi->flags & G_BOOT_INFO_FLAG_TPM) ? 1ull : 0ull);
    print("\n");
#endif

#ifdef CAPSTONE_W1_TESTS
    if (bi->test_mode == 154 || bi->test_mode == 161 || bi->test_mode == 162 ||
        (bi->test_mode >= 177 && bi->test_mode <= 179) || bi->test_mode == 184 || bi->test_mode == 191 ||
        bi->test_mode == 192 || bi->test_mode == 2107)
        capstone_run_w3_test(bi->test_mode);
    if (bi->test_mode == 134 || (bi->test_mode >= 141 && bi->test_mode <= 153))
        capstone_run_w2_test(bi->test_mode);
    if (bi->test_mode == 207) g_test_afs_picker_bump = 1; /* live Display walker: the normal boot runs below */
    if ((bi->test_mode >= 193 && bi->test_mode <= 200) || (bi->test_mode >= 208 && bi->test_mode <= 212))
        capstone_run_afs_test(bi->test_mode);
    if (bi->test_mode >= 132 && bi->test_mode <= 183) capstone_run_w1_test(bi->test_mode);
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
    int v21_m1m2_mode = ((bi->flags & G_BOOT_INFO_FLAG_TPM) != 0 && capstone_reg_is("v21_reg_m1m2"));
    int v21_m1_drain_mode = ((bi->flags & G_BOOT_INFO_FLAG_TPM) != 0 && capstone_reg_is("v21_reg_m1_drain"));
    int v21_m2_blk_mode = ((bi->flags & G_BOOT_INFO_FLAG_TPM) != 0 && capstone_reg_is("v21_reg_m2_blk"));
    int v21_m1_killed = 0, v21_m1_respawned = 0;
    u64 v21_m1_gen1 = 0;
    int v21_drain_killed = 0, v21_drain_saw_defer = 0, v21_drain_respawned = 0;
    u64 v21_drain_fgen1 = 0, v21_drain_bgen1 = 0;
    int v21_m2_init_tested = 0, v21_m2_init_ok = 0;
#endif
    u64 t0 = rdtsc(), max_run = 30000ull * tsc_khz;
    __asm__ volatile("cli" ::: "memory");
    /* Latch an immediate VEC_KICK on CPU 0 (delivered at the first sti;hlt) so DOM_INIT starts without a 1 ms wait. */
    (void)ipi_send(LAPIC, LAPIC_LEN, 0, 0x4000 | VEC_KICK);
    while (!__atomic_load_n(&g_init_done, __ATOMIC_ACQUIRE)) {
        while (capstone_reaper_step() || (g_wave3_mode && netbroker_step())) {
        }
#ifdef CAPSTONE_W1_TESTS
        if (v21_m1m2_mode) {
            int fs = find_live_slot_by_dom_id(DOM_FILES);
            if (!v21_m1_killed && fs >= 0 &&
                __atomic_load_n(&g_v21_init_saw_files_ready, __ATOMIC_ACQUIRE) != 0 &&
                __atomic_load_n(&doms[(unsigned)fs].svc_ready, __ATOMIC_ACQUIRE) > 0) {
                v21_m1_gen1 = doms[(unsigned)fs].dom_gen;
                v21_m1_killed = 1;
                u64 srf = spin_lock_irqsave(&sched_lock);
                cut1_end_locked((unsigned)fs, END_FAULT, -1);
                spin_unlock_irqrestore(&sched_lock, srf);
            } else if (v21_m1_killed && !v21_m1_respawned && fs >= 0 &&
                       doms[(unsigned)fs].dom_gen > v21_m1_gen1 &&
                       __atomic_load_n(&doms[(unsigned)fs].svc_ready, __ATOMIC_ACQUIRE) > 0) {
                v21_m1_respawned = 1;
            }
        }
        if (v21_m1_drain_mode) {
            int fs = find_live_slot_by_dom_id(DOM_FILES);
            int bs = find_live_slot_by_dom_id(DOM_BLK_DRV);
            if (!v21_drain_killed && fs >= 0 && bs >= 0 &&
                __atomic_load_n(&g_v21_init_saw_files_ready, __ATOMIC_ACQUIRE) != 0 &&
                __atomic_load_n(&doms[(unsigned)fs].svc_ready, __ATOMIC_ACQUIRE) > 0 &&
                __atomic_load_n(&g_blk_inflight_r3_write, __ATOMIC_ACQUIRE) != 0) {
                v21_drain_fgen1 = doms[(unsigned)fs].dom_gen;
                v21_drain_bgen1 = doms[(unsigned)bs].dom_gen;
                v21_drain_killed = 1;
                u64 srf = spin_lock_irqsave(&sched_lock);
                cut1_end_locked((unsigned)fs, END_FAULT, -1);
                spin_unlock_irqrestore(&sched_lock, srf);
                /* Process files Cut-2 while blk_drv holds a live VirtIO-Blk DMA write in flight! */
                (void)capstone_reaper_step();
                if (__atomic_load_n(&g_deferred_files_slot, __ATOMIC_ACQUIRE) == fs &&
                    kkeystore_r3_inflight_count() == 1u) {
                    v21_drain_saw_defer = 1;
                }
            } else if (v21_drain_killed && !v21_drain_respawned && fs >= 0 &&
                       doms[(unsigned)fs].dom_gen > v21_drain_fgen1 &&
                       __atomic_load_n(&doms[(unsigned)fs].svc_ready, __ATOMIC_ACQUIRE) > 0) {
                v21_drain_respawned = 1;
            }
        }
        if (v21_m2_blk_mode && !v21_m2_init_tested) {
            int bs = find_live_slot_by_dom_id(DOM_BLK_DRV);
            if (bs >= 0 && __atomic_load_n(&g_blk_inflight_r3_write, __ATOMIC_ACQUIRE) != 0) {
                v21_m2_init_tested = 1;
                u64 fake_f[24];
                memset(fake_f, 0, sizeof fake_f);
                fake_f[F_RDI] = CAP_BLK;
                fake_f[F_RSI] = BLK_OP_INIT;
                i64 irc = sys_blk_io_cap((unsigned)bs, fake_f);
                if (irc == AOS_EIO &&
                    __atomic_load_n(&g_blk_inflight_r3_write, __ATOMIC_ACQUIRE) != 0 &&
                    kkeystore_r3_inflight_count() == 1u) {
                    v21_m2_init_ok = 1;
                }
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
    if (v21_m1m2_mode) {
        /* Drain init's own Cut-2 retirement before Phase 3 so g_reaper_q is empty! */
        while (capstone_reaper_step()) {
        }
        /* Neon H4: because DOM_FILES faulted mid-boot, g_health_state == HEALTH_INVALIDATED,
         * so init's KS_OP_COUNTER_ADVANCE MUST fail (exit code 6) with g_tpm_effective_svn == 0! */
        int h4_ok = (g_init_exit_code == 6 && g_tpm_effective_svn == 0ULL);
        int m2_nonq_ok = 0;
        int m2_ok = 0;
        int fs2 = find_live_slot_by_dom_id(DOM_FILES);
        int bs2 = find_live_slot_by_dom_id(DOM_BLK_DRV);
        if (v21_m1_killed && fs2 >= 0 && doms[(unsigned)fs2].dom_gen > v21_m1_gen1 &&
            __atomic_load_n(&doms[(unsigned)fs2].svc_ready, __ATOMIC_ACQUIRE) > 0) {
            v21_m1_respawned = 1;
        }
        if (h4_ok && v21_m1_respawned && fs2 >= 0 && bs2 >= 0) {
            /* Opus M-2 + M-3 live KVM regression: open an AOSK reservation on fs2, simulate a stuck
             * syscall (active_syscalls = 1) so Cut-2 hits !quiesced, then release active_syscalls = 0
             * and verify deferred reap completes AOSK abort (outside lifecycle_lock!) & allows respawn! */
            u64 fgen2 = doms[(unsigned)fs2].dom_gen;
            u64 fcap2 = kkeystore_test_mint_files_cap(fgen2);
            u8 res_b[24];
            memset(res_b, 0, sizeof res_b);
            p64(res_b, 0, kkeystore_test_cur_gen() + 1ULL);
            *(u32 *)(res_b + 8) = 1u;
            u64 rdx_r = 0;
            i64 r_rc = (fcap2 != 0ULL) ? kkeystore_syscall(ST_ND, DOM_FILES, fgen2, fcap2, KS_OP_AOSK_RESERVE,
                                                           0, 0, (u64)res_b, 24u, &rdx_r)
                                       : -1;
            if (r_rc == 0 && kkeystore_test_tx_token() != 0ULL) {
                __atomic_add_fetch(&doms[(unsigned)fs2].active_syscalls, 1u, __ATOMIC_SEQ_CST);
                u64 srf = spin_lock_irqsave(&sched_lock);
                cut1_end_locked((unsigned)fs2, END_FAULT, -1);
                spin_unlock_irqrestore(&sched_lock, srf);
                (void)capstone_reaper_step(); /* hits 500 ms !quiesced branch */
                int nq_deferred = (doms[(unsigned)fs2].quarantined == 1 &&
                                   __atomic_load_n(&g_deferred_files_slot, __ATOMIC_ACQUIRE) == fs2 &&
                                   kkeystore_test_reap_pending() == fgen2);
                __atomic_sub_fetch(&doms[(unsigned)fs2].active_syscalls, 1u, __ATOMIC_SEQ_CST);
                while (capstone_reaper_step()) {
                }
                int nq_aborted = (__atomic_load_n(&g_deferred_files_slot, __ATOMIC_ACQUIRE) == -1 &&
                                  doms[(unsigned)fs2].used == 0 && doms[(unsigned)fs2].quarantined == 0 &&
                                  kkeystore_test_bitmap_ready() == 0 && kkeystore_test_tx_token() == 0ULL);
                /* Respawn DOM_FILES after non-quiesced Cut-2 & verify RECONCILE re-enables bitmap! */
                spin_lock(&lifecycle_lock);
                i64 sp_rc = spawn_from_snapshot(DOM_FILES, -1);
                spin_unlock(&lifecycle_lock);
                int fs3 = find_live_slot_by_dom_id(DOM_FILES);
                int rec_ok = 0;
                if (sp_rc >= 0 && fs3 >= 0) {
                    u64 fva = U_HEAP + 120ull * PG;
                    if (sys_mem_cap((unsigned)fs3, SYS_MEM_ALLOC_PAGES, fva, 1) == 1) {
                        u64 fcap3 = kkeystore_test_mint_files_cap(doms[(unsigned)fs3].dom_gen);
                        u64 rdx3 = 0;
                        if (fcap3 != 0ULL &&
                            kkeystore_syscall((unsigned)fs3, DOM_FILES, doms[(unsigned)fs3].dom_gen, fcap3,
                                              KS_OP_AOSK_RECONCILE, 0, 0, fva, 56u, &rdx3) == 0 &&
                            kkeystore_test_bitmap_ready() == 1) {
                            rec_ok = 1;
                        }
                    }
                    fs2 = fs3;
                }
                if (nq_deferred && nq_aborted && rec_ok) m2_nonq_ok = 1;
            }
            /* Opus M2 + deferred files Cut-2 handoff (while APs are still live for clean TLB shootdown):
             * admit an in-flight Region-3 write on blk_drv, kill files first (must defer releasing its slot
             * while inflight == 1), then kill blk_drv (Cut-2 retires g_blk_inflight_r3_write -> inflight == 0
             * -> deferred files slot releases!). */
            u64 rf = spin_lock_irqsave(&frame_lock);
            int adm = kkeystore_r3_write_admit_locked(200u);
            if (adm) {
                g_blk_inflight_r3_write = 1;
                g_blk_inflight_r3_lba = 200u;
                g_blk_inflight_r3_phys = G_DMA_R3_BOUNCE;
            }
            spin_unlock_irqrestore(&frame_lock, rf);
            if (adm && kkeystore_r3_inflight_count() == 1u) {
                u64 srf = spin_lock_irqsave(&sched_lock);
                cut1_end_locked((unsigned)fs2, END_FAULT, -1);
                spin_unlock_irqrestore(&sched_lock, srf);
                /* Process files Cut-2 while blk_drv holds inflight write -> MUST defer files slot! */
                (void)capstone_reaper_step();
                int deferred_ok = (__atomic_load_n(&g_deferred_files_slot, __ATOMIC_ACQUIRE) == fs2);
                /* Now kill blk_drv -> Cut-2 retires inflight write -> deferred files slot completes! */
                srf = spin_lock_irqsave(&sched_lock);
                cut1_end_locked((unsigned)bs2, END_FAULT, -1);
                spin_unlock_irqrestore(&sched_lock, srf);
                while (capstone_reaper_step()) {
                }
                if (deferred_ok && kkeystore_r3_inflight_count() == 0u &&
                    !g_blk_inflight_r3_write &&
                    __atomic_load_n(&g_deferred_files_slot, __ATOMIC_ACQUIRE) == -1) {
                    /* R2 M1 regression: a tlb_failed quarantined Files slot MUST stay quarantined = 1,
                     * used = 1 across capstone_try_finish_deferred_files() (both direct tlb_failed path
                     * and defense-in-depth ks_did == 2 guard). */
                    u64 tlb_gen = doms[(unsigned)fs2].dom_gen + 100ull;
                    doms[(unsigned)fs2].used = 1;
                    doms[(unsigned)fs2].dom_id = DOM_FILES;
                    doms[(unsigned)fs2].dom_gen = tlb_gen;
                    doms[(unsigned)fs2].cr3 = 0;
                    doms[(unsigned)fs2].active_syscalls = 0;
                    doms[(unsigned)fs2].ipc_in_flight = 0;
                    doms[(unsigned)fs2].quarantined = 0;
                    __atomic_store_n(&g_test_force_tlb_fail, 1, __ATOMIC_RELEASE);
                    enqueue_reaper((unsigned)fs2, tlb_gen);
                    (void)capstone_reaper_step();
                    int tlb_q1 = (doms[(unsigned)fs2].quarantined == 1 && doms[(unsigned)fs2].used == 1 &&
                                  __atomic_load_n(&g_deferred_files_slot, __ATOMIC_ACQUIRE) == -1 &&
                                  __atomic_load_n(&g_deferred_files_requeue_gen, __ATOMIC_ACQUIRE) == 0ULL);
                    int ks_rc1 = capstone_try_finish_deferred_files();
                    int tlb_q2 = (ks_rc1 == 2 && doms[(unsigned)fs2].quarantined == 1 &&
                                  doms[(unsigned)fs2].used == 1);
                    (void)kkeystore_on_dom_cut2(DOM_FILES, tlb_gen + 1ull);
                    cap_lc_lock();
                    __atomic_store_n(&g_deferred_files_requeue_gen, 0ULL, __ATOMIC_RELEASE);
                    __atomic_store_n(&g_deferred_files_slot, fs2, __ATOMIC_RELEASE);
                    cap_lc_unlock();
                    int ks_rc2 = capstone_try_finish_deferred_files();
                    int tlb_q3 = (ks_rc2 == 2 && doms[(unsigned)fs2].quarantined == 1 &&
                                  doms[(unsigned)fs2].used == 1);
                    cap_lc_lock();
                    __atomic_store_n(&g_deferred_files_slot, -1, __ATOMIC_RELEASE);
                    doms[(unsigned)fs2].quarantined = 0;
                    doms[(unsigned)fs2].used = 0;
                    cap_lc_unlock();
                    if (tlb_q1 && tlb_q2 && tlb_q3) m2_ok = 1;
                }
            }
        }
        print((h4_ok && v21_m1_respawned && m2_nonq_ok && m2_ok)
                  ? "CAPSTONE_V21_TEST PASS m1_m2_files_blk_respawn\n"
                  : "CAPSTONE_V21_TEST FAIL m1_m2_files_blk_respawn\n");
    }
    if (v21_m1_drain_mode) {
        while (capstone_reaper_step()) {
        }
        int fs_end = find_live_slot_by_dom_id(DOM_FILES);
        int bs_end = find_live_slot_by_dom_id(DOM_BLK_DRV);
        if (v21_drain_killed && fs_end >= 0 && doms[(unsigned)fs_end].dom_gen > v21_drain_fgen1 &&
            __atomic_load_n(&doms[(unsigned)fs_end].svc_ready, __ATOMIC_ACQUIRE) > 0) {
            v21_drain_respawned = 1;
        }
        int blk_unharmed = (bs_end >= 0 && doms[(unsigned)bs_end].dom_gen == v21_drain_bgen1);
        /* Neon H4: DOM_FILES faulted mid-boot -> HEALTH_INVALIDATED rejects KS_OP_COUNTER_ADVANCE (exit 6, svn 0). */
        int ok = (g_init_exit_code == 6 && g_tpm_effective_svn == 0ULL && v21_drain_saw_defer &&
                  v21_drain_respawned && blk_unharmed && kkeystore_r3_inflight_count() == 0u &&
                  __atomic_load_n(&g_deferred_files_slot, __ATOMIC_ACQUIRE) == -1);
        if (!ok) {
            print("V21_M1_DRAIN_DBG");
            kv("exit", (u64)g_init_exit_code);
            kv("killed", (u64)v21_drain_killed);
            kv("defer", (u64)v21_drain_saw_defer);
            kv("respawn", (u64)v21_drain_respawned);
            kv("blk_ok", (u64)blk_unharmed);
            kv("infl", (u64)kkeystore_r3_inflight_count());
            kv("fgen", fs_end >= 0 ? doms[(unsigned)fs_end].dom_gen : 0ull);
            kv("fready", fs_end >= 0 ? (u64)doms[(unsigned)fs_end].svc_ready : 0ull);
            print("\n");
        }
        print(ok ? "CAPSTONE_V21_TEST PASS m1_live_irq_drain\n"
                 : "CAPSTONE_V21_TEST FAIL m1_live_irq_drain\n");
    }
    if (v21_m2_blk_mode) {
        while (capstone_reaper_step()) {
        }
        int fs_end = find_live_slot_by_dom_id(DOM_FILES);
        int bs_end = find_live_slot_by_dom_id(DOM_BLK_DRV);
        int l2_ok = 0, inval_ok = 0;
        if (g_init_exit_code == 0 && v21_m2_init_ok && fs_end >= 0 && bs_end >= 0) {
            /* L2: live Ring-3 copyout-fault RDX checks on real files page tables! */
            u64 fgen = doms[(unsigned)fs_end].dom_gen;
            u64 fcap = kkeystore_test_mint_files_cap(fgen);
            if (fcap != 0ULL) {
                /* (a) RESERVE copyout fault: U_HEAP+4080 has 16 mapped bytes (copy-in OK) and crosses
                 * into unmapped U_HEAP+4096 (copy-out faults -> abort -> RDX == BOOT_ERR_CLEAN (1))! */
                i64 pa_heap = upt_lookup(dom_pt((unsigned)fs_end), PG, (i64)U_HEAP, 1);
                if (pa_heap >= 0) {
                    u8 *uh = (u8 *)pa_ptr((u64)pa_heap);
                    u64 ngen = kkeystore_test_cur_gen() + 1ULL;
                    p64(uh, 4080, ngen);
                    *(u32 *)(uh + 4088) = 1u;
                    *(u32 *)(uh + 4092) = 0u;
                    u64 rdx_res = 99u;
                    i64 rc_res = kkeystore_syscall((unsigned)fs_end, DOM_FILES, fgen, fcap,
                                                   KS_OP_AOSK_RESERVE, 0, 0, U_HEAP + 4080ULL, 24u, &rdx_res);
                    /* (b) RECONCILE Case 1 copyout fault (non-mutating PEND_NONE): RDX == BOOT_ERR_CLEAN (1)! */
                    kkeystore_test_reset_bitmap_ready();
                    u64 rdx_rec = 99u;
                    i64 rc_rec = kkeystore_syscall((unsigned)fs_end, DOM_FILES, fgen, fcap,
                                                   KS_OP_AOSK_RECONCILE, 0, 0, U_HEAP + 4096ULL, 56u, &rdx_rec);
                    if (rc_res == AOS_EFAULT && rdx_res == BOOT_ERR_CLEAN &&
                        rc_rec == AOS_EFAULT && rdx_rec == BOOT_ERR_CLEAN) {
                        l2_ok = 1;
                    }
                }
            }
            /* M-2: verify failed/reset Region-3 write invalidates g_r3_tx_writes[lba] AND
             * g_r3_disk_slot_valid[slot] for superblock slots (lba == 0 || lba == 1)! */
            static u8 fake_sec[4096];
            memset(fake_sec, 0, sizeof fake_sec);
            memcpy(fake_sec, "AOSKBLK1", 8);
            u32 inact_slot = (kkeystore_test_cur_gen() & 1ULL) ? 1u : 0u;
            kkeystore_r3_on_blk_write(200u, fake_sec);
            kkeystore_r3_on_blk_write(inact_slot, fake_sec);
            kkeystore_r3_on_blk_flush();
            int pre_ok = kkeystore_test_r3_tx_write_valid(200u) &&
                         kkeystore_test_r3_tx_write_valid(inact_slot) &&
                         kkeystore_test_r3_disk_slot_valid(inact_slot);
            /* Simulate failed STATUS / reset on data block lba=200. */
            u64 rf = spin_lock_irqsave(&frame_lock);
            int adm1 = kkeystore_r3_write_admit_locked(200u);
            if (adm1) {
                g_blk_inflight_r3_write = 1;
                g_blk_inflight_r3_lba = 200u;
                g_blk_inflight_r3_phys = G_DMA_R3_BOUNCE;
                capstone_blk_clear_r3_inflight_locked(1);
            }
            spin_unlock_irqrestore(&frame_lock, rf);
            int data_inval_ok = adm1 && !kkeystore_test_r3_tx_write_valid(200u);
            /* Now admit write on inactive superblock slot and kill blk_drv -> Cut-2 reset invalidates both! */
            rf = spin_lock_irqsave(&frame_lock);
            int adm2 = kkeystore_r3_write_admit_locked(inact_slot);
            if (adm2) {
                g_blk_inflight_r3_write = 1;
                g_blk_inflight_r3_lba = inact_slot;
                g_blk_inflight_r3_phys = G_DMA_R3_BOUNCE;
            }
            spin_unlock_irqrestore(&frame_lock, rf);
            if (adm2) {
                u64 srf = spin_lock_irqsave(&sched_lock);
                cut1_end_locked((unsigned)bs_end, END_FAULT, -1);
                spin_unlock_irqrestore(&sched_lock, srf);
                while (capstone_reaper_step()) {
                }
            }
            int sb_inval_ok = adm2 && kkeystore_r3_inflight_count() == 0u &&
                              !g_blk_inflight_r3_write &&
                              !kkeystore_test_r3_tx_write_valid(inact_slot) &&
                              !kkeystore_test_r3_disk_slot_valid(inact_slot);
            if (pre_ok && data_inval_ok && sb_inval_ok) inval_ok = 1;
        }
        print((g_init_exit_code == 0 && v21_m2_init_ok && l2_ok && inval_ok)
                  ? "CAPSTONE_V21_TEST PASS m2_blk_init_inval_and_l2\n"
                  : "CAPSTONE_V21_TEST FAIL m2_blk_init_inval_and_l2\n");
    }
#endif
    __atomic_store_n((u64 *)(st + ST_STOP), 1, __ATOMIC_RELEASE);
    if (ncpu > 1) (void)sched_stop_aps(all & ~1u);
    while (capstone_reaper_step()) {
    }
    if (g_init_exit_code != 0) {
        print("CAPSTONE_INIT_FAIL exit=");
        snum(g_init_exit_code);
        print("\n");
    }
#ifdef CAPSTONE_W1_TESTS
    if (bi->test_mode == 207) {
        print("CAPSTONE_AFS_PICKER_LIVE");
        kv("reqs", g_test_afs_picker_reqs);
        kv("epoch_moved", g_test_afs_picker_bump == 2 ? 1u : 0u);
        print("\n");
    }
#endif
    print("CAP_TSC_SKEW max_us=");
    num(g_max_vcpu_tsc_skew_us);
    kv("rtt_us", g_max_vcpu_tsc_rtt_us);
    print("\n");
    if (__atomic_load_n(&g_b1_logged, __ATOMIC_ACQUIRE)) {
        print("CAP_B1_GUEST stage1_us=");
        snum(g_b1_s1_us);
        print(" spawn_us=");
        snum(g_b1_sp_us);
        print(" first_flush_us=");
        snum(g_b1_ff_us);
        print("\n");
    }
    poweroff(g_init_exit_code != 0);
}
