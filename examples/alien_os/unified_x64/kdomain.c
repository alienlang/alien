/* AlienOS unified x86-64 kernel: Ring-3 domains. Frame pools, fresh per-domain CR3 address spaces with
 * W^X user PTEs, static ELF64 loader, capability tables, moved-page IPC and Layer-0 SYSCALL trampoline
 * around MIR-verified Typed Alien-S leaves (kernel_emit.aln + capstone_kcore{,2,3}_leaves.aln). */
#include "kernel.h"

#define PT_OWNER 0xfe
#define ELF_PAGES ((U_ELF_HI - U_LO) / PG)

struct dom doms[ST_ND];
u8 objs[OBJS_LEN] __attribute__((aligned(64)));
u8 caps_all[ST_ND * CAPS_DOM] __attribute__((aligned(64)));
static u8 frame_meta[2 * (G_POOL_FRAMES / 8)];
u8 frame_owner[G_POOL_FRAMES];
static u8 dma_meta[2 * (G_DMA_USER_FRAMES / 8)];
u8 dma_owner[G_DMA_USER_FRAMES];
volatile u32 frame_lock;

static inline u8 *pa_ptr(u64 pa) { return (u8 *)(uintptr_t)pa; }
static inline u8 *caps_of(unsigned d) { return caps_all + d * CAPS_DOM; }
u8 *dom_pt(unsigned d) { return pa_ptr(doms[d].pt); }
static inline u64 read_cr2(void) {
    u64 v;
    __asm__ volatile("mov %%cr2, %0" : "=r"(v));
    return v;
}

/* ---- Frame & DMA pools (G_POOL / G_DMA_USER) ---- */
struct kpool {
    u8 *meta, *owner;
    i64 mlen, nf;
    u64 base;
};
static const struct kpool pools[2] = {
    {frame_meta, frame_owner, (i64)sizeof frame_meta, (i64)sizeof frame_owner, G_POOL},
    {dma_meta, dma_owner, (i64)sizeof dma_meta, (i64)sizeof dma_owner, G_DMA_USER},
};
static u64 pool_alloc_pa(int is_dma, u8 owner, int zero) {
    const struct kpool *p = &pools[is_dma];
    u64 rf = spin_lock_irqsave(&frame_lock);
    i64 res = kcore_leaf_pool_op(p->meta, p->mlen, p->owner, p->nf, 0, owner);
    spin_unlock_irqrestore(&frame_lock, rf);
    if (res < 0) return 0;
    u64 pa = p->base + (u64)(res & 0xffffffffull) * PG;
    if (zero && ((u64)res >> 32)) memset(pa_ptr(pa), 0, PG);
    return pa;
}
u64 frame_alloc(u8 owner) { return pool_alloc_pa(0, owner, 1); }
u64 frame_alloc_raw(u8 owner) { return pool_alloc_pa(0, owner, 0); }
u64 dma_alloc(unsigned d) { return pool_alloc_pa(1, (u8)(d + 1), 1); }

static void pool_free_locked(u64 pa, int is_dma) {
    const struct kpool *p = &pools[is_dma];
    i64 fid = kc3_pool_fid((i64)pa, is_dma);
    if (!is_dma && fid < 0) panic("frame_free outside the pool");
    if (kcore_leaf_pool_op(p->meta, p->mlen, p->owner, p->nf, 1, fid) != 0 && !is_dma) panic("phys_free_frame");
}
void frame_free_locked(u64 pa) { pool_free_locked(pa, 0); }
void dma_free_locked(u64 pa) { pool_free_locked(pa, 1); }
static void pool_free_pa(u64 pa, int is_dma) {
    if (!is_dma && kc3_pool_fid((i64)pa, 0) < 0) panic("frame_free outside the pool");
    memset(pa_ptr(pa), 0, PG);
    u64 rf = spin_lock_irqsave(&frame_lock);
    pool_free_locked(pa, is_dma);
    spin_unlock_irqrestore(&frame_lock, rf);
}
void frame_free(u64 pa) { pool_free_pa(pa, 0); }
void dma_free(u64 pa) { pool_free_pa(pa, 1); }
static int pool_owned(u64 pa, unsigned d, int is_dma) {
    const struct kpool *p = &pools[is_dma];
    i64 fid = kc3_pool_fid((i64)pa, is_dma);
    return fid >= 0 && kcore_leaf_pool_op(p->meta, p->mlen, p->owner, p->nf, 2, (i64)(((u64)d << 32) | (u64)fid)) == 1;
}

