/* AlienOS unified x86-64 kernel: Ring-3 domains. Frame pools (Alien-S bitmap allocator), fresh per-domain CR3
 * address spaces with W^X user PTEs, the validated static ELF64 loader, attenuated capability tables over the
 * shared ObjectTable, linear moved-page IPC and the Layer-0 SYSCALL dispatcher (unified_abi.h). */
#include "kernel.h"

#define PT_OWNER 0xfe
#define USER_RFLAGS 0x8d5ull /* CF PF AF ZF SF OF; IF is forced on, TF/DF/AC/IOPL/NT are dropped */
#define ELF_PAGES ((U_ELF_HI - U_LO) / PG)

struct dom doms[ST_ND];
u8 objs[OBJS_LEN] __attribute__((aligned(64)));
u8 caps_all[ST_ND * CAPS_DOM] __attribute__((aligned(64)));
static u8 frame_meta[2 * (G_POOL_FRAMES / 8)];
u8 frame_owner[G_POOL_FRAMES];
static u8 dma_meta[2 * (G_DMA_USER_FRAMES / 8)];
u8 dma_owner[G_DMA_USER_FRAMES];
volatile u32 frame_lock;
static const struct {
    const u8 *lo, *hi;
} images[1] = {{img_bench, img_bench_end}};

static inline u8 *pa_ptr(u64 pa) { return (u8 *)(uintptr_t)pa; }
static inline u8 *caps_of(unsigned d) { return caps_all + d * CAPS_DOM; }
u8 *dom_pt(unsigned d) { return pa_ptr(doms[d].pt); }
static inline u64 read_cr2(void) {
    u64 v;
    __asm__ volatile("mov %%cr2, %0" : "=r"(v));
    return v;
}

/* ---- Frame pools: one bitmap per pool; fresh boot frames are OS-zeroed anonymous RAM,
 * reused frames are scrubbed on allocation and on release ---- */
static u64 pool_alloc_pa(u8 *meta, size_t mlen, u8 *owners, size_t nf, u64 base, u8 owner, int zero) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    i64 res = kcore_leaf_pool_op(meta, (i64)mlen, owners, (i64)nf, 0, owner);
    spin_unlock_irqrestore(&frame_lock, rf);
    if (res < 0) return 0;
    u64 pa = base + (u64)(res & 0xffffffffull) * PG;
    if (zero && ((u64)res >> 32)) memset(pa_ptr(pa), 0, PG);
    return pa;
}
u64 frame_alloc(u8 owner) {
    return pool_alloc_pa(frame_meta, sizeof frame_meta, frame_owner, sizeof frame_owner, G_POOL, owner, 1);
}
/* Allocates a frame without pre-zeroing; caller MUST initialize every byte [0, PG). */
u64 frame_alloc_raw(u8 owner) {
    return pool_alloc_pa(frame_meta, sizeof frame_meta, frame_owner, sizeof frame_owner, G_POOL, owner, 0);
}
void frame_free_locked(u64 pa) {
    if (pa < G_POOL || pa >= G_POOL + G_POOL_FRAMES * PG) panic("frame_free outside the pool");
    if (kcore_leaf_pool_op(frame_meta, sizeof frame_meta, frame_owner, sizeof frame_owner, 1,
                           (i64)((pa - G_POOL) / PG)) != 0)
        panic("phys_free_frame");
}
void frame_free(u64 pa) {
    if (pa < G_POOL || pa >= G_POOL + G_POOL_FRAMES * PG) panic("frame_free outside the pool");
    memset(pa_ptr(pa), 0, PG);
    u64 rf = spin_lock_irqsave(&frame_lock);
    frame_free_locked(pa);
    spin_unlock_irqrestore(&frame_lock, rf);
}
static int pool_owned_pa(u8 *meta, size_t mlen, u8 *owners, size_t nf, u64 base, u64 pa, unsigned d) {
    if (pa < base || pa >= base + nf * PG) return 0;
    return kcore_leaf_pool_op(meta, (i64)mlen, owners, (i64)nf, 2, (i64)(((u64)d << 32) | ((pa - base) / PG))) == 1;
}
static int frame_owned(u64 pa, unsigned d) {
    return pool_owned_pa(frame_meta, sizeof frame_meta, frame_owner, sizeof frame_owner, G_POOL, pa, d);
}
u64 dma_alloc(unsigned d) {
    return pool_alloc_pa(dma_meta, sizeof dma_meta, dma_owner, sizeof dma_owner, G_DMA_USER, (u8)(d + 1), 1);
}
static int dma_owned(u64 pa, unsigned d) {
    return pool_owned_pa(dma_meta, sizeof dma_meta, dma_owner, sizeof dma_owner, G_DMA_USER, pa, d);
}
void dma_free_locked(u64 pa) {
    (void)kcore_leaf_pool_op(dma_meta, sizeof dma_meta, dma_owner, sizeof dma_owner, 1, (i64)((pa - G_DMA_USER) / PG));
}
void dma_free(u64 pa) {
    memset(pa_ptr(pa), 0, PG);
    u64 rf = spin_lock_irqsave(&frame_lock);
    dma_free_locked(pa);
    spin_unlock_irqrestore(&frame_lock, rf);
}

