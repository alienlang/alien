/* AlienOS Capstone kernel AlienFS store authority (Section 2.2 of docs/ALIEN-FS-HW-STORAGE-DESIGN.md), included by
 * kcapstone.c in both the release and the test kernel:
 *   - per-ticket binding: every client request to Files records its Space, admission Space epoch, committed store
 *     generation, the caller's live provenance and the sha256 of a mutation's request payload; Files reads that
 *     snapshot (CAP32_OP_TICKET_PROV), never a caller page;
 *   - delivery: a Files success reply is admitted only from the ready, unhalted Files generation; read replies carry a
 *     policy descriptor bounded by the signed grant (operation, sink and class bits); the reply stays bound to its
 *     ticket (TICKET_QUEUED) and is rechecked when the caller receives it, classified by the pinned ticket opcode and
 *     inside the ticket deadline, so a stale, halted, expired or dependency-lost reply is discarded before mapping
 *     (clean CAP_ERR_STALE for reads, a non-clean lost acknowledgment for committed mutations); a delivered read's
 *     fold (max class / foreign, intersection of sinks) is applied to the recipient at that receipt under prov_lock;
 *   - publication reservation: SPACE_MUT_PLAN binds the live mutation ticket, its request digest, the base store
 *     generation and the kernel's retained Space-3 root, the successor root, the signed grant and the authorized
 *     object policy transition, and stages the exact immutable success reply that SPACE_MUT_END binds to the ticket;
 *     each Files block write / flush ticket is bound to the reservation (or staged recovery) ID, and SYS_BLK_IO binds
 *     every device submission to the exact request token the driver serves, revalidating the writer, ticket and
 *     deadline; END success needs the kernel's own used-ring evidence of completed, flushed writes. The writer's
 *     provenance, IPC egress and NetBroker egress are frozen until END, and caller death, expiry or a provenance
 *     change racing an issued plan latches the fence (an unissued plan is refused cleanly);
 *   - store halt: a sticky Cut-1 bit raised under sched_lock at Cut 1 of Files or blk_drv, and the fence latched
 *     (epochs, reservation, readiness) at Cut 2, by STORE_FENCE or by an uncertain reservation; it refuses ordinary
 *     Files IPC, broker fetch, picker/consent and success deliveries. Readiness, consent create / mint, the NetBroker
 *     consent gate and the device submission read it under sched_lock, so each is ordered entirely before or after a
 *     Cut 1; the fence clears only inside SYS_SVC_READY of a replacement generation that staged RECOVER after
 *     settling the device frontier, and never while a Cut-1 bit is pending;
 *   - device frontier: a dead Files generation's dequeued device requests stay owned (TICKET_ORPHAN) until the kernel
 *     saw them never reach the device or saw their used-ring completion (an unread request is retired with its ring
 *     entry and never reaches the device); a replacement must complete a recovery flush whose own used-ring
 *     completion the kernel observed, with the device idle, before it may read, write or become ready.
 * Lock discipline: g_afs_resv, g_afs_frontier_*, g_afs_recover_*, g_afs_root3 and g_afs_store_gen are only accessed
 * under frame_lock; transitions that also move Space epochs, the fence or readiness additionally hold permit_lock
 * (strict order prov_lock -> frame_lock -> permit_lock -> sched_lock). */
#include "capstone_fs_policy.h"

#define AFS_MIN_ISSUE_BUDGET_NS 200000000ull /* qualified publication budget required before issue */
#define AFS_CLIENT_QUEUE_MAX 8u              /* queued client pages per Files generation */
#define AFS_POLICY_VERSION 1u

/* Lock-discipline regression of the test kernel: every AlienFS transition asserts the locks its contract names are
 * held (the release kernel compiles these away). */