/* ---- Address spaces & ELF64 loader ---- */
int dom_as_create(unsigned d) {
    u64 *ptrs[4] = {&doms[d].pml4, &doms[d].pdpt, &doms[d].pd, &doms[d].pt};
    for (unsigned i = 0; i < 4; ++i)
        if (!(*ptrs[i] = frame_alloc(PT_OWNER))) return 0;
    u64 w[5] = {doms[d].pdpt, doms[d].pd, doms[d].pt, kernel_pdpt[0], kernel_pdpt[3]};
    memcpy(pa_ptr(doms[d].pml4), w, sizeof w);
    (void)kcore_leaf_as_wire_pt(pa_ptr(doms[d].pml4), PG, pa_ptr(doms[d].pdpt), PG, pa_ptr(doms[d].pd), PG);
    return (int)kc3_dom_helper((u8 *)doms, sizeof doms, st, ST_LEN, (i64)(2u | (d << 8)), (i64)pcid_on);
}
static void as_destroy(unsigned d) {
    for (int is_dma = 0; is_dma < 2; ++is_dma) {
        const struct kpool *p = &pools[is_dma];
        u64 batch[65] = {0};
        for (i64 n; (n = kcore_leaf_owner_detach_batch(p->owner, p->nf, (u8 *)batch, sizeof batch, (i64)p->base,
                                                       (i64)((d + 1u) | (0xfcu << 8)))) > 0;)
            for (i64 i = 0; i < n; ++i) pool_free_pa(batch[1 + i], is_dma);
    }
    u64 *ptrs[4] = {&doms[d].pml4, &doms[d].pdpt, &doms[d].pd, &doms[d].pt};
    for (unsigned i = 0; i < 4; ++i) {
        if (*ptrs[i]) frame_free(*ptrs[i]);
        *ptrs[i] = 0;
    }
}
i64 dom_map_fresh(unsigned d, u64 va, i64 flags) {
    u64 pa = frame_alloc((u8)(d + 1));
    if (!pa) return -13;
    if (upt_map(dom_pt(d), PG, (i64)va, (i64)pa, flags) != 0) {
        frame_free(pa);
        return -2;
    }
    __atomic_add_fetch(&doms[d].pages, 1, __ATOMIC_RELAXED);
    return 0;
}

_Static_assert(U_LO == 0x40000000ull && ELF_PAGES == 256 && G_POOL == 0x1000000ull && G_DMA_USER == 0x2044000ull,
               "ELF/pool window ABI mismatch with capstone_kcore{,3}_leaves.aln");
i64 dom_elf_plan(const u8 *img, u64 n, u64 *nload) {
    i64 ph = elf_hdr_check(img, (i64)n), r = 0;
    if (ph < 0) return ph;
    for (i64 i = 0; i < ph; ++i)
        if ((r = elf_phdr_check(img, (i64)n, i)) < 0) return r;
    u64 used[ELF_PAGES / 64];
    i64 nl = kcore_leaf_elf_plan_check(img, (i64)n, ph, (u8 *)used, sizeof used);
    if (nl < 0) return nl;
    *nload = (u64)nl;
    return 0;
}
i64 dom_elf_map(unsigned d, const u8 *img, u64 n) {
    i64 ph = elf_hdr_check(img, (i64)n);
    u64 it[8] = {0, 0, 0, 0, 0, 0, 0, (u64)ph};
    while (kc3_dom_elf_iter(img, (i64)n, (u8 *)it, sizeof it) == 1) {
        u64 pa = frame_alloc((u8)(d + 1));
        if (!pa) return -13;
        u64 seg[5] = {it[3], it[4], it[5], 0, it[6]};
        (void)kc2_elf_page_copy(img, (i64)n, pa_ptr(pa), PG, (const u8 *)seg, sizeof seg);
        if (upt_map(dom_pt(d), PG, (i64)it[6], (i64)pa, (i64)it[2]) != 0) {
            frame_free(pa);
            return -2;
        }
        __atomic_add_fetch(&doms[d].pages, 1, __ATOMIC_RELAXED);
    }
    return 0;
}