/* ---- Address spaces: PML4 -> PDPT {[0] kernel (supervisor), [1] user PD, [3] MMIO (supervisor)} -> PT ---- */
int dom_as_create(unsigned d) {
    struct dom *m = &doms[d];
    m->pml4 = frame_alloc(PT_OWNER);
    m->pdpt = frame_alloc(PT_OWNER);
    m->pd = frame_alloc(PT_OWNER);
    m->pt = frame_alloc(PT_OWNER);
    if (!m->pml4 || !m->pdpt || !m->pd || !m->pt) return 0;
    u64 w[5] = {m->pdpt, m->pd, m->pt, kernel_pdpt[0], kernel_pdpt[3]};
    memcpy(pa_ptr(m->pml4), w, sizeof w);
    (void)kcore_leaf_as_wire_pt(pa_ptr(m->pml4), PG, pa_ptr(m->pdpt), PG, pa_ptr(m->pd), PG);
    m->cr3 = m->pml4 | (pcid_on ? d + 1 : 0);
    return 1;
}
static void as_destroy_pool(u8 *owners, size_t nf, u64 base, unsigned d, int is_dma) {
    u64 batch[65];
    batch[0] = 0;
    for (;;) {
        i64 n = kcore_leaf_owner_detach_batch(owners, (i64)nf, (u8 *)batch, sizeof batch, (i64)base,
                                              (i64)((d + 1u) | (0xfcu << 8)));
        if (n <= 0) break;
        for (i64 i = 0; i < n; ++i) {
            if (is_dma) dma_free(batch[1 + i]);
            else frame_free(batch[1 + i]);
        }
    }
}
static void as_destroy(unsigned d) {
    struct dom *m = &doms[d];
    as_destroy_pool(frame_owner, sizeof frame_owner, G_POOL, d, 0);
    as_destroy_pool(dma_owner, sizeof dma_owner, G_DMA_USER, d, 1);
    u64 tables[4] = {m->pml4, m->pdpt, m->pd, m->pt};
    for (unsigned i = 0; i < 4; ++i)
        if (tables[i]) frame_free(tables[i]);
    m->pml4 = m->pdpt = m->pd = m->pt = 0;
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

/* ---- Static ELF64 loader: header, per-segment policy, page overlap, and entry in Alien-S leaves ---- */
_Static_assert(U_LO == 0x40000000ull && ELF_PAGES == 256, "ELF window ABI mismatch with capstone_kcore_leaves.aln");
i64 dom_elf_plan(const u8 *img, u64 n, u64 *nload) {
    i64 ph = elf_hdr_check(img, (i64)n);
    if (ph < 0) return ph;
    for (i64 i = 0; i < ph; ++i) {
        i64 r = elf_phdr_check(img, (i64)n, i);
        if (r < 0) return r;
    }
    u64 used[ELF_PAGES / 64];
    i64 nl = kcore_leaf_elf_plan_check(img, (i64)n, ph, (u8 *)used, sizeof used);
    if (nl < 0) return nl;
    *nload = (u64)nl;
    return 0;
}
i64 dom_elf_map(unsigned d, const u8 *img, u64 n) {
    i64 ph = elf_hdr_check(img, (i64)n);
    u64 seg[5];
    for (i64 i = 0; i < ph; ++i) {
        if (elf_phdr_check(img, (i64)n, i) != 0 || kcore_leaf_elf_seg_info(img, (i64)n, i, (u8 *)seg, sizeof seg) != 0)
            continue;
        u64 fo = seg[0], va = seg[1], fsz = seg[2], msz = seg[3];
        for (u64 pg = va & ~(PG - 1); pg < va + msz; pg += PG) {
            u64 pa = frame_alloc((u8)(d + 1));
            if (!pa) return -13;
            u64 lo = pg > va ? pg : va, hi = pg + PG < va + fsz ? pg + PG : va + fsz;
            if (hi > lo) memcpy(pa_ptr(pa) + (lo - pg), img + fo + (lo - va), hi - lo);
            if (upt_map(dom_pt(d), PG, (i64)pg, (i64)pa, (i64)seg[4]) != 0) {
                frame_free(pa);
                return -2;
            }
            __atomic_add_fetch(&doms[d].pages, 1, __ATOMIC_RELAXED);
        }
    }
    return 0;
}
const char *spawn_reason(i64 rc) {
    static const char *const tbl[20] = {
        "unknown",          "bad-elf-identity", "w+x-segment",     "filesz>memsz",
        "truncated-image",  "segment-outside-user-window", "misaligned-segment", "bad-segment-flags",
        "unknown",          "not-et-exec",      "forbidden-segment-type", "overlapping-pt-load",
        "entry-not-executable", "out-of-frames", "no-free-domain", "image-too-large",
        "disk-read-failed", "no-pt-load",       "permission-denied", "staging-busy",
    };
    return (rc < 0 && -rc < 20) ? tbl[-rc] : "unknown";
}

static int dom_copy_user(unsigned d, u64 va, u8 *buf, u64 len, int to_user) {
    if (va < U_LO || va >= U_HI || len > U_HI - va) return 0;
    for (u64 i = 0; i < len;) {
        i64 pa = upt_lookup(dom_pt(d), PG, (i64)((va + i) & ~(PG - 1)), to_user);
        if (pa < 0) return 0;
        u64 o = (va + i) & (PG - 1), take = PG - o < len - i ? PG - o : len - i;
        if (to_user) memcpy(pa_ptr((u64)pa + o), buf + i, take);
        else memcpy(buf + i, pa_ptr((u64)pa + o), take);
        i += take;
    }
    return 1;
}
int dom_copy_from_user(unsigned d, void *dst, u64 va, u64 len) { return dom_copy_user(d, va, (u8 *)dst, len, 0); }
int dom_copy_to_user(unsigned d, u64 va, const void *src, u64 len) { return dom_copy_user(d, va, (u8 *)src, len, 1); }

/* ---- Domains ---- */
void dom_boot(void) {
    for (unsigned k = 0; k < 8; ++k)
        if (obj_init(objs, OBJS_LEN, k, 255, k) != 0) panic("kernel object table");
}
_Static_assert(CTX_BYTES == 176 && F_RDI == 9 && F_RSI == 10 && F_RDX == 11 && F_R9 == 6 && F_RFLAGS == 19,
               "Trap frame offsets ABI mismatch with capstone_kcore_leaves.aln");
void dom_ctx_reset(unsigned d) {
    u64 meta[5] = {
        doms[d].entry, doms[d].arg[0], doms[d].arg[1], doms[d].arg[2],
        ((xcr0_val & 4) ? AOS_HW_AVX : 0) | (xsave_mode ? AOS_HW_XSAVE : 0)
    };
    if (kcore_leaf_ctx_reset(st + ST_DOM(d) + D_CTX, CTX_BYTES, (const u8 *)meta, sizeof meta) != 0)
        panic("ctx_reset");
}
/* Mints the spawn-time CapTable: root rights for a shell spawn, attenuated copies (never GRANT) for a child. */
static void dom_caps(unsigned d, int parent, u32 capmask, int peer) {
    memset(caps_of(d), 0, CAPS_DOM);
    if (obj_init(objs, OBJS_LEN, OBJ_DOM(d), d, 8) != 0) panic("domain object retired");
    u64 ops[12][4];
    i64 n = kcore_leaf_dom_caps_plan((u8 *)ops, sizeof ops, d, parent, capmask, peer);
    for (i64 i = 0; i < n; ++i) {
        if (ops[i][0] == 0)
            cap_mint(caps_of((unsigned)ops[i][1]), CAPS_DOM, objs, OBJS_LEN, (i64)ops[i][2], (i64)ops[i][3]);
        else cap_grant(caps_all, sizeof caps_all, objs, OBJS_LEN, (i64)ops[i][2], (i64)ops[i][3]);
    }
}
_Static_assert(sizeof(struct dom) == 1256 && offsetof(struct dom, entry) == 40 && offsetof(struct dom, arg) == 48 &&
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
               "struct dom/percpu ABI mismatch with capstone_kcore_leaves.aln / capstone_kcap_leaves.aln");
static int dom_alive_locked(unsigned t) {
    return kcore_leaf_dom_table_op((u8 *)doms, sizeof doms, st, ST_LEN, 3, (i64)t) == 1;
}
/* Validates and loads `img` into a fresh domain; returns the domain index or a negative spawn_reason code. */
i64 dom_spawn(const u8 *img, u64 len, int parent, u32 capmask, u32 aff, const u64 arg[3], int peer) {
    u64 nload;
    i64 rc = dom_elf_plan(img, len, &nload);
    if (rc < 0) return rc;
    spin_lock(&sched_lock);
    i64 d = kcore_leaf_dom_table_op((u8 *)doms, sizeof doms, st, ST_LEN, 0, 0);
    spin_unlock(&sched_lock);
    if (d < 0) return d;
    struct dom *m = &doms[d];
    if (!dom_as_create((unsigned)d)) rc = -13;
    if (rc == 0) rc = dom_elf_map((unsigned)d, img, len);
    for (u64 va = U_STACK_LO; rc == 0 && va < U_STACK_TOP; va += PG) rc = dom_map_fresh((unsigned)d, va, 1);
    if (rc == 0) {
        u64 ia[4] = {g64(img, 24), arg[0], arg[1], arg[2]};
        (void)kcore_leaf_dom_init_legacy((u8 *)doms, sizeof doms, (const u8 *)ia, sizeof ia, d, parent);
        fpu_scrub((unsigned)d);
        u32 all = (1u << ncpu) - 1;
        spin_lock(&sched_lock);
        if (parent >= 0 && !dom_alive_locked((unsigned)parent)) {
            /* The parent was killed while this load slept (e.g. in blk_kernel_read): never spawn an orphan. */
            spin_unlock(&sched_lock);
            rc = -18;
        } else {
            dom_caps((unsigned)d, parent, capmask, peer);
            u32 eff_aff = (aff & all) ? (aff & all) : all;
            (void)kcore_leaf_dom_publish_st(st, ST_LEN, d, (i64)((u64)eff_aff | ((u64)DS_RUNNABLE << 32)), (i64)m->cr3);
            dom_ctx_reset((unsigned)d);
            spin_unlock(&sched_lock);
            return d;
        }
    }
    as_destroy((unsigned)d); /* slot stays reserved (used, DS_FREE) until its frames are released */
    spin_lock(&sched_lock);
    m->used = 0;
    spin_unlock(&sched_lock);
    return rc;
}
u64 *dom_user_word(unsigned d, u64 va) {
    i64 pa = upt_lookup(dom_pt(d), PG, (i64)(va & ~(PG - 1)), 0);
    return pa < 0 ? 0 : (u64 *)(uintptr_t)((u64)pa + (va & (PG - 1) & ~7ull));
}
int dom_map_shared(unsigned d, u64 phys) {
    return upt_map(dom_pt(d), PG, (i64)U_SHARED, (i64)phys, 0) == 0;
}
/* Ends domain `d` (exit, kill or guard), revoking every capability that names its endpoint; caller holds sched_lock. */
static void dom_end_locked(unsigned d, int why, int code) {
    if (!dom_alive_locked(d)) return;
    doms[d].end = why;
    doms[d].exit_code = code;
    sched_set(st, ST_LEN, d, DS_DEAD);
    obj_revoke_all(objs, OBJS_LEN, OBJ_DOM(d));
}
void dom_irq_wake(int owner, unsigned which) {
    if (owner < 0 || owner >= ST_ND) return;
    spin_lock(&sched_lock);
    if (doms[owner].irq_wait == (int)which + 1 && g32(st, ST_DOM(owner) + D_STATE) == DS_BLOCKED) {
        doms[owner].irq_wait = 0;
        sched_wake(st, ST_LEN, owner);
    }
    spin_unlock(&sched_lock);
}
void dom_reap_all(void) {
    for (unsigned d = 0; d < ST_ND; ++d) {
        if (!doms[d].used) continue;
        dev_release(d);
        as_destroy(d);
        if (obj_get_epoch(objs, OBJS_LEN, OBJ_DOM(d)) > 0 && g32(st, ST_DOM(d) + D_STATE) != DS_DEAD)
            obj_revoke_all(objs, OBJS_LEN, OBJ_DOM(d));
        memset(caps_of(d), 0, CAPS_DOM);
        memset(&doms[d], 0, sizeof doms[d]);
    }
}
void dom_report(unsigned d) {
    const u8 *e = st + ST_DOM(d);
    u32 s = g32(e, D_STATE);
    struct dom *m = &doms[d];
    print("dom=");
    num(d);
    if (m->end == END_EXIT) {
        print(" state=exited exit=");
        snum(m->exit_code);
    } else if (s == DS_FAULTED) {
        print(" state=faulted");
        kv("vec", g32(e, D_FVEC));
        kv("err", g64(e, D_FERR));
        print(" cr2=");
        hex(g64(e, D_FCR2));
        print(" rip=");
        hex(g64(e, D_FRIP));
        kv("moved", (u64)m->moved);
    } else if (m->end == END_GUARD) print(" state=guard reason=invalid-syscall-return");
    else if (m->end == END_KILLED) print(" state=killed");
    else print(" state=timeout");
    static const char *const rk[3] = {"runs", "preempts", "migr"};
    u64 rv[3] = {g64(e, D_RUNS), g64(e, D_PREEMPT), g64(e, D_MIGR)};
    for (unsigned i = 0; i < 3; ++i) kv(rk[i], rv[i]);
    print(" cpus=");
    hex(m->cpu_mask);
    kv("pages", m->pages);
    print("\n");
}

/* Ring-3 exception: record a moved-page tombstone hit as ERR_MOVED, then let sched_fault retire the domain. */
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
        doms[d].end = END_FAULT;
        doms[d].moved = vec == 14 && upt_lookup(dom_pt((unsigned)d), PG, (i64)(cr2 & ~(PG - 1)), 0) == -2;
        obj_revoke_all(objs, OBJS_LEN, OBJ_DOM(d));
    }
    fault_resched_locked(f, c, vec);
    spin_unlock(&sched_lock);
    stop_if_idle_now(c);
}