#ifdef CAPSTONE_W1_TESTS
#define AFS_HELD(l)                                                                                                    \
    do {                                                                                                               \
        if (!__atomic_load_n(&(l), __ATOMIC_RELAXED)) panic("afs lock discipline: " #l " not held");                   \
    } while (0)
#else
#define AFS_HELD(l)                                                                                                    \
    do {                                                                                                               \
    } while (0)
#endif

struct afs_resv {
    u8 active, issued, canceled, prov_broken;
    u32 mask;
    u64 id; /* reservation identity bound onto every block write / flush ticket admitted inside it */
    u64 files_gen;
    int t_idx;
    u64 rtok;
    int writer_slot;
    u64 writer_gen;
    u64 base_gen;
    u64 blk_gen;
    u16 opcode, rep_len;
    u8 rep[48];
    u8 new_root[32]; /* Space-3 root END installs for a client plan */
    /* Kernel used-ring evidence of this reservation's device work (kdev completions, frame_lock). */
    u32 writes_admitted;  /* OP_BLK_WRITE_4K tickets admitted under this reservation */
    u32 flushes_admitted; /* OP_BLK_FLUSH tickets admitted under this reservation */
    u32 dev_inflight;     /* admitted writes submitted to the device and not yet completed */
    u32 dev_writes_ok;    /* writes whose used-ring completion succeeded */
    u32 dev_flushes_ok;   /* flushes whose used-ring completion succeeded */
    u8 dev_unflushed;     /* a completed write is not yet followed by a completed flush */
    u8 dev_failed;        /* a submission or completion of this reservation failed */
};

static struct afs_resv g_afs_resv;   /* frame_lock (+ permit_lock for epoch/fence transitions) */
static u8 g_afs_fence;               /* kernel-owned store halt */
static u64 g_afs_fence_gen;          /* Files generation whose authority the fence revoked (never recovers) */
static u64 g_afs_store_gen;          /* committed AOSB.sb_seq installed by SVC_READY and END */
static u64 g_afs_recover_gen;        /* replacement generation that staged RECOVER under the fence */
static u64 g_afs_frontier_gen;       /* Files generation whose recovery flush settled the device frontier */
static u8 g_afs_frontier_clean = 1;  /* no Files generation has died or been fenced since boot */
static u8 g_afs_frontier_poison;     /* an orphaned device request expired: drain unprovable until driver reset */
static u8 g_afs_policy_aosp1[32], g_afs_policy_aosbs1[32];
static u8 g_afs_sha_scratch[512];    /* request digests at admission (frame_lock) */
static u8 g_afs_root3[32];           /* committed Space-3 root installed by SVC_READY and a client END */
static u64 g_afs_next_resv_id;       /* reservation / staged-recovery identities */
static u64 g_afs_recover_id;         /* identity of the staged recovery of g_afs_recover_gen */
static u32 g_afs_rec_dev_inflight;   /* staged-recovery writes submitted to the device and not yet completed */
static u8 g_afs_rec_dev_unflushed;   /* a completed staged-recovery write not yet followed by a completed flush */
static u8 g_afs_rec_dev_failed;      /* a staged-recovery write/flush reached the device and completed with error */
static u64 g_afs_ks_attach_gen;      /* V2.1 Files generation that already completed OP_FS_ATTACH_KEYSTORE */
/* Cut-1 halt: slot bits of a Files / blk_drv generation that died (set under sched_lock at Cut 1, cleared only by
 * its Cut 2 after the fence latched). Readiness never clears it, so a racing SYS_SVC_READY can never reopen. */
static u32 g_afs_cut1_mask;

/* V2.1 TPM/Keystore mode shares the full Section 2.2 kernel information-flow authority (ticket provenance snapshots,
 * reply-descriptor taint folding, SPACE_MUT_PLAN/END policy checks, writer freeze, Cut-1/STORE_FENCE latching, and
 * receive-time delivery rechecks); this predicate only governs V2.1-specific OP_FS_ATTACH_KEYSTORE bootstrap admission
 * and multi-block CoW writes before flush inside an active reservation or staged recovery. */
static inline int afs_is_v21_tpm_mode(void) {
    const struct boot_info_cap *bi = (const struct boot_info_cap *)(uintptr_t)G_BOOT_INFO;
    return (bi->flags & G_BOOT_INFO_FLAG_TPM) != 0;
}

/* The store is halted: fence latched or a Files / blk_drv Cut 1 not yet latched by its Cut 2. */
static int afs_halted(void) {
    return __atomic_load_n(&g_afs_fence, __ATOMIC_ACQUIRE) || __atomic_load_n(&g_afs_cut1_mask, __ATOMIC_ACQUIRE);
}

int capstone_afs_store_open(void) { return !afs_halted(); }

/* Final halt check serialized with Cut 1 (caller holds frame_lock and/or permit_lock, never sched_lock): Cut 1 raises
 * the halt under sched_lock, so a check made here is ordered entirely before or after it, and every authority the
 * caller then publishes under its own lock is either refused or revoked by that death's Cut 2. */
int capstone_afs_halt_serialized(void) {
    u64 srf = spin_lock_irqsave(&sched_lock);
    int h = afs_halted();
    spin_unlock_irqrestore(&sched_lock, srf);
    return h;
}

/* Halt check under sched_lock (held across final authority publication so Cut 1 cannot interleave). */
int capstone_afs_halted_schedlocked(void) {
    AFS_HELD(sched_lock);
    return afs_halted();
}

static int afs_is_mutator(u16 op) {
    return op == OP_FS_CREATE || op == OP_FS_WRITE || (op >= OP_FS_DELETE && op <= OP_FS_SNAP_DELETE);
}

static int afs_is_read(u16 op) {
    return op == OP_FS_STAT || op == OP_FS_READ || op == OP_FS_LIST || op == OP_FS_SNAP_READ;
}

static int afs_is_dev_io(u16 op) { return op == OP_BLK_READ_4K || op == OP_BLK_WRITE_4K || op == OP_BLK_FLUSH; }

/* Signed grant operation bits a Files opcode needs (OP-READ 1, WRITE 2, CREATE 4, DELETE 8, SNAPSHOT 16, QUERY 32). */
static u32 afs_op_need(u16 op) {
    switch (op) {
    case OP_FS_STAT:
    case OP_FS_READ: return 1u;
    case OP_FS_LIST: return 33u;
    case OP_FS_SNAP_READ: return 17u;
    case OP_FS_CREATE: return 4u;
    case OP_FS_WRITE: return 2u;
    case OP_FS_DELETE: return 8u;
    case OP_FS_SNAP_CREATE: return 16u;
    case OP_FS_SNAP_DELETE: return 24u;
    default: return 0xffffu;
    }
}

/* Space-set argument of BEGIN / END / RECOVER: legacy single Space 1..3 or CAP32_SPACE_SET | bits 1..3. */
static u32 afs_space_mask(u64 arg) {
    if (arg >= 1 && arg <= 3) return 1u << arg;
    if ((arg & ~0x10eull) == 0 && (arg & CAP32_SPACE_SET) && (arg & 14u)) return (u32)(arg & 14u);
    return 0;
}

static int afs_frontier_ok(u64 gen) { return g_afs_frontier_clean || (gen != 0 && g_afs_frontier_gen == gen); }

/* Kernel-synthesized page-less completion word (kernel sender, zero page and generation). */
static u64 afs_syn_msg(u16 op, u16 err, u32 outcome, u64 tag) {
    return IPC_MSG_IS_REPLY | (u64)op | ((u64)err << 16) | ((u64)(outcome & 0xfu) << 33) | ((tag & 0x3fffull) << 48);
}

/* Live, ready blk_drv generation, or 0. */
static u64 afs_live_blk_gen(void) {
    int bs = find_live_slot_by_dom_id(DOM_BLK_DRV);
    return bs >= 0 && !doms[bs].ipc_closed ? doms[bs].dom_gen : 0;
}

/* Latches the store fence (frame_lock + permit_lock held): all three Spaces odd and needs-reconcile, the reservation
 * revoked, the device frontier unsettled, and the live Files readiness revoked. `fenced_gen` can never recover. */
static void afs_fence_latch_locked(u64 fenced_gen) {
    AFS_HELD(frame_lock);
    AFS_HELD(permit_lock);
    for (unsigned sid = 1; sid <= 3; ++sid) {
        if ((g_space_epoch[sid] & 1ull) == 0) g_space_epoch[sid]++;
        g_space_needs_reconcile[sid] = 1;
        g_space_mut_owner_gen[sid] = 0;
    }
    __atomic_store_n(&g_afs_fence, 1, __ATOMIC_RELEASE);
    if (fenced_gen) g_afs_fence_gen = fenced_gen;
    if (g_afs_resv.t_idx >= 0 && g_afs_resv.active) g_tickets[g_afs_resv.t_idx].afs_resv = 0;
    memset(&g_afs_resv, 0, sizeof g_afs_resv);
    g_afs_resv.t_idx = -1;
    g_afs_recover_gen = 0;
    g_afs_recover_id = 0;
    g_afs_rec_dev_inflight = 0;
    g_afs_rec_dev_unflushed = 0;
    g_afs_rec_dev_failed = 0;
    g_afs_frontier_clean = 0;
    g_afs_frontier_gen = 0;
    int fs = find_live_slot_by_dom_id(DOM_FILES);
    if (fs >= 0 && __atomic_load_n(&doms[fs].svc_ready, __ATOMIC_SEQ_CST) == 1) {
        __atomic_store_n(&doms[fs].svc_ready, 0, __ATOMIC_SEQ_CST);
        __atomic_add_fetch(&g_svc_inval_epoch, 1, __ATOMIC_SEQ_CST);
    }
}

/* Cut-1 halt for Files / blk_drv death (sched_lock held): the sticky Cut-1 bit and the fence close every gate at once;
 * Cut 2 latches the epochs, the reservation and readiness under frame_lock + permit_lock, then drops the bit. */
static void afs_cut1_halt(unsigned d, u32 dom_id) {
    if (dom_id != DOM_FILES && dom_id != DOM_BLK_DRV) return;
    __atomic_or_fetch(&g_afs_cut1_mask, 1u << d, __ATOMIC_SEQ_CST);
    __atomic_store_n(&g_afs_fence, 1, __ATOMIC_SEQ_CST);
#ifdef CAPSTONE_W1_TESTS
    __atomic_store_n(&g_test_afs_cut1_pause, 0, __ATOMIC_RELEASE);
#endif
}

/* Cut 2 of slot d latched the fence (frame_lock + permit_lock held): its Cut-1 halt is now carried by the fence. */
static void afs_cut1_latched_locked(unsigned d) {
    AFS_HELD(frame_lock);
    AFS_HELD(permit_lock);
    __atomic_and_fetch(&g_afs_cut1_mask, ~(1u << d), __ATOMIC_SEQ_CST);
}

/* The reservation's caller, ticket or provenance authority was lost (frame_lock held, permit_lock held iff
 * `permit_held`): refuse the plan when nothing was issued, else latch the fence (uncertain issued work is never
 * released as a clean abort). */
static void afs_resv_lost_locked(int permit_held) {
    AFS_HELD(frame_lock);
    if (!g_afs_resv.active) return;
    if (!g_afs_resv.issued) {
        g_afs_resv.canceled = 1;
        return;
    }
    u64 prf = permit_held ? 0 : spin_lock_irqsave(&permit_lock);
    afs_fence_latch_locked(g_afs_resv.files_gen);
    if (!permit_held) spin_unlock_irqrestore(&permit_lock, prf);
}

void capstone_afs_resv_authority_lost_framelocked(void) { afs_resv_lost_locked(0); }

static void afs_resv_authority_lost_framelocked(void) { capstone_afs_resv_authority_lost_framelocked(); }

/* Writer, ticket and deadline of a ticketed reservation are still live (frame_lock held); maintenance reservations
 * carry no client authority. */
static int afs_resv_authority_ok_locked(u64 now) {
    if (!g_afs_resv.rtok) return 1;
    int ti = g_afs_resv.t_idx, ws = g_afs_resv.writer_slot;
    return ti >= 0 && g_tickets[ti].state == TICKET_LIVE && g_tickets[ti].reply_tok == g_afs_resv.rtok &&
           now <= g_tickets[ti].expires_ns && ws >= 0 && dom_is_live_slot((unsigned)ws) &&
           doms[ws].dom_gen == g_afs_resv.writer_gen;
}

/* The live slot is the writer of the active ticketed reservation (frame_lock held): its egress is frozen until END. */
int capstone_afs_writer_reserved_locked(unsigned slot) {
    return g_afs_resv.active && g_afs_resv.rtok != 0 && g_afs_resv.writer_slot == (int)slot &&
           g_afs_resv.writer_gen == doms[slot].dom_gen;
}

/* True when a DOM_INIT -> DOM_FILES send matches the one-shot V2.1 8-byte keystore bootstrap attach contract. */
static int afs_is_v21_ks_attach(u32 src, const struct dom *dst, u16 opcode, u64 msg, u64 va) {
    return afs_is_v21_tpm_mode() && dst->dom_id == DOM_FILES && src == DOM_INIT && opcode == OP_FS_ATTACH_KEYSTORE &&
           ((msg >> 32) & 0xffffull) == 8ull && va != 0 &&
           __atomic_load_n(&dst->ready_ver, __ATOMIC_SEQ_CST) == 0 &&
           __atomic_load_n(&dst->svc_ready, __ATOMIC_SEQ_CST) == 0;
}

/* Records the AlienFS binding of a freshly admitted ticket (frame_lock + permit_lock held). */
static void afs_ticket_admit_locked(struct reply_ticket *nt, unsigned d, const struct dom *dst, u64 moved_pa, u64 msg,
                                    u16 opcode) {
    if (dst->dom_id == DOM_FILES) {
        u64 sid = moved_pa ? g64(pa_ptr(moved_pa), 72) : 0;
        u64 plen = (msg >> 32) & 0xffffull;
        int is_ks_att = afs_is_v21_ks_attach(doms[d].dom_id, dst, opcode, msg, moved_pa);
        nt->afs_attach = is_ks_att ? 1u : 0u;
        nt->afs_sid = (!is_ks_att && sid <= 255) ? (u8)sid : 0;
        nt->afs_sep = (!is_ks_att && sid >= 1 && sid <= 3) ? g_space_epoch[sid] : 0;
        nt->afs_sgen = g_afs_store_gen;
        nt->afs_hwm = (u8)doms[d].dom_hwm;
        nt->afs_fhwm = (u8)doms[d].dom_fhwm;
        nt->afs_sinks = (u8)doms[d].dom_sinks_ceil;
        if (!is_ks_att && afs_is_mutator(opcode) && moved_pa && plen <= 4024u &&
            cap_sha256(pa_ptr(moved_pa) + 72, (i64)plen, nt->afs_req_digest, 32, g_afs_sha_scratch,
                       sizeof g_afs_sha_scratch) == 0)
            nt->afs_req_digest_ok = 1;
    } else if (dst->dom_id == DOM_BLK_DRV && doms[d].dom_id == DOM_FILES) {
        u64 gen = doms[d].dom_gen;
        nt->afs_lba = (u32)((msg >> 32) & 0x3fffffffu);
        if (opcode == OP_BLK_WRITE_4K) nt->afs_wadm = 1; /* the request gate admitted it inside a reservation */
        if (opcode == OP_BLK_WRITE_4K || opcode == OP_BLK_FLUSH) { /* bind the reservation (or staged recovery) ID */
            int in_resv = g_afs_resv.active && g_afs_resv.files_gen == gen;
            nt->afs_resv_id = in_resv ? g_afs_resv.id : (g_afs_recover_gen == gen) ? g_afs_recover_id : 0;
            if (in_resv) {
                if (opcode == OP_BLK_WRITE_4K) g_afs_resv.writes_admitted++;
                else g_afs_resv.flushes_admitted++;
            }
        }
        if (opcode == OP_BLK_FLUSH && !(g_afs_frontier_gen == gen && gen != 0)) nt->afs_rflush = 1;
    }
}

static unsigned afs_count_tickets(u8 state, u32 req_id, u32 dst_id, u64 dst_gen) {
    unsigned n = 0;
    for (unsigned i = 0; i < REPLY_TICKET_CAP; ++i) {
        const struct reply_ticket *t = &g_tickets[i];
        if (t->state == state && (req_id == 0 || t->req_dom_id == req_id) && (dst_id == 0 || t->dst_dom_id == dst_id) &&
            (dst_gen == 0 || t->dst_dom_gen == dst_gen))
            ++n;
    }
    return n;
}

/* Client admission backpressure on Files (frame_lock held): at most eight live client tickets and eight pinned
 * request pages (counted by Files' occupied move slots, independent of ticket expiry), with a ring slot and a move
 * slot always reserved for the outstanding driver completion. `own` 1 (the commit-time recheck) discounts the
 * sender's own Step-1 ring reservation and move slot, so the limits mean the same before and after reservation and
 * the eighth request is admitted at both checks. */
static i64 afs_client_admit_locked(const struct dom *dst, u64 va, int own) {
    if (afs_halted()) return AOS_EAGAIN;
    if (afs_count_tickets(TICKET_LIVE, 0, DOM_FILES, dst->dom_gen) -
            afs_count_tickets(TICKET_LIVE, DOM_KERNEL, DOM_FILES, dst->dom_gen) >=
        AFS_CLIENT_QUEUE_MAX)
        return AOS_ENOMEM;
    u32 used = (g32(dst->ring32, 4) - g32(dst->ring32, 0)) & 0xffffffffu;
    unsigned free_mv = 0, own_mv = (own && va) ? 1u : 0u;
    u32 ring = used + dst->ring_reserved - (own ? 1u : 0u);
    for (unsigned k = 0; k < 16; ++k) free_mv += dst->move_slot_state[k] == MOVE_SLOT_FREE ? 1u : 0u;
    free_mv += own_mv; /* the sender's reserved slot counts as the one this request needs */
    if (16u - free_mv >= AFS_CLIENT_QUEUE_MAX) return AOS_ENOMEM;
    if (ring >= 15u || (va && free_mv < 2u)) return AOS_ENOMEM; /* driver completion slot */
    return 0;
}

/* Gate of a request send (frame_lock held; also run before any page is tombstoned, with `commit` 0, so a refused send
 * keeps its page): client backpressure and fence on Files, and the device frontier / reservation rules on Files' block
 * submissions. `commit` 1 (Step 3, permit_lock also held) revalidates the writer, ticket and deadline of a ticketed
 * reservation at issue and records an issued write. Returns 0 or an AOS_* error. */
static i64 afs_request_gate_locked(unsigned d, const struct dom *dst, u16 opcode, u64 msg, u64 va, u64 moved_pa,
                                   int commit) {
    AFS_HELD(frame_lock);
    u32 src = doms[d].dom_id;
    u64 gen = doms[d].dom_gen;
    if (afs_is_v21_ks_attach(src, dst, opcode, msg, commit ? moved_pa : va)) {
        if ((g_afs_fence_gen != 0 && g_afs_fence_gen == dst->dom_gen) ||
            __atomic_load_n(&g_afs_cut1_mask, __ATOMIC_ACQUIRE) || g_afs_ks_attach_gen == dst->dom_gen)
            return AOS_EAGAIN;
        if (afs_count_tickets(TICKET_LIVE, DOM_INIT, DOM_FILES, dst->dom_gen) != 0) return AOS_ENOMEM;
        u32 used = (g32(dst->ring32, 4) - g32(dst->ring32, 0)) & 0xffffffffu;
        unsigned free_mv = 0, own_mv = (commit && va) ? 1u : 0u;
        u32 ring = used + dst->ring_reserved - (commit ? 1u : 0u);
        for (unsigned k = 0; k < 16; ++k) free_mv += dst->move_slot_state[k] == MOVE_SLOT_FREE ? 1u : 0u;
        free_mv += own_mv;
        if (ring >= 15u || free_mv < 2u) return AOS_ENOMEM;
        return 0;
    }
    if (afs_is_v21_tpm_mode() && dst->dom_id == DOM_FILES && src != DOM_BLK_DRV &&
        __atomic_load_n(&dst->ready_ver, __ATOMIC_SEQ_CST) == 0 &&
        __atomic_load_n(&dst->svc_ready, __ATOMIC_SEQ_CST) == 0)
        return AOS_EAGAIN;
    if (dst->dom_id == DOM_FILES && src != DOM_BLK_DRV) {
        /* Opus L-1: reject mutating Files requests with missing page or plen > 4024 at admission
         * so afs_req_digest is never vacuously zero. */
        u64 plen = (msg >> 32) & 0xffffull;
        if (afs_is_mutator(opcode) && (!va || (commit && !moved_pa) || plen > 4024u))
            return AOS_EINVAL;
        return afs_client_admit_locked(dst, va, commit);
    }
    if (src != DOM_FILES || dst->dom_id != DOM_BLK_DRV || !afs_is_dev_io(opcode)) return 0;
    if (g_afs_fence_gen != 0 && g_afs_fence_gen == gen) return AOS_EPERM; /* fenced generation: route closed */
    if (opcode == OP_BLK_FLUSH && !(g_afs_frontier_gen == gen && gen != 0)) {
        if (afs_count_tickets(TICKET_ORPHAN, DOM_FILES, DOM_BLK_DRV, 0) != 0 || g_afs_frontier_poison)
            return AOS_EAGAIN; /* old generation's issued work not yet drained */
        return 0;
    }
    if (!afs_frontier_ok(gen)) return AOS_EAGAIN;
    if (opcode == OP_BLK_READ_4K) return 0;
    int in_resv = g_afs_resv.active && g_afs_resv.files_gen == gen && !g_afs_resv.canceled && !g_afs_resv.prov_broken &&
                  !afs_halted();
    int in_recovery = g_afs_fence && g_afs_recover_gen == gen && !g_afs_cut1_mask;
    if (!in_resv && !in_recovery) return AOS_EPERM;
    if (in_resv && opcode == OP_BLK_WRITE_4K) {
        if (!afs_resv_authority_ok_locked(clock_ns())) {
            afs_resv_lost_locked(commit);
            return AOS_EPERM;
        }
        if (commit) g_afs_resv.issued = 1;
    }
    return 0;
}

/* Device-submission gate of SYS_BLK_IO (frame_lock + sched_lock held, called by kdev just before the device is
 * notified, so a Cut-1 halt is ordered entirely before or after the submission). The driver names the exact Files
 * request it serves by its reply token: the token must be an admitted Files block request of this driver generation
 * with the same opcode and block that has not yet reached the device. Writes and non-recovery flushes must be bound
 * to the live reservation (or staged recovery) by its ID, with Files live, no Cut-1 halt, and live writer/ticket
 * authority; single-block cut model rejects a new write while a prior write is in flight or unflushed; post-cut
 * flushes are permitted only through the qualified recovery-flush route (afs_rflush). Never acquires permit_lock
 * under sched_lock: if reservation authority was lost, sets *out_resv_lost = 1 so kdev latches after unlocking
 * sched_lock (preserving frame_lock -> permit_lock -> sched_lock). */
i64 capstone_afs_dev_submit_locked(u64 drv_gen, u64 bop, u64 sector, u64 rtok, u64 *out_tok, u64 *out_resv,
                                   int *out_resv_lost) {
    AFS_HELD(frame_lock);
    AFS_HELD(sched_lock);
    if (out_resv_lost) *out_resv_lost = 0;
    u16 op = bop == BLK_OP_READ ? OP_BLK_READ_4K : bop == BLK_OP_WRITE ? OP_BLK_WRITE_4K : OP_BLK_FLUSH;
    *out_tok = 0;
    *out_resv = 0;
    if (rtok == 0) return bop == BLK_OP_READ ? 0 : AOS_EPERM;
    u64 now = clock_ns();
    for (unsigned i = 0; i < REPLY_TICKET_CAP; ++i) {
        struct reply_ticket *t = &g_tickets[i];
        if ((t->state != TICKET_LIVE && t->state != TICKET_ORPHAN) || t->reply_tok != rtok || t->opcode != op ||
            t->req_dom_id != DOM_FILES || t->dst_dom_id != DOM_BLK_DRV || t->dst_dom_gen != drv_gen)
            continue;
        if (t->afs_dev_issued || (op != OP_BLK_FLUSH && (u64)t->afs_lba * 8ull != sector)) return AOS_EPERM;
        if (op == OP_BLK_WRITE_4K || (op == OP_BLK_FLUSH && !t->afs_rflush)) {
            u64 gen = t->req_dom_gen;
            int fs = find_live_slot_by_dom_id(DOM_FILES);
            if (t->state != TICKET_LIVE || (op == OP_BLK_WRITE_4K && !t->afs_wadm) || t->afs_resv_id == 0 || fs < 0 ||
                doms[fs].dom_gen != gen || (g_afs_fence_gen != 0 && g_afs_fence_gen == gen) || g_afs_cut1_mask)
                return AOS_EPERM;
            int in_resv = g_afs_resv.active && g_afs_resv.files_gen == gen && t->afs_resv_id == g_afs_resv.id &&
                          !g_afs_resv.canceled && !g_afs_resv.prov_broken && !g_afs_fence;
            int in_recovery = g_afs_fence && g_afs_recover_gen == gen && t->afs_resv_id == g_afs_recover_id;
            if (in_resv && !afs_resv_authority_ok_locked(now)) {
                if (out_resv_lost) *out_resv_lost = 1;
                return AOS_EPERM;
            }
            if (!in_resv && !in_recovery) return AOS_EPERM;
            if (op == OP_BLK_WRITE_4K) {
                if (in_resv) {
                    if (g_afs_resv.dev_inflight != 0 || (!afs_is_v21_tpm_mode() && g_afs_resv.dev_unflushed))
                        return AOS_EPERM;
                    g_afs_resv.dev_inflight++;
                } else { /* V1 staged recovery obeys the single-block cut model; V2.1 writes CoW blocks then flushes */
                    if (g_afs_rec_dev_inflight != 0 || (!afs_is_v21_tpm_mode() && g_afs_rec_dev_unflushed) ||
                        g_afs_rec_dev_failed)
                        return AOS_EPERM;
                    g_afs_rec_dev_inflight++;
                }
            }
        } else if (op == OP_BLK_FLUSH && t->afs_rflush) {
            u64 gen = t->req_dom_gen;
            int fs = find_live_slot_by_dom_id(DOM_FILES);
            if (t->state != TICKET_LIVE || fs < 0 || doms[fs].dom_gen != gen ||
                (g_afs_fence_gen != 0 && g_afs_fence_gen == gen) || g_afs_cut1_mask ||
                afs_count_tickets(TICKET_ORPHAN, DOM_FILES, DOM_BLK_DRV, 0) != 0 || g_afs_frontier_poison)
                return AOS_EPERM;
        }
        t->afs_dev_issued = 1;
        *out_tok = rtok;
        *out_resv = t->afs_resv_id;
        return 0;
    }
    return AOS_EPERM;
}

/* Kernel used-ring completion of the submission bound to `tok` (frame_lock held, called by kdev when the device
 * retires it; `reached_dev` 0 marks a pre-submission abort that never reached the device, whereas `reached_dev` 1 with
 * `ok` 0 marks a device I/O error or reset where media may have been modified). The bound ticket records the evidence
 * and the reservation it was admitted in accounts it: a completed write is unflushed until a later flush of the same
 * reservation completes with nothing in flight. */
void capstone_afs_dev_complete_locked(u64 tok, u64 resv_id, u64 bop, u64 drv_gen, int ok, int reached_dev) {
    AFS_HELD(frame_lock);
    if (tok == 0) return;
    for (unsigned i = 0; i < REPLY_TICKET_CAP; ++i) {
        struct reply_ticket *t = &g_tickets[i];
        if (t->state != TICKET_FREE && t->reply_tok == tok && t->req_dom_id == DOM_FILES &&
            t->dst_dom_id == DOM_BLK_DRV && t->dst_dom_gen == drv_gen && t->afs_dev_issued && !t->afs_dev_done)
            t->afs_dev_done = ok ? 1u : 2u;
    }
    if (resv_id == 0) return;
    if (g_afs_resv.active && resv_id == g_afs_resv.id) {
        if (bop == BLK_OP_WRITE) {
            if (g_afs_resv.dev_inflight) g_afs_resv.dev_inflight--;
            if (ok) {
                g_afs_resv.dev_writes_ok++;
                g_afs_resv.dev_unflushed = 1;
            }
        } else if (bop == BLK_OP_FLUSH && ok) {
            g_afs_resv.dev_flushes_ok++;
            if (g_afs_resv.dev_inflight == 0) g_afs_resv.dev_unflushed = 0;
        }
        if (!ok) g_afs_resv.dev_failed = 1;
    } else if (g_afs_recover_id != 0 && resv_id == g_afs_recover_id) {
        if (bop == BLK_OP_WRITE) {
            if (g_afs_rec_dev_inflight) g_afs_rec_dev_inflight--;
            if (ok || reached_dev) g_afs_rec_dev_unflushed = 1;
        } else if (bop == BLK_OP_FLUSH && ok) {
            if (g_afs_rec_dev_inflight == 0) g_afs_rec_dev_unflushed = 0;
        }
        if (!ok && reached_dev) g_afs_rec_dev_failed = 1;
    }
}

/* Every write and flush this reservation admitted reached the device, completed successfully and left no unflushed
 * write, all observed by the kernel itself (frame_lock held). */
static int afs_resv_dev_durable_locked(void) {
    return g_afs_resv.writes_admitted > 0 && g_afs_resv.dev_writes_ok == g_afs_resv.writes_admitted &&
           g_afs_resv.flushes_admitted > 0 && g_afs_resv.dev_flushes_ok == g_afs_resv.flushes_admitted &&
           g_afs_resv.dev_inflight == 0 && !g_afs_resv.dev_unflushed && !g_afs_resv.dev_failed;
}

struct afs_fold {
    int apply;
    u32 cls, fhwm, sinks;
    int settle_frontier;
    u64 frontier_gen;
    u64 ks_attached_gen;
    int queue;     /* Files success reply to a client: retain the ticket for the receive-time recheck */
    int is_attach; /* V2.1 bootstrap OP_FS_ATTACH_KEYSTORE reply (disambiguated from OP_FS_DELETE 0x0107) */
};

/* Freeze: a delivery that would change the reserved writer's provenance is refused until END. */
static int afs_writer_frozen_locked(int dst_slot, const struct dom *dst, u32 hwm, u32 fhwm, u32 sinks) {
    if (!g_afs_resv.active || g_afs_resv.writer_slot != dst_slot || g_afs_resv.writer_gen != dst->dom_gen) return 0;
    return hwm > dst->dom_hwm || fhwm > dst->dom_fhwm || (dst->dom_sinks_ceil & sinks) != dst->dom_sinks_ceil;
}

/* Driver reply to Files: an ordinary CAP_ERR_OK write or flush reply is rejected unless that exact ticket has
 * verified kernel used-ring completion evidence; a recovery flush settles the frontier only on that evidence with
 * the device idle on the same driver generation and no orphaned request left. */
static i64 afs_driver_reply_gate_locked(const struct reply_ticket *t, u64 msg, struct afs_fold *fo) {
    u16 err = (u16)((msg >> 16) & 0xffffu);
    if (err == 0 && (t->opcode == OP_BLK_WRITE_4K || t->opcode == OP_BLK_FLUSH) &&
        (!t->afs_dev_issued || t->afs_dev_done != 1))
        return AOS_EPERM;
    if (t->afs_rflush && err == 0 && t->opcode == OP_BLK_FLUSH && ((msg >> 32) & 1ull) == 0 &&
        ((msg >> 33) & 0xfull) == OUTCOME_COMMITTED && t->afs_dev_issued && t->afs_dev_done == 1 &&
        capstone_blk_idle_locked(t->dst_dom_gen) && afs_count_tickets(TICKET_ORPHAN, DOM_FILES, DOM_BLK_DRV, 0) == 0 &&
        !g_afs_frontier_poison && !g_afs_cut1_mask) {
        fo->settle_frontier = 1;
        fo->frontier_gen = t->req_dom_gen;
    }
    return 0;
}

/* A committed mutation success: exactly the immutable reply END bound (opcode, length, payload, committed outcome). */
static int afs_bound_reply_ok(const struct reply_ticket *t, u64 msg, u64 moved_pa) {
    u16 plen = (u16)((msg >> 32) & 0xffffu);
    if (!t->afs_committed || !moved_pa || plen != t->afs_rep_len) return 0;
    const u8 *pg = pa_ptr(moved_pa);
    const struct cap_ipc_env *env = (const struct cap_ipc_env *)pg;
    return env->opcode == t->opcode && env->err_code == 0 && env->arg0 == OUTCOME_COMMITTED &&
           mem_eq(pg + 72, t->afs_rep, plen);
}

/* Gate of a reply send (frame_lock + permit_lock held) for Files replies to clients and driver replies to Files.
 * `desc` is the R8 policy descriptor, `moved_pa` the reply page. Fills `fo` with the provenance fold to apply at
 * commit. Returns 0 or AOS_*. */
static i64 afs_reply_gate_locked(unsigned d, int dst_slot, const struct dom *dst, const struct reply_ticket *t, u64 msg,
                                 u64 desc, u64 moved_pa, struct afs_fold *fo) {
    memset(fo, 0, sizeof *fo);
    u16 err = (u16)((msg >> 16) & 0xffffu);
    if (doms[d].dom_id == DOM_BLK_DRV && t->req_dom_id == DOM_FILES)
        return afs_driver_reply_gate_locked(t, msg, fo);
    if (doms[d].dom_id != DOM_FILES || t->dst_dom_id != DOM_FILES || t->req_dom_id == DOM_KERNEL) return 0;
    u16 op = t->opcode;
    if (err != 0) {
        if (desc != 0) return AOS_EINVAL; /* error envelopes carry no data, entries or policy */
        /* After a successful END only a non-clean lost acknowledgment may replace the bound success. */
        if (afs_is_mutator(op) && t->afs_committed &&
            (!moved_pa || ((const struct cap_ipc_env *)pa_ptr(moved_pa))->arg0 != OUTCOME_ISSUED_INDETERMINATE))
            return AOS_EPERM;
        return 0;
    }
    if (afs_is_v21_tpm_mode() && t->afs_attach && op == OP_FS_ATTACH_KEYSTORE && t->req_dom_id == DOM_INIT &&
        g_afs_ks_attach_gen != doms[d].dom_gen &&
        __atomic_load_n(&doms[d].ready_ver, __ATOMIC_SEQ_CST) == 0 &&
        __atomic_load_n(&doms[d].svc_ready, __ATOMIC_SEQ_CST) == 0) {
        if ((g_afs_fence_gen != 0 && g_afs_fence_gen == doms[d].dom_gen) ||
            __atomic_load_n(&g_afs_cut1_mask, __ATOMIC_ACQUIRE))
            return AOS_ESTALE;
        if (desc != 0) return AOS_EINVAL;
        /* Opus L-4: queue OP_FS_ATTACH_KEYSTORE reply for receive-time liveness & fence check. */
        fo->queue = 1;
        fo->is_attach = 1;
        fo->ks_attached_gen = doms[d].dom_gen;
        return 0;
    }
    if (__atomic_load_n(&doms[d].svc_ready, __ATOMIC_SEQ_CST) != 1 || afs_halted() ||
        (g_afs_fence_gen != 0 && g_afs_fence_gen == doms[d].dom_gen))
        return AOS_ESTALE;
    fo->queue = 1;
    if (afs_is_mutator(op)) return (desc == 0 && afs_bound_reply_ok(t, msg, moved_pa)) ? 0 : AOS_EPERM;
    if (op == OP_FS_PICKER_LIST) {
        if (desc != 0 || t->req_dom_id != DOM_DISPLAY || t->afs_sid != 2) return AOS_EINVAL;
        return t->afs_sep == g_space_epoch[2] ? 0 : AOS_ESTALE;
    }
    if (!afs_is_read(op)) return desc == 0 ? 0 : AOS_EINVAL;
    u32 cls = (u32)(desc & 3u), fgn = (u32)((desc >> 2) & 1u), sinks = (u32)((desc >> 8) & 63u);
    const struct cap_fs_grant_row *g = cap_fs_grant(t->req_dom_id, t->afs_sid);
    u32 need = afs_op_need(op);
    if (!(desc & AFS_DESC_VALID) || (u16)((desc >> 32) & 0xffffu) != op || (desc & 0x7fff0000ffffc0f8ull) != 0 || !g ||
        (g->op_mask & need) != need || (g->sink_mask & 1u) == 0 || cls > g->max_cls ||
        (sinks & ~(u32)g->sink_mask) != 0)
        return AOS_EINVAL;
    if (t->afs_sid < 1 || t->afs_sid > 3 || t->afs_sep != g_space_epoch[t->afs_sid] || t->afs_sgen != g_afs_store_gen)
        return AOS_ESTALE;
    if (afs_writer_frozen_locked(dst_slot, dst, cls, fgn ? cls : 0u, sinks)) return AOS_EAGAIN;
    fo->apply = 1;
    fo->cls = cls;
    fo->fhwm = fgn ? cls : 0u;
    fo->sinks = sinks;
    return 0;
}

/* NetBroker fetch replies to the kernel: a success is admitted only from the ready, unfenced Files generation. */
static i64 afs_kernel_reply_gate_locked(unsigned d, u64 msg) {
    if (((msg >> 16) & 0xffffu) != 0) return 0;
    if (__atomic_load_n(&doms[d].svc_ready, __ATOMIC_SEQ_CST) != 1 || afs_halted() ||
        (g_afs_fence_gen != 0 && g_afs_fence_gen == doms[d].dom_gen))
        return AOS_ESTALE;
    return 0;
}

/* Commits a gated send (prov_lock + frame_lock + permit_lock held): a queued read reply keeps its checked provenance
 * fold on its ticket, applied only when the caller receives it (a reply discarded at receipt never taints its
 * recipient), and a verified recovery flush settles the frontier. */
static void afs_commit_locked(struct reply_ticket *t, const struct afs_fold *fo) {
    AFS_HELD(prov_lock);
    AFS_HELD(frame_lock);
    AFS_HELD(permit_lock);
    if (fo->is_attach && t) t->afs_attach = 1;
    if (fo->apply && t) {
        t->afs_fold_apply = 1;
        t->afs_fold_cls = (u8)fo->cls;
        t->afs_fold_fhwm = (u8)fo->fhwm;
        t->afs_fold_sinks = (u8)fo->sinks;
    }
    if (fo->settle_frontier) {
        int fs = find_live_slot_by_dom_id(DOM_FILES);
        if (fs >= 0 && doms[fs].dom_gen == fo->frontier_gen && g_afs_fence_gen != fo->frontier_gen)
            g_afs_frontier_gen = fo->frontier_gen;
    }
    if (fo->ks_attached_gen) g_afs_ks_attach_gen = fo->ks_attached_gen;
}

/* Receive-time delivery recheck (prov_lock + frame_lock held) of the dequeued descriptor `desc` for domain d,
 * before any page is mapped: a driver storage completion (read / write / flush) to Files must come from the live
 * driver generation (a queued stamp alone is not authority; other driver replies keep the committed-reply guarantee).
 * A queued Files success reply is classified by its pinned ticket opcode (a reply word naming another opcode is
 * refused) and must still be inside its ticket deadline from the live, ready, unhalted Files generation that sent it;
 * a committed mutation also needs its END binding, grant and unchanged live provenance (else a non-clean lost
 * acknowledgment: committed work is never a clean refusal), reads and the picker their admission view (else a clean
 * CAP_ERR_STALE). A delivered read keeps its ticket queued with `*fold_ti` set so its provenance fold is applied
 * atomically inside the same prov_lock -> frame_lock transaction right after page mapping succeeds. Returns 0 to
 * deliver, else the synthetic page-less completion. */
static u64 afs_recv_gate_prov_framelocked(unsigned d, const u8 *desc, int *fold_ti) {
    AFS_HELD(prov_lock);
    AFS_HELD(frame_lock);
    AFS_HELD(sched_lock);
    u64 msg = g64(desc, 0), sgen = g64(desc, 16), tok = g64(desc, 24);
    u32 src = g32(desc, 8);
    u16 op = (u16)(msg & 0xffffu);
    u64 tag = (msg >> 48) & 0x3fffull;
    *fold_ti = -1;
    if (!(msg & IPC_MSG_IS_REPLY)) return 0;
    if (src == DOM_BLK_DRV && doms[d].dom_id == DOM_FILES && afs_is_dev_io(op)) /* storage completions only */
        return afs_live_blk_gen() == sgen ? 0 : afs_syn_msg(op, CAP_ERR_DEV_FAULT, OUTCOME_ISSUED_INDETERMINATE, tag);
    if (src != DOM_FILES) return 0;
    for (unsigned i = 0; i < REPLY_TICKET_CAP; ++i) {
        struct reply_ticket *t = &g_tickets[i];
        if (t->state != TICKET_QUEUED || t->reply_tok != tok || t->req_dom_id != doms[d].dom_id ||
            t->req_dom_gen != doms[d].dom_gen)
            continue;
        u16 top = t->opcode; /* pinned at admission; the IPC word is not authority */
        u64 now = clock_ns();
        int fs = find_live_slot_by_dom_id(DOM_FILES);
        int live = now <= t->expires_ns;
        int files_live = fs >= 0 && doms[fs].dom_gen == t->dst_dom_gen && t->dst_dom_gen == sgen;
        int is_attach = (t->afs_attach != 0);
        int open;
        if (is_attach) {
            /* Opus L-4: bootstrap OP_FS_ATTACH_KEYSTORE enforces Files liveness, Cut-1, and fence-gen check. */
            open = files_live && !__atomic_load_n(&g_afs_cut1_mask, __ATOMIC_ACQUIRE) &&
                   !(g_afs_fence_gen != 0 && g_afs_fence_gen == sgen);
        } else {
            open = files_live && __atomic_load_n(&doms[fs].svc_ready, __ATOMIC_SEQ_CST) == 1 &&
                   !capstone_afs_halted_schedlocked() && !(g_afs_fence_gen != 0 && g_afs_fence_gen == sgen);
        }
        int ok = op == top && live && open;
        if (is_attach) {
            /* Bootstrap OP_FS_ATTACH_KEYSTORE reply: liveness + fence + deadline verified above. */
        } else if (afs_is_mutator(top)) {
            const struct cap_fs_grant_row *g = cap_fs_grant(t->req_dom_id, t->afs_sid);
            u32 need = afs_op_need(top);
            ok = ok && t->afs_committed && g != 0 && (g->op_mask & need) == need &&
                 doms[d].dom_hwm == t->afs_hwm && doms[d].dom_fhwm == t->afs_fhwm &&
                 doms[d].dom_sinks_ceil == t->afs_sinks;
        } else if (top == OP_FS_PICKER_LIST) {
            ok = ok && t->afs_sep == g_space_epoch[2];
        } else if (afs_is_read(top)) {
            ok = ok && t->afs_sid >= 1 && t->afs_sid <= 3 && t->afs_sep == g_space_epoch[t->afs_sid] &&
                 t->afs_sgen == g_afs_store_gen;
        }
        if (ok && t->afs_fold_apply && afs_writer_frozen_locked((int)d, &doms[d], t->afs_fold_cls, t->afs_fold_fhwm,
                                                                t->afs_fold_sinks))
            ok = 0; /* never lands inside the reserved writer's frozen interval */
        if (ok && t->afs_fold_apply) {
            *fold_ti = (int)i; /* freed by afs_recv_fold_prov_framelocked once the fold is applied */
#ifdef CAPSTONE_W1_TESTS
            g_test_recv_held_bits = __atomic_load_n(&sched_lock, __ATOMIC_RELAXED) ? 1u : 0u;
            g_test_recv_seq_gate = __atomic_load_n(&g_test_sched_lock_seq, __ATOMIC_RELAXED);
#endif
            return 0;
        }
        t->state = TICKET_FREE;
        g_ticket_slot_ep[i]++;
        if (ok) return 0;
        if (!is_attach && afs_is_mutator(top))
            return afs_syn_msg(top, live ? CAP_ERR_DEV_FAULT : CAP_ERR_DEV_TIMEOUT, OUTCOME_ISSUED_INDETERMINATE, tag);
        return afs_syn_msg(top, CAP_ERR_STALE, OUTCOME_CLEAN_NONE, tag);
    }
    return 0;
}

/* Applies a delivered read reply's provenance fold to its receiving caller and frees the ticket atomically inside the
 * same prov_lock -> frame_lock critical section as page mapping (no concurrent egress check can observe pre-delivery
 * provenance after the page is mapped, and a failed map never invokes this). */
static void afs_recv_fold_prov_framelocked(unsigned d, int ti, u64 tok) {
    AFS_HELD(prov_lock);
    AFS_HELD(frame_lock);
    AFS_HELD(sched_lock);
    struct reply_ticket *t = &g_tickets[ti];
    if (t->state == TICKET_QUEUED && t->reply_tok == tok && t->afs_fold_apply) {
        if (dom_is_live_slot(d) && doms[d].dom_id == t->req_dom_id && doms[d].dom_gen == t->req_dom_gen)
            cap_merge_prov_locked(d, t->afs_fold_cls, t->afs_fold_fhwm, t->afs_fold_sinks);
        t->state = TICKET_FREE;
        g_ticket_slot_ep[ti]++;
    }
#ifdef CAPSTONE_W1_TESTS
    if (__atomic_load_n(&sched_lock, __ATOMIC_RELAXED)) g_test_recv_held_bits |= 4u;
    if (!capstone_afs_halted_schedlocked()) g_test_recv_held_bits |= 16u;
    g_test_recv_seq_fold = __atomic_load_n(&g_test_sched_lock_seq, __ATOMIC_RELAXED);
#endif
}

/* Timer expiry of a LIVE ticket and orphan expiry (frame_lock held). */
static void afs_ticket_expired_framelocked(struct reply_ticket *t) {
    if (t->afs_resv && g_afs_resv.active && g_afs_resv.rtok == t->reply_tok) afs_resv_authority_lost_framelocked();
}

/* Cut-2 Step 1 ticket disposition for a dying domain (frame_lock held). Returns 1 when the ticket was retained as an
 * orphaned device request of a dying Files generation. */
static int afs_reap_ticket_framelocked(struct reply_ticket *t, u32 dying_id) {
    if (t->afs_resv && g_afs_resv.active && g_afs_resv.rtok == t->reply_tok) afs_resv_authority_lost_framelocked();
    if (dying_id == DOM_FILES && t->state == TICKET_LIVE && t->dst_dom_id == DOM_BLK_DRV && afs_is_dev_io(t->opcode)) {
        t->state = TICKET_ORPHAN;
        return 1;
    }
    return 0;
}

/* Cut-2 Step 4 (frame_lock held): an unread request of the dying Files generation retired from the driver's ring never
 * reached the device, so its orphan is released instead of being drained or poisoning recovery. */
static void afs_unread_request_retired_framelocked(u32 dying_id, u64 dying_gen, u64 tok) {
    if (dying_id != DOM_FILES) return;
    for (unsigned i = 0; i < REPLY_TICKET_CAP; ++i) {
        struct reply_ticket *t = &g_tickets[i];
        if (t->state == TICKET_ORPHAN && t->reply_tok == tok && t->req_dom_id == DOM_FILES && t->req_dom_gen == dying_gen &&
            !t->afs_dev_issued) {
            t->state = TICKET_FREE;
            g_ticket_slot_ep[i]++;
        }
    }
}

/* Driver death drains the device (reset path): orphans of that driver generation retire and the poison clears. */
static void afs_blk_reset_framelocked(u64 blk_gen) {
    for (unsigned i = 0; i < REPLY_TICKET_CAP; ++i) {
        struct reply_ticket *t = &g_tickets[i];
        if (t->state == TICKET_ORPHAN && t->dst_dom_gen == blk_gen) {
            t->state = TICKET_FREE;
            g_ticket_slot_ep[i]++;
        }
    }
    g_afs_frontier_poison = 0;
}

/* Common reservation preconditions (frame_lock + permit_lock held): no fence or active reservation, a settled frontier,
 * a live driver and every affected Space even and reconciled. */
static i64 afs_resv_precheck_locked(u64 gen, u32 mask) {
    if (afs_halted() || g_afs_resv.active || !afs_frontier_ok(gen) || afs_live_blk_gen() == 0) return AOS_EBUSY;
    for (unsigned sid = 1; sid <= 3; ++sid)
        if ((mask & (1u << sid)) && ((g_space_epoch[sid] & 1ull) != 0 || g_space_needs_reconcile[sid])) return AOS_EBUSY;
    return 0;
}

/* Installs the reservation (frame_lock + permit_lock held): affected epochs become odd. */
static void afs_resv_install_locked(u64 gen, u32 mask, int ti, u64 rtok, int ws) {
    AFS_HELD(frame_lock);
    AFS_HELD(permit_lock);
    for (unsigned sid = 1; sid <= 3; ++sid)
        if (mask & (1u << sid)) {
            g_space_mut_owner_gen[sid] = gen;
            g_space_epoch[sid]++;
        }
    memset(&g_afs_resv, 0, sizeof g_afs_resv);
    g_afs_resv.active = 1;
    g_afs_resv.id = ++g_afs_next_resv_id;
    g_afs_resv.mask = mask;
    g_afs_resv.files_gen = gen;
    g_afs_resv.t_idx = ti;
    g_afs_resv.rtok = rtok;
    g_afs_resv.writer_slot = ws;
    g_afs_resv.writer_gen = ws >= 0 ? doms[ws].dom_gen : 0;
    g_afs_resv.base_gen = g_afs_store_gen;
    g_afs_resv.blk_gen = afs_live_blk_gen();
    if (ti >= 0) g_tickets[ti].afs_resv = 1;
}

/* SPACE_MUT_BEGIN, maintenance form (frame_lock + permit_lock held): mount repair and compaction carry no client
 * authority; a client mutation must reserve through SPACE_MUT_PLAN. */
static i64 afs_begin_locked(unsigned d, u32 mask, u64 aux) {
    if (aux != 0) return AOS_EINVAL;
    i64 pc = afs_resv_precheck_locked(doms[d].dom_gen, mask);
    if (pc != 0) return pc;
    afs_resv_install_locked(doms[d].dom_gen, mask, -1, 0, -1);
    return 0;
}

/* The writer still has NetBroker work or pending provenance in flight (frame_lock held): reserving now could let a
 * provenance merge land inside the frozen interval. */
static int afs_writer_busy_locked(int ws) {
    if (netbroker_dom_tx_active_locked(doms[ws].dom_id, doms[ws].dom_gen)) return 1;
    for (unsigned i = 0; i < REPLY_TICKET_CAP; ++i) {
        const struct reply_ticket *t = &g_tickets[i];
        if (t->state != TICKET_FREE && t->req_dom_id == doms[ws].dom_id && t->req_dom_gen == doms[ws].dom_gen &&
            (t->req_prov_pending || (t->state == TICKET_QUEUED && t->afs_fold_apply)))
            return 1; /* NetBroker pending provenance or a queued read reply whose fold lands at its receipt */
    }
    return 0;
}

/* Kernel revalidation of the plan's authorized policy transition against the live writer and the signed grant: no
 * write-down below the writer's class high-water mark, no class above the grant, sinks within both ceilings and
 * foreign origin sticky. Deletes and snapshot operations publish no object policy. */
static int afs_transition_ok(const struct afs_mut_plan *p, const struct dom *w, const struct cap_fs_grant_row *g) {
    if (p->opcode != OP_FS_CREATE && p->opcode != OP_FS_WRITE)
        return p->new_cls == 0 && p->new_fgn == 0 && p->new_sinks == 0;
    return p->new_cls <= 3 && p->new_cls >= w->dom_hwm && p->new_cls <= g->max_cls && p->new_fgn <= 1 &&
           (p->new_sinks & ~(w->dom_sinks_ceil & g->sink_mask & 63u)) == 0 && (w->dom_fhwm < 2 || p->new_fgn);
}

/* SPACE_MUT_PLAN (prov_lock + frame_lock + permit_lock held; `p` copied from Files): binds the live Space-3 mutation
 * ticket, its request digest, the base store generation, the signed grant row and version, the authorized transition
 * and the staged reply; revalidates writer liveness, deadline budget and provenance. */
static i64 afs_plan_locked(unsigned d, u32 mask, const struct afs_mut_plan *p) {
    AFS_HELD(prov_lock);
    u64 gen = doms[d].dom_gen;
    i64 pc = afs_resv_precheck_locked(gen, mask);
    if (pc != 0) return pc;
    int ti = -1;
    for (unsigned i = 0; i < REPLY_TICKET_CAP && ti < 0; ++i) {
        const struct reply_ticket *t = &g_tickets[i];
        if (t->state == TICKET_LIVE && p->rtok != 0 && t->reply_tok == p->rtok && t->dst_dom_id == DOM_FILES &&
            t->dst_dom_gen == gen)
            ti = (int)i;
    }
    if (ti < 0) return AOS_EREVOKED;
    const struct reply_ticket *t = &g_tickets[ti];
    if (t->afs_sid != 3 || mask != (1u << 3) || p->rep_len > sizeof p->rep || p->res0 || p->res1) return AOS_EINVAL;
    /* Opus L-2: reject already-committed or already-reserved tickets as stale. */
    if (!afs_is_mutator(t->opcode) || p->opcode != t->opcode || t->afs_committed || t->afs_resv) return AOS_ESTALE;
    const struct cap_fs_grant_row *g = cap_fs_grant(t->req_dom_id, 3);
    u32 need = afs_op_need(t->opcode);
    if (!g || (g->op_mask & need) != need) return AOS_EPERM;
    if (p->grant_ver != AFS_POLICY_VERSION || p->base_store_gen != g_afs_store_gen ||
        !mem_eq(p->base_root, g_afs_root3, 32))
        return AOS_ESTALE; /* built on a store generation or Space-3 root other than the committed one */
    int snap_op = t->opcode == OP_FS_SNAP_CREATE || t->opcode == OP_FS_SNAP_DELETE;
    if (mem_eq(p->new_root, p->base_root, 32) != snap_op) return AOS_EINVAL; /* only snapshot ops keep the root */
    if (!t->afs_req_digest_ok || !mem_eq(p->req_digest, t->afs_req_digest, 32)) return AOS_EINVAL;
    int ws = find_live_slot_by_dom_id(t->req_dom_id);
    if (ws < 0 || doms[ws].dom_gen != t->req_dom_gen) return AOS_ESTALE;
    if (clock_ns() + AFS_MIN_ISSUE_BUDGET_NS > t->expires_ns) return AOS_ESTALE;
#ifdef CAPSTONE_W1_TESTS
    if (g_test_afs_bump_writer) { /* writer provenance change racing publication */
        g_test_afs_bump_writer = 0;
        doms[ws].dom_hwm = (u32)t->afs_hwm + 1u;
    }
#endif
    if (doms[ws].dom_hwm != t->afs_hwm || doms[ws].dom_fhwm != t->afs_fhwm || doms[ws].dom_sinks_ceil != t->afs_sinks)
        return AOS_ESTALE; /* writer provenance changed since the admission snapshot Files authorized */
    if (!afs_transition_ok(p, &doms[ws], g)) return AOS_EPERM;
    if (afs_writer_busy_locked(ws)) return AOS_EBUSY;
    afs_resv_install_locked(gen, mask, ti, p->rtok, ws);
    g_afs_resv.opcode = p->opcode;
    g_afs_resv.rep_len = p->rep_len;
    memcpy(g_afs_resv.rep, p->rep, p->rep_len);
    memcpy(g_afs_resv.new_root, p->new_root, 32);
    return 0;
}

/* Decides whether END may install store generation `aux` (frame_lock + permit_lock held): 0 = clean abort allowed,
 * 1 = commit allowed, -1 = uncertain (fence). */
static int afs_end_verdict_locked(u64 aux) {
    if (aux == 0)
        return g_afs_resv.issued || g_afs_resv.writes_admitted || g_afs_resv.flushes_admitted ||
                       g_afs_resv.dev_inflight || g_afs_resv.dev_writes_ok || g_afs_resv.dev_flushes_ok
                   ? -1
                   : 0;
    if (!g_afs_resv.issued || g_afs_resv.prov_broken || g_afs_resv.canceled || afs_live_blk_gen() != g_afs_resv.blk_gen ||
        !afs_resv_dev_durable_locked())
        return -1; /* success needs the kernel's own used-ring evidence of durably completed device writes */
    if (g_afs_resv.rtok != 0)
        return (aux == g_afs_resv.base_gen + 1 && aux > g_afs_store_gen && afs_resv_authority_ok_locked(clock_ns())) ? 1
                                                                                                                  : -1;
    return aux >= g_afs_store_gen ? 1 : -1;
}

/* SPACE_MUT_END (frame_lock + permit_lock held): clean abort (aux 0, nothing issued) or commit of store generation aux
 * (base + 1 for a client plan, with the writer, ticket and deadline still live and the driver unchanged), atomically
 * installing the epochs and binding the exact staged success reply to the live mutation ticket. */
static i64 afs_end_locked(unsigned d, u32 mask, u64 aux) {
    AFS_HELD(frame_lock);
    AFS_HELD(permit_lock);
    u64 gen = doms[d].dom_gen;
    for (unsigned sid = 1; sid <= 3; ++sid)
        if ((mask & (1u << sid)) && (g_space_epoch[sid] & 1ull) == 0) return AOS_EINVAL;
    for (unsigned sid = 1; sid <= 3; ++sid)
        if ((mask & (1u << sid)) && (g_space_needs_reconcile[sid] || g_space_mut_owner_gen[sid] != gen)) return AOS_EPERM;
    if (afs_halted() || !g_afs_resv.active || g_afs_resv.files_gen != gen || g_afs_resv.mask != mask) return AOS_EPERM;
    int v = afs_end_verdict_locked(aux);
    if (v < 0) {
        afs_fence_latch_locked(gen);
        return AOS_EPERM;
    }
    for (unsigned sid = 1; sid <= 3; ++sid)
        if (mask & (1u << sid)) {
            g_space_mut_owner_gen[sid] = 0;
            g_space_epoch[sid]++;
        }
    int ti = g_afs_resv.t_idx;
    if (v == 1) {
        g_afs_store_gen = aux;
        if (g_afs_resv.rtok != 0) memcpy(g_afs_root3, g_afs_resv.new_root, 32);
        if (ti >= 0 && g_tickets[ti].state == TICKET_LIVE && g_tickets[ti].reply_tok == g_afs_resv.rtok) {
            g_tickets[ti].afs_committed = 1;
            g_tickets[ti].afs_rep_len = g_afs_resv.rep_len;
            memcpy(g_tickets[ti].afs_rep, g_afs_resv.rep, g_afs_resv.rep_len);
#ifdef CAPSTONE_W1_TESTS
            if (g_test_afs_expire_after_end) { /* post-END expiry: lost acknowledgment, never a clean refusal */
                g_test_afs_expire_after_end = 0;
                g_tickets[ti].expires_ns = 1;
            }
#endif
        }
    }
    if (ti >= 0) g_tickets[ti].afs_resv = 0;
    memset(&g_afs_resv, 0, sizeof g_afs_resv);
    g_afs_resv.t_idx = -1;
    return 0;
}

/* SPACE_MUT_RECOVER (frame_lock + permit_lock held): a replacement generation with a settled frontier stages recovery
 * of every marked Space; nothing reopens until its SYS_SVC_READY commits. */
static i64 afs_recover_locked(unsigned d, u32 mask) {
    AFS_HELD(frame_lock);
    AFS_HELD(permit_lock);
    u64 gen = doms[d].dom_gen;
    u32 need = 0;
    for (unsigned sid = 1; sid <= 3; ++sid)
        if (g_space_needs_reconcile[sid]) need |= 1u << sid;
    if (g_afs_fence_gen != 0 && g_afs_fence_gen == gen) return AOS_EPERM; /* a fenced generation never recovers */
    if (!g_afs_fence && need == 0) return AOS_EINVAL;
    if ((mask & need) != need) return AOS_EINVAL;
    if (!afs_frontier_ok(gen) || g_afs_cut1_mask) return AOS_EAGAIN;
    if (g_afs_recover_gen == gen || g_afs_rec_dev_inflight != 0 || g_afs_rec_dev_unflushed || g_afs_rec_dev_failed)
        return AOS_EBUSY;
    g_afs_recover_gen = gen;
    g_afs_recover_id = ++g_afs_next_resv_id;
    g_afs_rec_dev_inflight = 0;
    g_afs_rec_dev_unflushed = 0;
    g_afs_rec_dev_failed = 0;
    return 0;
}

/* Final SYS_SVC_READY transition for Files (frame_lock + permit_lock held; takes sched_lock, the lock Cut 1 raises
 * its halt under, so the two are serialized): refuses a pending Cut-1 halt, a fenced generation, an unsettled
 * frontier or an unstaged recovery; otherwise atomically reopens every marked Space, clears the fence and installs
 * store_gen and the mounted Space-3 root that the next client plan must be built on. A Cut 1 ordered after the commit
 * raises the halt again; the commit never clears the Cut-1 bit. */
static int afs_ready_commit_locked(unsigned d, u64 store_gen, const u8 root3[32]) {
    AFS_HELD(frame_lock);
    AFS_HELD(permit_lock);
    u64 gen = doms[d].dom_gen;
    u64 srf = spin_lock_irqsave(&sched_lock);
    int marked = g_afs_fence, ok = 1;
    for (unsigned sid = 1; sid <= 3; ++sid) marked |= g_space_needs_reconcile[sid];
    if (__atomic_load_n(&g_afs_cut1_mask, __ATOMIC_SEQ_CST) || (g_afs_fence_gen != 0 && g_afs_fence_gen == gen) ||
        !afs_frontier_ok(gen) || g_afs_resv.active)
        ok = 0;
    if (ok && marked &&
        (g_afs_recover_gen != gen || g_afs_rec_dev_inflight != 0 || g_afs_rec_dev_unflushed || g_afs_rec_dev_failed))
        ok = 0;
    if (ok && !marked && store_gen < g_afs_store_gen) ok = 0;
    if (ok) {
        for (unsigned sid = 1; sid <= 3; ++sid) {
            if ((g_space_epoch[sid] & 1ull) != 0) g_space_epoch[sid]++;
            g_space_needs_reconcile[sid] = 0;
            g_space_mut_owner_gen[sid] = 0;
        }
        __atomic_store_n(&g_afs_fence, 0, __ATOMIC_SEQ_CST);
        g_afs_recover_gen = 0;
        g_afs_recover_id = 0;
        g_afs_rec_dev_inflight = 0;
        g_afs_rec_dev_unflushed = 0;
        g_afs_rec_dev_failed = 0;
        g_afs_store_gen = store_gen;
        memcpy(g_afs_root3, root3, 32);
    }
    spin_unlock_irqrestore(&sched_lock, srf);
    return ok;
}

/* CAP32_OP_TICKET_PROV: copies the admission snapshot of a live client ticket addressed to this Files generation. */
static i64 afs_ticket_prov(unsigned d, u64 rtok, u64 out_va) {
    if (out_va < U_HEAP || out_va >= U_HEAP_END || sizeof(struct afs_ticket_prov) > U_HEAP_END - out_va) return AOS_EINVAL;
    struct afs_ticket_prov o;
    memset(&o, 0, sizeof o);
    i64 rc = AOS_EREVOKED;
    u64 rf = spin_lock_irqsave(&frame_lock);
    for (unsigned i = 0; i < REPLY_TICKET_CAP; ++i) {
        const struct reply_ticket *t = &g_tickets[i];
        if (t->state == TICKET_LIVE && t->reply_tok == rtok && rtok != 0 && t->dst_dom_id == DOM_FILES &&
            t->dst_dom_gen == doms[d].dom_gen) {
            o.caller_id = t->req_dom_id;
            o.space_id = t->afs_sid;
            o.caller_gen = t->req_dom_gen;
            o.dom_hwm = t->afs_hwm;
            o.dom_fhwm = t->afs_fhwm;
            o.dom_sinks_ceil = t->afs_sinks;
            o.space_epoch = t->afs_sep;
            o.store_gen = t->afs_sgen;
            o.grant_ver = AFS_POLICY_VERSION;
            rc = 0;
            break;
        }
    }
    spin_unlock_irqrestore(&frame_lock, rf);
    if (rc != 0) return rc;
    return dom_copy_to_user(d, out_va, &o, sizeof o) ? 0 : AOS_EFAULT;
}

/* CAP32_OP_POLICY_INFO: the signed AOSP1 / AOSBS1 digests verified at boot and the policy version. */
static i64 afs_policy_info(unsigned d, u64 out_va) {
    if (out_va < U_HEAP || out_va >= U_HEAP_END || sizeof(struct afs_policy_info) > U_HEAP_END - out_va) return AOS_EINVAL;
    struct afs_policy_info o;
    memset(&o, 0, sizeof o);
    o.version = AFS_POLICY_VERSION;
    o.grants = CAP_FS_GRANTS_LEN;
    memcpy(o.aosp1, g_afs_policy_aosp1, 32);
    memcpy(o.aosbs1, g_afs_policy_aosbs1, 32);
    return dom_copy_to_user(d, out_va, &o, sizeof o) ? 0 : AOS_EFAULT;
}

/* SYS_CAP32_OP Space-epoch family for Files (BEGIN / END / RECOVER / SNAPSHOT_SPACE_EPOCH / PLAN) under the strict
 * order prov_lock -> frame_lock -> permit_lock (BEGIN-side provenance revalidation reads the writer's labels). */
static i64 afs_space_op(unsigned d, u64 op, u64 arg, u64 aux) {
    u32 mask = afs_space_mask(arg);
    if (mask == 0 || (op == CAP32_OP_SNAPSHOT_SPACE_EPOCH && !(arg >= 1 && arg <= 3))) return AOS_EINVAL;
    struct afs_mut_plan plan;
    if (op == CAP32_OP_SPACE_MUT_PLAN &&
        (aux < U_HEAP || aux >= U_HEAP_END || sizeof plan > U_HEAP_END - aux || !dom_copy_from_user(d, &plan, aux, sizeof plan)))
        return AOS_EFAULT;
    spin_lock(&prov_lock);
    u64 rf = spin_lock_irqsave(&frame_lock);
    u64 prf = spin_lock_irqsave(&permit_lock);
    i64 ret = AOS_EINVAL;
    if (op == CAP32_OP_SNAPSHOT_SPACE_EPOCH) {
        if ((g_space_epoch[arg] & 1ull) != 0 || g_space_needs_reconcile[arg] || afs_halted()) ret = AOS_EAGAIN;
        else ret = (i64)g_space_epoch[arg];
    } else if (op == CAP32_OP_SPACE_MUT_BEGIN) {
        ret = afs_begin_locked(d, mask, aux);
    } else if (op == CAP32_OP_SPACE_MUT_PLAN) {
        ret = afs_plan_locked(d, mask, &plan);
    } else if (op == CAP32_OP_SPACE_MUT_END) {
        ret = afs_end_locked(d, mask, aux);
    } else {
        ret = afs_recover_locked(d, mask);
    }
    /* The legacy single-Space form returns the Space's new epoch on success. */
    if (ret == 0 && arg >= 1 && arg <= 3 && op != CAP32_OP_SPACE_MUT_RECOVER) ret = (i64)g_space_epoch[arg];
    spin_unlock_irqrestore(&permit_lock, prf);
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&prov_lock);
    return ret;
}