static int dom_copy_user(unsigned d, u64 va, u8 *buf, u64 len, int to_user) {
    if (va < U_LO || va >= U_HI || len > U_HI - va) return 0;
    for (u64 i = 0; i < len;) {
        u64 stp[3] = {va + i, len - i, (u64)to_user};
        if (!kc2_dom_copy_step(dom_pt(d), PG, (u8 *)stp, sizeof stp)) return 0;
        memcpy(to_user ? pa_ptr(stp[0]) : (buf + i), to_user ? (buf + i) : pa_ptr(stp[0]), stp[1]);
        i += stp[1];
    }
    return 1;
}
int dom_copy_from_user(unsigned d, void *dst, u64 va, u64 len) { return dom_copy_user(d, va, (u8 *)dst, len, 0); }
int dom_copy_to_user(unsigned d, u64 va, const void *src, u64 len) { return dom_copy_user(d, va, (u8 *)src, len, 1); }

/* ---- Domains ---- */
void dom_boot(void) {
    if (kc3_dom_caps_init(caps_all, sizeof caps_all, objs, OBJS_LEN, -1, 0) != 0) panic("kernel object table");
}
_Static_assert(CTX_BYTES == 176 && F_RDI == 9 && F_RSI == 10 && F_RDX == 11 && F_R9 == 6 && F_RFLAGS == 19 &&
                   SYS_YIELD == 14 && SYS_EXIT == 16 && SYS_IPC_RECV == 7 && SYS_IPC_WAIT == 8 &&
                   SYS_IRQ_WAIT == 17 && SYS_DOMAIN_KILL == 10 && AOS_ENOSYS == -38,
               "Trap frame / syscall ABI mismatch with capstone_kcore{,3}_leaves.aln");
void dom_ctx_reset(unsigned d) {
    u64 hw = ((xcr0_val & 4) ? AOS_HW_AVX : 0) | (xsave_mode ? AOS_HW_XSAVE : 0);
    if (kc3_dom_helper((u8 *)doms, sizeof doms, st, ST_LEN, (i64)(3u | (d << 8)), (i64)hw) != 0) panic("ctx_reset");
}
_Static_assert(sizeof(struct dom) == 1256 && offsetof(struct dom, pml4) == 0 && offsetof(struct dom, cr3) == 32 &&
                   offsetof(struct dom, entry) == 40 && offsetof(struct dom, arg) == 48 &&
                   offsetof(struct dom, used) == 72 && offsetof(struct dom, parent) == 76 &&
                   offsetof(struct dom, end) == 80 && offsetof(struct dom, exit_code) == 84 &&
                   offsetof(struct dom, move_slots) == 108 && offsetof(struct dom, move_pending) == 112 &&
                   offsetof(struct dom, pages) == 152 && offsetof(struct dom, dom_id) == 368 &&
                   offsetof(struct dom, role_kind) == 372 && offsetof(struct dom, untrusted) == 376 &&
                   offsetof(struct dom, ipc_closed) == 380 && offsetof(struct dom, ipc_in_flight) == 384 &&
                   offsetof(struct dom, ring_reserved) == 388 && offsetof(struct dom, svc_ready) == 392 &&
                   offsetof(struct dom, quarantined) == 396 && offsetof(struct dom, dom_gen) == 400 &&
                   offsetof(struct dom, ready_ver) == 408 && offsetof(struct dom, dom_hwm) == 424 &&
                   offsetof(struct dom, dom_fhwm) == 428 && offsetof(struct dom, dom_sinks_ceil) == 432 &&
                   offsetof(struct dom, inp_wait) == 436 && offsetof(struct dom, inp_deadline_ns) == 448 &&
                   offsetof(struct dom, ring32) == 456 && offsetof(struct dom, move_pa) == 984 &&
                   offsetof(struct dom, move_slot_state) == 1112 && offsetof(struct dom, move_slot_owner_gen) == 1128 &&
                   offsetof(struct percpu, cr3) == 40,
               "struct dom/percpu ABI mismatch with capstone_kcore{,2,3}_leaves.aln / capstone_kcap_leaves.aln");
_Static_assert(D_STATE == 0 && D_AFF == 4 && D_RUNS == 16 && D_PREEMPT == 24 && D_MIGR == 32 &&
                   D_CR3 == 40 && D_FVEC == 48 && D_FCR2 == 56 && D_FRIP == 64 && D_FERR == 72 && D_CTX == 80,
               "ST_DOM offsets ABI mismatch with capstone_kcore2_leaves.aln");