/* ---- Syscall helpers ---- */
/* Object id of a valid capability in `slot` of domain `d` holding `rights`, or -1. */
static i64 cap_obj_locked(unsigned d, u64 slot, i64 rights) {
    if (slot >= CAP_SLOTS || cap_check(caps_of(d), CAPS_DOM, objs, OBJS_LEN, (i64)slot, rights) != 1) return -1;
    return (i64)g64(caps_of(d), slot * 32);
}
static i64 cap_obj(unsigned d, u64 slot, i64 rights) {
    spin_lock(&sched_lock);
    i64 o = cap_obj_locked(d, slot, rights);
    spin_unlock(&sched_lock);
    return o;
}
static int switch_away(u64 *f, unsigned c) {
    resched_locked(f, c);
    spin_unlock(&sched_lock);
    stop_if_idle_now(c);
    return 0;
}
/* Heap alloc/unmap. Unmap runs under sched_lock so the U_MOVE PTEs, move_slots, move_pending and the page
 * counters are serialised with send_locked; a slot named by an undelivered IPC descriptor is AOS_EBUSY.
 * Frames are scrubbed and freed after the lock is dropped. */
static i64 sys_mem(unsigned d, u64 nr, u64 va, u64 n) {
    i64 bits = kcore_leaf_mem_check((i64)nr, (i64)va, (i64)n, 0);
    if (bits < 0) return bits;
    if (nr == SYS_MEM_ALLOC_PAGES) {
        for (u64 i = 0; i < n; ++i, va += PG)
            if (dom_map_fresh(d, va, 1) != 0) return i ? (i64)i : AOS_ENOMEM;
        return (i64)n;
    }
    u8 *pt = dom_pt(d);
    u64 freed[32], nf = 0;
    spin_lock(&sched_lock);
    if (kcore_leaf_mem_check((i64)nr, (i64)va, (i64)n, (i64)doms[d].move_pending) < 0) {
        spin_unlock(&sched_lock);
        return AOS_EBUSY;
    }
    for (u64 i = 0; i < n; ++i, va += PG) {
        i64 pa = upt_lookup(pt, PG, (i64)va, 0);
        if (pa == -2) p64(pt, ((va >> 12) & 511) * 8, 0); /* clear a moved-page tombstone */
        if (pa < 0) continue;
        tlb_unmap(pt, PG, (i64)va);
        invlpg(va); /* the caller's CR3 is live on this CPU only */
        if (frame_owned((u64)pa, d)) {
            freed[nf++] = (u64)pa;
            __atomic_sub_fetch(&doms[d].pages, 1, __ATOMIC_RELAXED);
        }
    }
    doms[d].move_slots &= ~(u32)bits;
    spin_unlock(&sched_lock);
    for (u64 i = 0; i < nf; ++i) frame_free(freed[i]);
    return (i64)n;
}
static i64 sys_dma(unsigned d, u64 slot, u64 va) {
    if (cap_obj(d, slot, AOS_R_USE) != OBJ_DMA) return AOS_EPERM;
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
static i64 sys_cap(unsigned d, u64 nr, u64 a, u64 b, u64 mask) {
    if (a >= CAP_SLOTS || (nr == SYS_CAP_DERIVE && b >= CAP_SLOTS)) return AOS_EPERM;
    u8 *caps = caps_of(d);
    spin_lock(&sched_lock);
    i64 oid = cap_obj_locked(d, a, 0);
    i64 r = kcore_leaf_cap_op_plan(caps, CAPS_DOM, oid, (i64)nr, (i64)(a | (b << 32)), (i64)mask);
    if (nr == SYS_CAP_DERIVE && r == 1) {
        r = cap_check(caps, CAPS_DOM, objs, OBJS_LEN, (i64)b, 0) == 0
                ? cap_derive(caps, CAPS_DOM, objs, OBJS_LEN, (i64)(a | (b << 32)), (i64)mask)
                : AOS_EPERM;
        if (r <= 0) r = AOS_EPERM;
    } else if (nr == SYS_CAP_REVOKE && r == 2) {
        if (oid == OBJ_DOM(d)) { /* owner revoke-all: every SEND cap to this endpoint dies, RECV is re-minted */
            r = obj_revoke_all(objs, OBJS_LEN, oid) > 0 ? 0 : AOS_EPERM;
            cap_mint(caps, CAPS_DOM, objs, OBJS_LEN, (i64)(CAP_SELF | ((u64)oid << 32)), AOS_R_USE | AOS_R_RECV);
        } else r = cap_revoke_slot(caps, CAPS_DOM, (i64)a);
    }
    spin_unlock(&sched_lock);
    return r;
}
/* Linear page move: the sender's PTE becomes a tombstone (later access faults as ERR_MOVED) before the
 * frame is published in a free U_MOVE slot of the receiver. Everything runs under sched_lock. */
static i64 send_locked(unsigned d, u64 slot, u64 msg, u64 va) {
    i64 oid = cap_obj_locked(d, slot, AOS_R_SEND);
    if (oid < OBJ_DOM(0) || oid >= OBJ_DOM(ST_ND)) return AOS_EPERM;
    unsigned t = (unsigned)(oid - OBJ_DOM(0));
    struct dom *r = &doms[t];
    if (!dom_alive_locked(t)) return AOS_EPERM;
    i64 kp = kcore_leaf_ipc_send_plan(r->ring, IPC_RING_LEN, (i64)va, r->move_slots, (i64)(t | ((u64)d << 32)));
    if (kp < 0) return kp;
    u32 slotk = 0;
    if (va) {
        unsigned k = (unsigned)kp;
        i64 pa = upt_lookup(dom_pt(d), PG, (i64)va, 1);
        if (pa == -2) return AOS_ERR_MOVED;
        if (pa < 0 || !frame_owned((u64)pa, d)) return AOS_EFAULT;
        i64 tva = (i64)(U_MOVE + k * PG);
        if (upt_lookup(dom_pt(t), PG, tva, 0) != -1) return AOS_EBUSY; /* the slot must be free */
        if (upt_tomb(dom_pt(d), PG, (i64)va) != pa) panic("upt_tomb");  /* d's own PT, looked up above */
        if (upt_map(dom_pt(t), PG, tva, pa, 1) != 0) { /* fail closed: restore the sender's heap mapping */
            p64(dom_pt(d), ((va >> 12) & 511) * 8, 0);
            if (upt_map(dom_pt(d), PG, (i64)va, pa, 1) != 0) panic("upt_map restore");
            return AOS_EBUSY;
        }
        invlpg(va);
        slotk = (u32)kcore_leaf_move_transfer((u8 *)doms, sizeof doms, frame_owner, sizeof frame_owner,
                                              (i64)(t | ((u64)d << 32)), (i64)(k | ((u64)pa << 16)));
        __atomic_sub_fetch(&doms[d].pages, 1, __ATOMIC_RELAXED);
        __atomic_add_fetch(&doms[t].pages, 1, __ATOMIC_RELAXED);
    }
    if (ipc_ring_push(r->ring, IPC_RING_LEN, (i64)msg, d, t, slotk) != 0) panic("ipc ring");
    if (r->ipc_wait && g32(st, ST_DOM(t) + D_STATE) == DS_BLOCKED) {
        r->ipc_wait = 0;
        sched_wake(st, ST_LEN, t);
    }
    return 0;
}
static int dom_block_restart_locked(unsigned d, unsigned c, u64 *f) {
    sched_set(st, ST_LEN, d, DS_BLOCKED);
    f[F_RIP] -= 2; /* re-execute SYSCALL (0f 05) on wake-up */
    return switch_away(f, c) + 1;
}
/* Receive (wait != 0 blocks with syscall restart). Returns 1 when the frame now holds another domain. */
static int sys_recv(unsigned d, unsigned c, u64 *f, int wait) {
    spin_lock(&sched_lock);
    if (!dom_alive_locked(d)) return switch_away(f, c) + 1; /* killed by another CPU: never block again */
    if (cap_obj_locked(d, f[F_RDI], AOS_R_RECV) != OBJ_DOM(d)) {
        spin_unlock(&sched_lock);
        f[F_RAX] = (u64)AOS_EPERM;
        return 0;
    }
    u8 out[24];
    if (ipc_take(doms[d].ring, IPC_RING_LEN, out, sizeof out) == 0) {
        u32 k = g32(out, 20);
        if (k) doms[d].move_pending &= ~(1u << (k - 1));
        f[F_RAX] = g64(out, 0);
        f[F_RDX] = g32(out, 8);
        f[F_R8] = k ? U_MOVE + (k - 1) * PG : 0;
        spin_unlock(&sched_lock);
        return 0;
    }
    if (!wait) {
        spin_unlock(&sched_lock);
        f[F_RAX] = (u64)AOS_EAGAIN;
        return 0;
    }
    doms[d].ipc_wait = 1;
    return dom_block_restart_locked(d, c, f);
}
static int sys_irq_wait(unsigned d, unsigned c, u64 *f) {
    spin_lock(&sched_lock);
    if (!dom_alive_locked(d)) return switch_away(f, c) + 1; /* killed by another CPU: never block again */
    i64 oid = cap_obj_locked(d, f[F_RDI], AOS_R_USE);
    if (oid != OBJ_IRQ_BLK && oid != OBJ_IRQ_NET) {
        spin_unlock(&sched_lock);
        f[F_RAX] = (u64)AOS_EPERM;
        return 0;
    }
    unsigned which = oid == OBJ_IRQ_NET;
    i64 n = irq_take(which, d);
    if (n != 0) {
        spin_unlock(&sched_lock);
        f[F_RAX] = (u64)n;
        return 0;
    }
    doms[d].irq_wait = (int)which + 1;
    return dom_block_restart_locked(d, c, f);
}
static i64 sys_console(unsigned d, u64 slot, u64 va, u64 n) {
    char buf[256];
    if (cap_obj(d, slot, AOS_R_USE) != OBJ_CONSOLE) return AOS_EPERM;
    if (n > sizeof buf) return AOS_EINVAL;
    if (!dom_copy_from_user(d, buf, va, n)) return AOS_EFAULT;
    spin_lock(&print_lock);
    uart_write(buf, n);
    spin_unlock(&print_lock);
    return (i64)n;
}
/* Reads an ELF image from VirtIO-Blk into the DMA staging buffer (IRQ-driven) and spawns it. The staging
 * buffer is try-locked: a concurrent loader gets -19 instead of spinning with interrupts disabled. */
i64 stage_spawn(u64 sector, u64 len, int parent, u32 capmask, u32 aff, const u64 arg[3], int peer) {
    static volatile u32 stage_busy;
    if (len < 64 || len > G_DMA_STAGE_LEN) return -15;
    if (__atomic_exchange_n(&stage_busy, 1, __ATOMIC_ACQUIRE)) return -19;
    i64 rc = blk_kernel_read(sector, (len + 511) & ~511ull) == 0 ? 0 : -16;
    if (rc == 0) rc = dom_spawn(pa_ptr(G_DMA_STAGE), len, parent, capmask, aff, arg, peer);
    __atomic_store_n(&stage_busy, 0, __ATOMIC_RELEASE);
    return rc;
}
static i64 sys_spawn(unsigned d, u64 *f, int from_disk) {
    if (cap_obj(d, f[F_RDI], AOS_R_USE) != OBJ_SPAWN) return AOS_EPERM;
    u64 arg[3] = {f[F_R8], (u64)d, 0};
    i64 rc;
    if (!from_disk) {
        if (f[F_RSI] >= sizeof images / sizeof images[0]) return AOS_EINVAL;
        u64 n = (u64)(images[f[F_RSI]].hi - images[f[F_RSI]].lo);
        rc = dom_spawn(images[f[F_RSI]].lo, n, (int)d, (u32)f[F_RDX] & 0xff, 0, arg, -1);
    } else rc = stage_spawn(f[F_RSI], f[F_RDX], (int)d, (u32)f[F_R10] & 0xff, 0, arg, -1);
    return kcore_leaf_sys_check(2, rc, 0, 0, 0);
}
static i64 sys_kill(unsigned d, unsigned c, u64 *f, int *switched) {
    spin_lock(&sched_lock);
    i64 oid = cap_obj_locked(d, f[F_RDI], AOS_R_KILL);
    if (oid < OBJ_DOM(0) || oid >= OBJ_DOM(ST_ND) || !dom_alive_locked((unsigned)(oid - OBJ_DOM(0)))) {
        spin_unlock(&sched_lock);
        return AOS_EPERM;
    }
    unsigned t = (unsigned)(oid - OBJ_DOM(0));
    dom_end_locked(t, END_KILLED, -1);
    if (t == d) {
        *switched = 1;
        return switch_away(f, c);
    }
    for (unsigned k = 0; k < ncpu; ++k)
        if ((i64)g64(st, ST_CPU(k) + P_CUR) == (i64)t) kick_cpu(k);
    spin_unlock(&sched_lock);
    return 0;
}
static i64 sys_io(unsigned d, u64 *f) {
    u64 op = f[F_RSI], va = f[F_R10], phys = 0;
    i64 oid = cap_obj(d, f[F_RDI], (op == BLK_OP_WRITE || op == NET_OP_TX) ? (AOS_R_USE | AOS_R_WRITE) : AOS_R_USE);
    i64 plan = kcore_leaf_sys_check(1, oid, (i64)op, 0, 0);
    if (plan < 0) return plan;
    if (plan & 2) {
        i64 pa = upt_lookup(dom_pt(d), PG, (i64)va, (plan >> 2) & 1);
        if (pa < 0 || !dma_owned((u64)pa, d)) return AOS_EFAULT;
        phys = (u64)pa;
    }
    return dev_io(d, (u64)oid, op, f[F_RDX], phys);
}
static i64 sys_irq_ctl(unsigned d, u64 nr, u64 slot) {
    i64 oid = cap_obj(d, slot, AOS_R_USE);
    if (oid != OBJ_IRQ_BLK && oid != OBJ_IRQ_NET) return AOS_EPERM;
    return nr == SYS_IRQ_REGISTER ? irq_register(oid == OBJ_IRQ_NET, d) : irq_ack(oid == OBJ_IRQ_NET, d);
}

/* SYSCALL entry from entry.S. Returns 1 for the SYSRETQ fast path (same domain, validated return state). */
int syscall_dispatch(u64 *f) {
    check_entry_flags();
    unsigned c = cpu_id();
    i64 d = (i64)g64(st, ST_CPU(c) + P_CUR);
    if (d < 0) panic("SYSCALL without a current domain");
    ++percpu[c].syscalls;
    f[F_RFLAGS] = (f[F_RFLAGS] & USER_RFLAGS) | 0x202;
    if (!sysret_ok(f)) { /* never SYSRET to (or even resume) a domain with an invalid return state */
        if (capstone_mode) {
            capstone_cut1_fault(f, c, 13);
            ++percpu[c].sysret_slow;
            return 0;
        }
        spin_lock(&sched_lock);
        dom_end_locked((unsigned)d, END_GUARD, -1);
        switch_away(f, c);
        ++percpu[c].sysret_slow;
        return 0;
    }
    if (capstone_mode) return capstone_syscall_dispatch((unsigned)d, c, f);
    u64 nr = f[F_RAX], a = f[F_RDI], b = f[F_RSI], x = f[F_RDX];
    int sw = 0;
    switch (nr) {
    case SYS_YIELD:
        f[F_RAX] = 0;
        spin_lock(&sched_lock);
        switch_away(f, c);
        sw = 1;
        break;
    case SYS_EXIT:
        spin_lock(&sched_lock);
        dom_end_locked((unsigned)d, END_EXIT, (int)a);
        switch_away(f, c);
        sw = 1;
        break;
    case SYS_IPC_RECV: sw = sys_recv((unsigned)d, c, f, 0); break;
    case SYS_IPC_WAIT: sw = sys_recv((unsigned)d, c, f, 1); break;
    case SYS_IRQ_WAIT: sw = sys_irq_wait((unsigned)d, c, f); break;
    case SYS_DOMAIN_KILL: {
        i64 r = sys_kill((unsigned)d, c, f, &sw);
        if (!sw) f[F_RAX] = (u64)r;
        break;
    }
    case SYS_MEM_ALLOC_PAGES:
    case SYS_MEM_UNMAP: f[F_RAX] = (u64)sys_mem((unsigned)d, nr, a, b); break;
    case SYS_DMA_ALLOC_PINNED: f[F_RAX] = (u64)sys_dma((unsigned)d, a, b); break;
    case SYS_CAP_DERIVE:
    case SYS_CAP_REVOKE:
    case SYS_CAP_INSPECT: f[F_RAX] = (u64)sys_cap((unsigned)d, nr, a, b, x); break;
    case SYS_IPC_SEND_MOVE:
        spin_lock(&sched_lock);
        f[F_RAX] = (u64)send_locked((unsigned)d, a, b, x);
        spin_unlock(&sched_lock);
        break;
    case SYS_DOMAIN_SPAWN: f[F_RAX] = (u64)sys_spawn((unsigned)d, f, 0); break;
    case SYS_DOMAIN_SPAWN_ELF: f[F_RAX] = (u64)sys_spawn((unsigned)d, f, 1); break;
    case SYS_IRQ_REGISTER:
    case SYS_IRQ_ACK: f[F_RAX] = (u64)sys_irq_ctl((unsigned)d, nr, a); break;
    case SYS_CLOCK_NS: f[F_RAX] = clock_ns(); break;
    case SYS_CONSOLE_WRITE: f[F_RAX] = (u64)sys_console((unsigned)d, a, b, x); break;
    case SYS_BLK_IO: f[F_RAX] = (u64)sys_io((unsigned)d, f); break;
    default: f[F_RAX] = (u64)AOS_ENOSYS; break;
    }
    if (sw == 0 && __atomic_load_n((const u32 *)(st + ST_DOM(d) + D_STATE), __ATOMIC_ACQUIRE) == DS_DEAD) {
        spin_lock(&sched_lock); /* killed by another CPU during the call: DEAD never reverts */
        sw = 1 + switch_away(f, c);
    }
    if (sw > 0 || !sysret_ok(f)) {
        ++percpu[c].sysret_slow;
        return 0;
    }
    ++percpu[c].sysret_fast;
    return 1;
}