/* CAP32_OP_STORE_FENCE: Files latches the kernel store fence (frame_lock -> permit_lock). */
static i64 afs_store_fence_op(unsigned d) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    u64 prf = spin_lock_irqsave(&permit_lock);
    afs_fence_latch_locked(doms[d].dom_gen);
    spin_unlock_irqrestore(&permit_lock, prf);
    spin_unlock_irqrestore(&frame_lock, rf);
    return 0;
}

/* Section 2.2 kernel authority gate for Ring-3 DOM_FILES SYS_KEYSTORE_OP calls (strictly non-crypto reservation,
 * frontier, writer-authority and fence enforcement before entering kkeystore_syscall). */
static i64 afs_keystore_gate(unsigned d, u64 op) {
    if (op == KS_OP_AOSK_ABORT) return 0; /* aborting a pending tx is cleanup, even after fence */
    u64 rf = spin_lock_irqsave(&frame_lock);
    u64 gen = doms[d].dom_gen;
    i64 rc = 0;
    int fenced = (g_afs_fence_gen != 0 && g_afs_fence_gen == gen) ||
                 __atomic_load_n(&g_afs_cut1_mask, __ATOMIC_ACQUIRE) != 0;
    if (fenced) {
        rc = AOS_EPERM;
    } else if (op == KS_OP_AOSK_RESERVE || op == KS_OP_AOSK_STAGE_ROOT || op == KS_OP_AOSK_COMMIT) {
        int in_resv = g_afs_resv.active && g_afs_resv.files_gen == gen && !g_afs_resv.canceled &&
                      !g_afs_resv.prov_broken && !afs_halted();
        int in_recovery = g_afs_fence && g_afs_recover_gen == gen && !g_afs_cut1_mask;
        if (!afs_frontier_ok(gen) || (!in_resv && !in_recovery)) {
            rc = AOS_EPERM;
        } else if (in_resv && !afs_resv_authority_ok_locked(clock_ns())) {
            afs_resv_lost_locked(0);
            rc = AOS_EPERM;
        } else if (op == KS_OP_AOSK_STAGE_ROOT || op == KS_OP_AOSK_COMMIT) {
            if (in_resv && !afs_resv_dev_durable_locked())
                rc = AOS_EPERM;
            else if (in_recovery && (g_afs_rec_dev_inflight != 0 || g_afs_rec_dev_unflushed || g_afs_rec_dev_failed))
                rc = AOS_EPERM;
        }
    } else if (op == KS_OP_AOSK_GENESIS) {
        if (!afs_frontier_ok(gen) || (g_afs_fence && g_afs_recover_gen != gen)) rc = AOS_EPERM;
    }
    spin_unlock_irqrestore(&frame_lock, rf);
    return rc;
}