static int dom_alive_locked(unsigned t) {
    return kcore_leaf_dom_table_op((u8 *)doms, sizeof doms, st, ST_LEN, 3, (i64)t) == 1;
}
i64 dom_spawn(const u8 *img, u64 len, int parent, u32 capmask, u32 aff, const u64 arg[3], int peer) {
    u64 nload;
    i64 rc = dom_elf_plan(img, len, &nload);
    if (rc < 0) return rc;
    spin_lock(&sched_lock);
    i64 d = kcore_leaf_dom_table_op((u8 *)doms, sizeof doms, st, ST_LEN, 0, 0);
    spin_unlock(&sched_lock);
    if (d < 0) return d;
    rc = dom_as_create((unsigned)d) ? dom_elf_map((unsigned)d, img, len) : -13;
    for (u64 va = U_STACK_LO; rc == 0 && va < U_STACK_TOP; va += PG) rc = dom_map_fresh((unsigned)d, va, 1);
    if (rc == 0) {
        fpu_scrub((unsigned)d);
        u32 all = (1u << ncpu) - 1;
        spin_lock(&sched_lock);
        if (parent >= 0 && !dom_alive_locked((unsigned)parent)) {
            spin_unlock(&sched_lock);
            rc = -18;
        } else {
            if (kc3_dom_caps_init(caps_all, sizeof caps_all, objs, OBJS_LEN, (i64)((u64)d | ((u64)(i64)parent << 8)),
                                  (i64)((u64)capmask | ((u64)(i64)peer << 32))) != 0)
                panic("domain object retired");
            u32 eff_aff = (aff & all) ? (aff & all) : all;
            u64 hw = ((xcr0_val & 4) ? AOS_HW_AVX : 0) | (xsave_mode ? AOS_HW_XSAVE : 0);
            u64 ia[6] = {g64(img, 24), arg[0], arg[1], arg[2], (u64)d | ((u64)(u32)parent << 32), (u64)eff_aff | (hw << 32)};
            (void)kc2_dom_spawn_finish((u8 *)doms, sizeof doms, st, ST_LEN, (const u8 *)ia, sizeof ia);
            spin_unlock(&sched_lock);
            return d;
        }
    }
    as_destroy((unsigned)d);
    spin_lock(&sched_lock);
    doms[d].used = 0;
    spin_unlock(&sched_lock);
    return rc;
}
u64 *dom_user_word(unsigned d, u64 va) {
    i64 pa = upt_lookup(dom_pt(d), PG, (i64)(va & ~(PG - 1)), 0);
    return pa < 0 ? 0 : (u64 *)(uintptr_t)((u64)pa + (va & (PG - 1) & ~7ull));
}
int dom_map_shared(unsigned d, u64 phys) { return upt_map(dom_pt(d), PG, (i64)U_SHARED, (i64)phys, 0) == 0; }

static i64 dom_misc(unsigned op, unsigned d, u64 arg) {
    return kc2_dom_misc_op((u8 *)doms, sizeof doms, st, ST_LEN, (i64)(op | (d << 8)), (i64)arg);
}
static void dom_end_locked(unsigned d, int why, int code) {
    if (dom_misc(0u, d, (u64)(u32)why | ((u64)(u32)code << 32))) obj_revoke_all(objs, OBJS_LEN, OBJ_DOM(d));
}
void dom_irq_wake(int owner, unsigned which) {
    if (owner < 0 || owner >= ST_ND) return;
    spin_lock(&sched_lock);
    if (dom_misc(1u, (unsigned)owner, which)) sched_wake(st, ST_LEN, owner);
    spin_unlock(&sched_lock);
}
void dom_reap_all(void) {
    for (unsigned d = 0; d < ST_ND; ++d) {
        i64 rc = dom_misc(3u, d, 0);
        if (rc == 0) continue;
        dev_release(d);
        as_destroy(d);
        if (rc == 1 && obj_get_epoch(objs, OBJS_LEN, OBJ_DOM(d)) > 0) obj_revoke_all(objs, OBJS_LEN, OBJ_DOM(d));
        memset(caps_of(d), 0, CAPS_DOM);
        (void)dom_misc(4u, d, 0);
    }
}
void dom_report(unsigned d) {
    u64 dd = d;
    emit_fmt(3, doms, sizeof doms, st, ST_LEN, &dd, 8);
}

void domain_fault(u64 *f, u64 vec) {
    unsigned c = cpu_id();
    if (capstone_mode) {
        capstone_cut1_fault(f, c, vec);
        return;
    }
    u64 cr2 = read_cr2();
    spin_lock(&sched_lock);
    i64 d = (i64)g64(st, ST_CPU(c) + P_CUR);
    if (d >= 0) {
        u64 fm[4] = {(u64)d, vec, cr2, f[F_RIP]};
        (void)kc2_dom_fault_record((u8 *)doms, sizeof doms, dom_pt((unsigned)d), PG, (const u8 *)fm, sizeof fm);
        obj_revoke_all(objs, OBJS_LEN, OBJ_DOM(d));
    }
    fault_resched_locked(f, c, vec);
    spin_unlock(&sched_lock);
    stop_if_idle_now(c);
}

/* ---- Legacy syscall helpers ---- */
static i64 cap_obj_locked(unsigned d, u64 slot, i64 rights) {
    return (slot < CAP_SLOTS && cap_check(caps_of(d), CAPS_DOM, objs, OBJS_LEN, (i64)slot, rights) == 1)
               ? (i64)g64(caps_of(d), slot * 32)
               : -1;
}
static i64 sys_perm(unsigned d, u64 slot, unsigned kind, u64 arg) {
    u64 cs = slot < CAP_SLOTS ? slot : 255ull;
    spin_lock(&sched_lock);
    i64 r = kc3_dom_sys_perm(caps_all, sizeof caps_all, objs, OBJS_LEN,
                             (i64)(d | (cs << 8) | ((u64)kind << 16)), (i64)arg);
    spin_unlock(&sched_lock);
    return r;
}
static int switch_away(u64 *f, unsigned c) {
    resched_locked(f, c);
    spin_unlock(&sched_lock);
    stop_if_idle_now(c);
    return 1;
}
static int block_restart(unsigned d, unsigned c, u64 *f, u64 kind) {
    (void)dom_misc(5u, d, kind);
    f[F_RIP] -= 2;
    return switch_away(f, c);
}