/* Verified boot: the canonical AOSP1 / AOSBS1 bytes hash to the signed AOSU1 digests and the generated views equal the
 * canonical bytes; the kernel then owns the grant snapshot it serves to Files. */
static void afs_boot_verify_policy(const u8 *d_aosp1, const u8 *d_aosbs1) {
    u8 h[32];
    if (cap_sha256(CAP_AOSP1_BYTES, (i64)sizeof CAP_AOSP1_BYTES, h, 32, cap_scratch, 512) != 0 || !mem_eq(h, d_aosp1, 32))
        boot_err("ERR_CORRUPT", "aosp1_bytes");
    if (cap_sha256(CAP_AOSBS1_BYTES, (i64)sizeof CAP_AOSBS1_BYTES, h, 32, cap_scratch, 512) != 0 ||
        !mem_eq(h, d_aosbs1, 32))
        boot_err("ERR_CORRUPT", "aosbs1_bytes");
    if (!cap_fs_aosp1_view_ok() || !cap_fs_aosbs1_view_ok()) boot_err("ERR_CORRUPT", "fs_policy_view");
    memcpy(g_afs_policy_aosp1, d_aosp1, 32);
    memcpy(g_afs_policy_aosbs1, d_aosbs1, 32);
    g_afs_resv.t_idx = -1;
}