static i64 sys_mem(unsigned d, u64 nr, u64 va, u64 n) {
    i64 bits = kcore_leaf_mem_check((i64)nr, (i64)va, (i64)n, 0);
    if (bits < 0) return bits;
    if (nr == SYS_MEM_ALLOC_PAGES) {
        for (u64 i = 0; i < n; ++i, va += PG)
            if (dom_map_fresh(d, va, 1) != 0) return i ? (i64)i : AOS_ENOMEM;
        return (i64)n;
    }
    u64 freed[32] = {va | ((u64)d << 4), n};
    spin_lock(&sched_lock);
    if (kcore_leaf_mem_check((i64)nr, (i64)va, (i64)n, (i64)doms[d].move_pending) < 0) {
        spin_unlock(&sched_lock);
        return AOS_EBUSY;
    }
    i64 wres = kc2_mem_unmap_walk(dom_pt(d), PG, frame_owner, sizeof frame_owner, (u8 *)freed, sizeof freed);
    u64 nf = (u64)(wres & 0xff), um = (u64)wres >> 8;
    for (u64 i = 0; i < n; ++i)
        if (um & (1ull << i)) invlpg(va + i * PG);
    (void)kc3_dom_unmap_acct((u8 *)doms, sizeof doms, (i64)(d | (nf << 8)), bits);
    spin_unlock(&sched_lock);
    for (u64 i = 0; i < nf; ++i) frame_free(freed[i]);
    return (i64)n;
}
static i64 sys_cap(unsigned d, u64 nr, u64 a, u64 b, u64 mask) {
    if (a >= CAP_SLOTS || (nr == SYS_CAP_DERIVE && b >= CAP_SLOTS)) return AOS_EPERM;
    spin_lock(&sched_lock);
    i64 r = kc3_sys_cap_run(caps_of(d), CAPS_DOM, objs, OBJS_LEN,
                            (i64)(d | (nr << 8) | (a << 16) | (b << 24)), (i64)mask);
    spin_unlock(&sched_lock);
    return r;
}
static i64 send_locked(unsigned d, u64 slot, u64 msg, u64 va) {
    i64 ti = kc3_dom_helper((u8 *)doms, sizeof doms, st, ST_LEN, 0, cap_obj_locked(d, slot, AOS_R_SEND));
    if (ti < 0) return AOS_EPERM;
    unsigned t = (unsigned)ti;
    struct dom *r = &doms[t];
    i64 kp = kcore_leaf_ipc_send_plan(r->ring, IPC_RING_LEN, (i64)va, r->move_slots, (i64)(t | ((u64)d << 32)));
    if (kp < 0) return kp;
    u32 slotk = 0;
    if (va) {
        unsigned k = (unsigned)kp;
        i64 pa = kc3_pt_tomb_owned(dom_pt(d), PG, frame_owner, sizeof frame_owner, (i64)d, (i64)va);
        if (pa < 0) return pa;
        if (kc3_pt_map_move(dom_pt(t), PG, dom_pt(d), PG, (i64)(va | ((u64)k << 32)), pa) != 0) return AOS_EBUSY;
        invlpg(va);
        slotk = (u32)kc3_dom_send_acct((u8 *)doms, sizeof doms, frame_owner, sizeof frame_owner,
                                       (i64)(d | (t << 8) | (k << 16)), pa);
    }
    if (ipc_ring_push(r->ring, IPC_RING_LEN, (i64)msg, d, t, slotk) != 0) panic("ipc ring");
    if (dom_misc(2u, t, 0)) sched_wake(st, ST_LEN, t);
    return 0;
}
i64 stage_spawn(u64 sector, u64 len, int parent, u32 capmask, u32 aff, const u64 arg[3], int peer) {
    static volatile u32 stage_busy;
    if (len < 64 || len > G_DMA_STAGE_LEN) return -15;
    if (__atomic_exchange_n(&stage_busy, 1, __ATOMIC_ACQUIRE)) return -19;
    i64 rc = blk_kernel_read(sector, (len + 511) & ~511ull) == 0 ? 0 : -16;
    if (rc == 0) rc = dom_spawn(pa_ptr(G_DMA_STAGE), len, parent, capmask, aff, arg, peer);
    __atomic_store_n(&stage_busy, 0, __ATOMIC_RELEASE);
    return rc;
}

int syscall_dispatch(u64 *f) {
    check_entry_flags();
    unsigned c = cpu_id();
    i64 di = (i64)g64(st, ST_CPU(c) + P_CUR);
    if (di < 0) panic("SYSCALL without a current domain");
    unsigned d = (unsigned)di;
    i64 act = kc3_sys_legacy_plan((u8 *)f, CTX_BYTES, (u8 *)percpu, sizeof percpu,
                                  (i64)(c | ((capstone_mode ? 1u : 0u) << 8)));
    if (act < 0) {
        if (capstone_mode) {
            capstone_cut1_fault(f, c, 13);
        } else {
            spin_lock(&sched_lock);
            dom_end_locked(d, END_GUARD, -1);
            switch_away(f, c);
        }
        ++percpu[c].sysret_slow;
        return 0;
    }
    if (act == 99) return capstone_syscall_dispatch(d, c, f);
    u64 nr = f[F_RAX], a = f[F_RDI], b = f[F_RSI], x = f[F_RDX];
    int sw = 0;
    if ((act >= 1 && act <= 6) || act == 10) {
        u64 sctx[25];
        memcpy(sctx, f, CTX_BYTES);
        sctx[22] = d | ((u64)act << 8);
        spin_lock(&sched_lock);
        i64 oid = act == 6 ? cap_obj_locked(d, a, AOS_R_KILL)
                  : act == 5 ? cap_obj_locked(d, a, AOS_R_USE)
                  : (act == 3 || act == 4) ? cap_obj_locked(d, a, AOS_R_RECV) : -1;
        sctx[23] = (u64)oid;
        sctx[24] = (act == 5 && (oid == 4 || oid == 5)) ? (u64)irq_take((unsigned)(oid - 4), d) : 0;
        i64 sa = kc3_dom_sched_act((u8 *)doms, sizeof doms, st, ST_LEN, (u8 *)sctx, sizeof sctx);
        memcpy(f, sctx, CTX_BYTES);
        if (sa == 1 || sa == 2) {
            if (sa == 2) dom_end_locked(d, END_EXIT, (int)a);
            sw = switch_away(f, c);
        } else if (sa == 3) {
            f[F_RAX] = (u64)send_locked(d, a, b, x);
            spin_unlock(&sched_lock);
        } else if (sa == 4) sw = block_restart(d, c, f, sctx[23]);
        else if (sa == 5) {
            unsigned t = (unsigned)sctx[23];
            dom_end_locked(t, END_KILLED, -1);
            if (sctx[24]) sw = switch_away(f, c);
            else {
                for (unsigned k = 0; k < ncpu; ++k)
                    if ((i64)g64(st, ST_CPU(k) + P_CUR) == (i64)t) kick_cpu(k);
                spin_unlock(&sched_lock);
                f[F_RAX] = 0;
            }
        } else spin_unlock(&sched_lock);
    } else if (act == 7) f[F_RAX] = (u64)sys_mem(d, nr, a, b);
    else if (act == 8) {
        i64 rc = sys_perm(d, a, 0, b);
        if (rc == 0) {
            u64 pa = dma_alloc(d);
            rc = !pa ? AOS_ENOMEM : upt_map(dom_pt(d), PG, (i64)b, (i64)pa, 1) != 0 ? (dma_free(pa), AOS_EBUSY) : 0;
            if (rc == 0) __atomic_add_fetch(&doms[d].pages, 1, __ATOMIC_RELAXED);
        }
        f[F_RAX] = (u64)rc;
    } else if (act == 9) f[F_RAX] = (u64)sys_cap(d, nr, a, b, x);
    else if (act == 11 || act == 12) {
        u64 av[3] = {f[F_R8], d, 0};
        i64 rc = sys_perm(d, a, 4, 0);
        if (rc == 0) {
            i64 sr = act == 11 ? (b != 0 ? AOS_EINVAL : dom_spawn(img_bench, (u64)(img_bench_end - img_bench), (int)d, (u32)x & 0xff, 0, av, -1))
                               : stage_spawn(b, x, (int)d, (u32)f[F_R10] & 0xff, 0, av, -1);
            rc = (act == 11 && b != 0) ? AOS_EINVAL : kc3_dom_helper((u8 *)doms, sizeof doms, st, ST_LEN, 4, sr);
        }
        f[F_RAX] = (u64)rc;
    } else if (act == 13) {
        i64 w = sys_perm(d, a, 2, 0);
        f[F_RAX] = (u64)(w < 0 ? w : nr == SYS_IRQ_REGISTER ? irq_register((unsigned)w, d) : irq_ack((unsigned)w, d));
    } else if (act == 14) f[F_RAX] = clock_ns();
    else if (act == 15) {
        char buf[256];
        i64 rc = sys_perm(d, a, 3, x);
        if (rc == 0) rc = dom_copy_from_user(d, buf, b, x) ? (i64)x : AOS_EFAULT;
        if (rc > 0) {
            spin_lock(&print_lock);
            uart_write(buf, (size_t)rc);
            spin_unlock(&print_lock);
        }
        f[F_RAX] = (u64)rc;
    } else if (act == 16) {
        u64 va = f[F_R10], phys = 0;
        i64 pr = sys_perm(d, a, 1, b);
        if (pr >= 0 && ((pr >> 8) & 2)) {
            i64 pa = upt_lookup(dom_pt(d), PG, (i64)va, (pr >> 10) & 1);
            if (pa < 0 || !pool_owned((u64)pa, d, 1)) pr = AOS_EFAULT;
            else phys = (u64)pa;
        }
        f[F_RAX] = (u64)(pr < 0 ? pr : dev_io(d, (u64)(pr & 255), b, x, phys));
    }
    u32 ds = __atomic_load_n((const u32 *)(st + ST_DOM(d) + D_STATE), __ATOMIC_ACQUIRE);
    i64 post = kc3_sys_legacy_post((const u8 *)f, CTX_BYTES, (u8 *)percpu, sizeof percpu,
                                   (i64)(c | (ds << 8) | ((unsigned)sw << 16)));
    if (post == 2) {
        spin_lock(&sched_lock);
        sw = switch_away(f, c);
        ++percpu[c].sysret_slow;
        return 0;
    }
    return (int)post;
}
