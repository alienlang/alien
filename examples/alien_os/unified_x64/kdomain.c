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
static u8 frame_bm[G_POOL_FRAMES / 8];
static u8 frame_touched[G_POOL_FRAMES / 8];
u8 frame_owner[G_POOL_FRAMES];
static u8 dma_bm[G_DMA_USER_FRAMES / 8];
static u8 dma_touched[G_DMA_USER_FRAMES / 8];
u8 dma_owner[G_DMA_USER_FRAMES];
volatile u32 frame_lock;
static const u8 root_rights[8] = {AOS_R_USE | AOS_R_WRITE, AOS_R_USE | AOS_R_GRANT, AOS_R_USE | AOS_R_WRITE,
                                  AOS_R_USE | AOS_R_WRITE, AOS_R_USE, AOS_R_USE, AOS_R_USE, AOS_R_USE};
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
u64 frame_alloc(u8 owner) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    i64 f = phys_alloc_frame(frame_bm, sizeof frame_bm);
    int was_touched = 0;
    if (f >= 0) {
        frame_owner[f] = owner;
        was_touched = (frame_touched[(u64)f >> 3] >> ((u64)f & 7u)) & 1;
        frame_touched[(u64)f >> 3] |= (u8)(1u << ((u64)f & 7u));
    }
    spin_unlock_irqrestore(&frame_lock, rf);
    if (f < 0) return 0;
    u64 pa = G_POOL + (u64)f * PG;
    if (was_touched) memset(pa_ptr(pa), 0, PG);
    return pa;
}
/* Allocates a frame without pre-zeroing; caller MUST initialize every byte [0, PG). */
u64 frame_alloc_raw(u8 owner) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    i64 f = phys_alloc_frame(frame_bm, sizeof frame_bm);
    if (f >= 0) {
        frame_owner[f] = owner;
        frame_touched[(u64)f >> 3] |= (u8)(1u << ((u64)f & 7u));
    }
    spin_unlock_irqrestore(&frame_lock, rf);
    if (f < 0) return 0;
    return G_POOL + (u64)f * PG;
}
void frame_free_locked(u64 pa) {
    if (pa < G_POOL || pa >= G_POOL + G_POOL_FRAMES * PG) panic("frame_free outside the pool");
    u64 f = (pa - G_POOL) / PG;
    frame_owner[f] = 0;
    if (phys_free_frame(frame_bm, sizeof frame_bm, (i64)f) != 0) panic("phys_free_frame");
}
void frame_free(u64 pa) {
    if (pa < G_POOL || pa >= G_POOL + G_POOL_FRAMES * PG) panic("frame_free outside the pool");
    memset(pa_ptr(pa), 0, PG);
    u64 rf = spin_lock_irqsave(&frame_lock);
    frame_free_locked(pa);
    spin_unlock_irqrestore(&frame_lock, rf);
}
static int frame_owned(u64 pa, unsigned d) {
    return pa >= G_POOL && pa < G_POOL + G_POOL_FRAMES * PG && frame_owner[(pa - G_POOL) / PG] == d + 1;
}
u64 dma_alloc(unsigned d) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    i64 f = phys_alloc_frame(dma_bm, sizeof dma_bm);
    int was_touched = 0;
    if (f >= 0) {
        dma_owner[f] = (u8)(d + 1);
        was_touched = (dma_touched[(u64)f >> 3] >> ((u64)f & 7u)) & 1;
        dma_touched[(u64)f >> 3] |= (u8)(1u << ((u64)f & 7u));
    }
    spin_unlock_irqrestore(&frame_lock, rf);
    if (f < 0) return 0;
    u64 pa = G_DMA_USER + (u64)f * PG;
    if (was_touched) memset(pa_ptr(pa), 0, PG);
    return pa;
}
static int dma_owned(u64 pa, unsigned d) {
    return pa >= G_DMA_USER && pa < G_DMA_USER + G_DMA_USER_FRAMES * PG && dma_owner[(pa - G_DMA_USER) / PG] == d + 1;
}
void dma_free_locked(u64 pa) {
    u64 f = (pa - G_DMA_USER) / PG;
    dma_owner[f] = 0;
    phys_free_frame(dma_bm, sizeof dma_bm, (i64)f);
}
void dma_free(u64 pa) {
    memset(pa_ptr(pa), 0, PG);
    u64 rf = spin_lock_irqsave(&frame_lock);
    dma_free_locked(pa);
    spin_unlock_irqrestore(&frame_lock, rf);
}

/* ---- Address spaces: PML4 -> PDPT {[0] kernel (supervisor), [1] user PD, [3] MMIO (supervisor)} -> PT ---- */
static int as_create(unsigned d) {
    struct dom *m = &doms[d];
    m->pml4 = frame_alloc(PT_OWNER);
    m->pdpt = frame_alloc(PT_OWNER);
    m->pd = frame_alloc(PT_OWNER);
    m->pt = frame_alloc(PT_OWNER);
    if (!m->pml4 || !m->pdpt || !m->pd || !m->pt) return 0;
    p64(pa_ptr(m->pml4), 0, m->pdpt | 7);
    p64(pa_ptr(m->pdpt), 0, kernel_pdpt[0]);
    p64(pa_ptr(m->pdpt), 8, m->pd | 7);
    p64(pa_ptr(m->pdpt), 24, kernel_pdpt[3]);
    p64(pa_ptr(m->pd), 0, m->pt | 7);
    m->cr3 = m->pml4 | (pcid_on ? d + 1 : 0);
    return 1;
}
static void as_destroy(unsigned d) {
    struct dom *m = &doms[d];
    if (m->pt) {
        u8 *pt = pa_ptr(m->pt);
        for (u64 i = 0; i < 512; ++i) {
            u64 e = g64(pt, i * 8), pa = e & 0x000ffffffffff000ull;
            if (!(e & 1)) continue;
            if (frame_owned(pa, d)) frame_free(pa);
            else if (dma_owned(pa, d)) dma_free(pa);
        }
    }
    for (u64 f = 0; f < G_POOL_FRAMES; ++f)
        if (frame_owner[f] == d + 1) frame_free(G_POOL + f * PG);
    for (u64 f = 0; f < G_DMA_USER_FRAMES; ++f)
        if (dma_owner[f] == d + 1) dma_free(G_DMA_USER + f * PG);
    u64 tables[4] = {m->pml4, m->pdpt, m->pd, m->pt};
    for (unsigned i = 0; i < 4; ++i)
        if (tables[i]) frame_free(tables[i]);
    m->pml4 = m->pdpt = m->pd = m->pt = 0;
}
static i64 map_fresh(unsigned d, u64 va, i64 flags) {
    u64 pa = frame_alloc((u8)(d + 1));
    if (!pa) return -13;
    if (upt_map(dom_pt(d), PG, (i64)va, (i64)pa, flags) != 0) {
        frame_free(pa);
        return -2;
    }
    __atomic_add_fetch(&doms[d].pages, 1, __ATOMIC_RELAXED);
    return 0;
}

/* ---- Static ELF64 loader: header and per-segment policy in Alien-S leaves, page overlap and entry here ---- */
static i64 elf_plan(const u8 *img, u64 n, u64 *nload) {
    i64 ph = elf_hdr_check(img, (i64)n);
    if (ph < 0) return ph;
    u64 entry = g64(img, 24), phoff = g64(img, 32), used[ELF_PAGES / 64] = {0};
    int entry_ok = 0;
    *nload = 0;
    for (i64 i = 0; i < ph; ++i) {
        i64 r = elf_phdr_check(img, (i64)n, i);
        if (r < 0) return r;
        if (r == 1) continue;
        u64 off = phoff + (u64)i * 56, va = g64(img, off + 16), fsz = g64(img, off + 32), msz = g64(img, off + 40);
        for (u64 pg = va & ~(PG - 1); pg < va + msz; pg += PG) {
            u64 k = (pg - U_LO) / PG;
            if (used[k / 64] & (1ull << (k % 64))) return -11;
            used[k / 64] |= 1ull << (k % 64);
        }
        if ((g32(img, off + 4) & 1) && entry >= va && entry - va < fsz) entry_ok = 1;
        ++*nload;
    }
    if (!*nload) return -17;
    return entry_ok ? 0 : -12;
}
static i64 elf_map(unsigned d, const u8 *img, u64 n) {
    u64 phoff = g64(img, 32);
    i64 ph = elf_hdr_check(img, (i64)n);
    for (i64 i = 0; i < ph; ++i) {
        if (elf_phdr_check(img, (i64)n, i) != 0) continue;
        u64 off = phoff + (u64)i * 56, fl = g32(img, off + 4), fo = g64(img, off + 8), va = g64(img, off + 16);
        u64 fsz = g64(img, off + 32), msz = g64(img, off + 40);
        for (u64 pg = va & ~(PG - 1); pg < va + msz; pg += PG) {
            u64 pa = frame_alloc((u8)(d + 1));
            if (!pa) return -13;
            u64 lo = pg > va ? pg : va, hi = pg + PG < va + fsz ? pg + PG : va + fsz;
            if (hi > lo) memcpy(pa_ptr(pa) + (lo - pg), img + fo + (lo - va), hi - lo);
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
const char *spawn_reason(i64 rc) {
    if (rc == -19) return "staging-busy";
    switch (rc) {
    case -1: return "bad-elf-identity";
    case -2: return "w+x-segment";
    case -3: return "filesz>memsz";
    case -4: return "truncated-image";
    case -5: return "segment-outside-user-window";
    case -6: return "misaligned-segment";
    case -7: return "bad-segment-flags";
    case -9: return "not-et-exec";
    case -10: return "forbidden-segment-type";
    case -11: return "overlapping-pt-load";
    case -12: return "entry-not-executable";
    case -13: return "out-of-frames";
    case -14: return "no-free-domain";
    case -15: return "image-too-large";
    case -16: return "disk-read-failed";
    case -17: return "no-pt-load";
    case -18: return "permission-denied";
    default: return "unknown";
    }
}

int dom_as_create(unsigned d) { return as_create(d); }
i64 dom_map_fresh(unsigned d, u64 va, i64 flags) { return map_fresh(d, va, flags); }
i64 dom_elf_plan(const u8 *img, u64 n, u64 *nload) { return elf_plan(img, n, nload); }
i64 dom_elf_map(unsigned d, const u8 *img, u64 n) { return elf_map(d, img, n); }
int dom_copy_from_user(unsigned d, void *dst, u64 va, u64 len) {
    u8 *out = (u8 *)dst;
    if (va < U_LO || va >= U_HI || len > U_HI - va) return 0;
    for (u64 i = 0; i < len;) {
        i64 pa = upt_lookup(dom_pt(d), PG, (i64)((va + i) & ~(PG - 1)), 0);
        if (pa < 0) return 0;
        u64 o = (va + i) & (PG - 1), take = PG - o < len - i ? PG - o : len - i;
        memcpy(out + i, pa_ptr((u64)pa + o), take);
        i += take;
    }
    return 1;
}
int dom_copy_to_user(unsigned d, u64 va, const void *src, u64 len) {
    const u8 *in = (const u8 *)src;
    if (va < U_LO || va >= U_HI || len > U_HI - va) return 0;
    for (u64 i = 0; i < len;) {
        i64 pa = upt_lookup(dom_pt(d), PG, (i64)((va + i) & ~(PG - 1)), 1);
        if (pa < 0) return 0;
        u64 o = (va + i) & (PG - 1), take = PG - o < len - i ? PG - o : len - i;
        memcpy(pa_ptr((u64)pa + o), in + i, take);
        i += take;
    }
    return 1;
}

/* ---- Domains ---- */
void dom_boot(void) {
    for (unsigned k = 0; k < 8; ++k)
        if (obj_init(objs, OBJS_LEN, k, 255, k) != 0) panic("kernel object table");
}
void dom_ctx_reset(unsigned d) {
    u8 *c = st + ST_DOM(d) + D_CTX;
    u64 *f = (u64 *)c;
    memset(c, 0, CTX_BYTES);
    f[F_RIP] = doms[d].entry;
    f[F_CS] = USEL_CODE;
    f[F_RFLAGS] = 0x202;
    f[F_RSP] = U_STACK_TOP;
    f[F_SS] = USEL_DATA;
    f[F_RDI] = doms[d].arg[0];
    f[F_RSI] = doms[d].arg[1];
    f[F_RDX] = doms[d].arg[2];
    f[F_R9] = ((xcr0_val & 4) ? AOS_HW_AVX : 0) | (xsave_mode ? AOS_HW_XSAVE : 0);
}
/* Mints the spawn-time CapTable: root rights for a shell spawn, attenuated copies (never GRANT) for a child. */
static void dom_caps(unsigned d, int parent, u32 capmask, int peer) {
    u8 *caps = caps_of(d);
    memset(caps, 0, CAPS_DOM);
    for (unsigned k = 0; k < 8; ++k) {
        if (!(capmask & (1u << k))) continue;
        if (parent < 0) cap_mint(caps, CAPS_DOM, objs, OBJS_LEN, (i64)(k | ((u64)k << 32)), root_rights[k]);
        else cap_grant(caps_all, sizeof caps_all, objs, OBJS_LEN, (i64)(k | ((u64)parent << 8) | ((u64)d << 16)), -1);
    }
    if (obj_init(objs, OBJS_LEN, OBJ_DOM(d), d, 8) != 0) panic("domain object retired");
    cap_mint(caps, CAPS_DOM, objs, OBJS_LEN, (i64)(CAP_SELF | ((u64)OBJ_DOM(d) << 32)), AOS_R_USE | AOS_R_RECV);
    int up = parent >= 0 ? parent : peer;
    if (up >= 0 && up < ST_ND)
        cap_mint(caps, CAPS_DOM, objs, OBJS_LEN, (i64)(CAP_PARENT | ((u64)OBJ_DOM(up) << 32)), AOS_R_SEND);
    if (parent >= 0)
        cap_mint(caps_of((unsigned)parent), CAPS_DOM, objs, OBJS_LEN, (i64)(CAP_CHILD | ((u64)OBJ_DOM(d) << 32)),
                 AOS_R_SEND | AOS_R_KILL);
}
static int dom_alive_locked(unsigned t) {
    u32 s = g32(st, ST_DOM(t) + D_STATE);
    return doms[t].used && (s == DS_RUNNABLE || s == DS_RUNNING || s == DS_BLOCKED);
}
/* Validates and loads `img` into a fresh domain; returns the domain index or a negative spawn_reason code. */
i64 dom_spawn(const u8 *img, u64 len, int parent, u32 capmask, u32 aff, const u64 arg[3], int peer) {
    u64 nload;
    i64 rc = elf_plan(img, len, &nload);
    if (rc < 0) return rc;
    int d = -1;
    spin_lock(&sched_lock);
    for (unsigned k = 0; k < ST_ND && d < 0; ++k)
        if (!doms[k].used && g32(st, ST_DOM(k) + D_STATE) == DS_FREE) d = (int)k;
    if (d >= 0) {
        memset(&doms[d], 0, sizeof doms[d]);
        doms[d].used = 1;
    }
    spin_unlock(&sched_lock);
    if (d < 0) return -14;
    struct dom *m = &doms[d];
    m->parent = parent;
    m->irq_wait = 0;
    if (!as_create((unsigned)d)) rc = -13;
    if (rc == 0) rc = elf_map((unsigned)d, img, len);
    for (u64 va = U_STACK_LO; rc == 0 && va < U_STACK_TOP; va += PG) rc = map_fresh((unsigned)d, va, 1);
    if (rc != 0) {
        as_destroy((unsigned)d);
        spin_lock(&sched_lock);
        m->used = 0;
        spin_unlock(&sched_lock);
        return rc;
    }
    m->entry = g64(img, 24);
    for (unsigned i = 0; i < 3; ++i) m->arg[i] = arg[i];
    memset(m->ring, 0, sizeof m->ring);
    p32(m->ring, 8, 7);
    fpu_scrub((unsigned)d);
    u32 all = (1u << ncpu) - 1;
    spin_lock(&sched_lock);
    if (parent >= 0 && !dom_alive_locked((unsigned)parent)) {
        /* The parent was killed while this load slept (e.g. in blk_kernel_read): never spawn an orphan. */
        spin_unlock(&sched_lock);
        as_destroy((unsigned)d); /* slot stays reserved (used, DS_FREE) until its frames are released */
        spin_lock(&sched_lock);
        m->used = 0;
        spin_unlock(&sched_lock);
        return -18;
    }
    dom_caps((unsigned)d, parent, capmask, peer);
    u8 *e = st + ST_DOM(d);
    memset(e, 0, D_CTX);
    p32(e, D_AFF, (aff & all) ? (aff & all) : all);
    p64(e, D_CR3, m->cr3);
    dom_ctx_reset((unsigned)d);
    p32(e, D_STATE, DS_RUNNABLE);
    spin_unlock(&sched_lock);
    return d;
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
    kv("runs", g64(e, D_RUNS));
    kv("preempts", g64(e, D_PREEMPT));
    kv("migr", g64(e, D_MIGR));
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
    if ((va & (PG - 1)) || n == 0 || n > 32) return AOS_EINVAL;
    int heap = va >= U_HEAP && va < U_HEAP_END && n <= (U_HEAP_END - va) / PG;
    int move = va >= U_MOVE && va < U_MOVE_END && n <= (U_MOVE_END - va) / PG;
    if (!heap && !(nr == SYS_MEM_UNMAP && move)) return AOS_EINVAL;
    if (nr == SYS_MEM_ALLOC_PAGES) {
        for (u64 i = 0; i < n; ++i, va += PG)
            if (map_fresh(d, va, 1) != 0) return i ? (i64)i : AOS_ENOMEM;
        return (i64)n;
    }
    u8 *pt = dom_pt(d);
    u64 freed[32], nf = 0;
    u32 bits = move ? (u32)(((1ull << n) - 1) << ((va - U_MOVE) / PG)) : 0;
    spin_lock(&sched_lock);
    if (bits & doms[d].move_pending) {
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
    doms[d].move_slots &= ~bits;
    spin_unlock(&sched_lock);
    for (u64 i = 0; i < nf; ++i) frame_free(freed[i]);
    return (i64)n;
}
static i64 sys_dma(unsigned d, u64 slot, u64 va) {
    if (cap_obj(d, slot, AOS_R_USE) != OBJ_DMA) return AOS_EPERM;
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
static i64 sys_cap(unsigned d, u64 nr, u64 a, u64 b, u64 mask) {
    u8 *caps = caps_of(d);
    spin_lock(&sched_lock);
    i64 r = AOS_EPERM, oid = cap_obj_locked(d, a, 0);
    if (nr == SYS_CAP_INSPECT && oid >= 0) r = (oid << 32) | g32(caps, a * 32 + 16);
    else if (nr == SYS_CAP_DERIVE && oid >= 0 && b < CAP_SLOTS && b != CAP_SELF &&
             cap_check(caps, CAPS_DOM, objs, OBJS_LEN, (i64)b, 0) == 0 && (mask & g32(caps, a * 32 + 16)) != 0) {
        r = cap_derive(caps, CAPS_DOM, objs, OBJS_LEN, (i64)(a | (b << 32)), (i64)mask);
        if (r <= 0) r = AOS_EPERM;
    } else if (nr == SYS_CAP_REVOKE && oid >= 0) {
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
    if (!dom_alive_locked(t) || t == d) return AOS_EPERM;
    if (g32(r->ring, 4) - g32(r->ring, 0) > 7) return AOS_EAGAIN;
    u32 slotk = 0;
    if (va) {
        if ((va & (PG - 1)) || va < U_HEAP || va >= U_HEAP_END) return AOS_EINVAL;
        i64 pa = upt_lookup(dom_pt(d), PG, (i64)va, 1);
        if (pa == -2) return AOS_ERR_MOVED;
        if (pa < 0 || !frame_owned((u64)pa, d)) return AOS_EFAULT;
        unsigned k = 0;
        while (k < 16 && (r->move_slots & (1u << k))) ++k;
        if (k == 16) return AOS_ENOMEM;
        i64 tva = (i64)(U_MOVE + k * PG);
        if (upt_lookup(dom_pt(t), PG, tva, 0) != -1) return AOS_EBUSY; /* the slot must be free */
        if (upt_tomb(dom_pt(d), PG, (i64)va) != pa) panic("upt_tomb");  /* d's own PT, looked up above */
        if (upt_map(dom_pt(t), PG, tva, pa, 1) != 0) { /* fail closed: restore the sender's heap mapping */
            p64(dom_pt(d), ((va >> 12) & 511) * 8, 0);
            if (upt_map(dom_pt(d), PG, (i64)va, pa, 1) != 0) panic("upt_map restore");
            return AOS_EBUSY;
        }
        invlpg(va);
        frame_owner[((u64)pa - G_POOL) / PG] = (u8)(t + 1);
        r->move_slots |= 1u << k;
        r->move_pending |= 1u << k;
        __atomic_sub_fetch(&doms[d].pages, 1, __ATOMIC_RELAXED);
        __atomic_add_fetch(&r->pages, 1, __ATOMIC_RELAXED);
        slotk = k + 1;
    }
    if (ipc_ring_push(r->ring, IPC_RING_LEN, (i64)msg, d, t, slotk) != 0) panic("ipc ring");
    if (r->ipc_wait && g32(st, ST_DOM(t) + D_STATE) == DS_BLOCKED) {
        r->ipc_wait = 0;
        sched_wake(st, ST_LEN, t);
    }
    return 0;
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
    sched_set(st, ST_LEN, d, DS_BLOCKED);
    f[F_RIP] -= 2; /* re-execute SYSCALL (0f 05) on wake-up */
    return switch_away(f, c) + 1;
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
    sched_set(st, ST_LEN, d, DS_BLOCKED);
    f[F_RIP] -= 2;
    return switch_away(f, c) + 1;
}
static i64 sys_console(unsigned d, u64 slot, u64 va, u64 n) {
    char buf[256];
    if (cap_obj(d, slot, AOS_R_USE) != OBJ_CONSOLE) return AOS_EPERM;
    if (n > sizeof buf) return AOS_EINVAL;
    for (u64 i = 0; i < n;) {
        i64 pa = upt_lookup(dom_pt(d), PG, (i64)((va + i) & ~(PG - 1)), 0);
        if (pa < 0 || va + i < va) return AOS_EFAULT;
        u64 o = (va + i) & (PG - 1), take = PG - o < n - i ? PG - o : n - i;
        memcpy(buf + i, pa_ptr((u64)pa + o), take);
        i += take;
    }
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
    return rc >= 0 ? rc : rc == -19 ? AOS_EBUSY : rc == -18 ? AOS_EPERM : rc == -14 || rc == -13 ? AOS_ENOMEM : AOS_ENOEXEC;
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
    i64 need = (op == BLK_OP_WRITE || op == NET_OP_TX) ? AOS_R_USE | AOS_R_WRITE : AOS_R_USE;
    i64 oid = cap_obj(d, f[F_RDI], need);
    if (oid != OBJ_BLK && oid != OBJ_NET) return AOS_EPERM;
    if (op == BLK_OP_READ || op == BLK_OP_WRITE || op == NET_OP_RX_POST || op == NET_OP_TX) {
        i64 pa = upt_lookup(dom_pt(d), PG, (i64)va, op == BLK_OP_READ || op == NET_OP_RX_POST);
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

/* Per-syscall work that may replace the frame; returns 1 when the frame already holds the next context. */
static int dispatch_switching(unsigned d, unsigned c, u64 *f, u64 nr) {
    int sw = 0;
    switch (nr) {
    case SYS_YIELD:
        f[F_RAX] = 0;
        spin_lock(&sched_lock);
        switch_away(f, c);
        return 1;
    case SYS_EXIT:
        spin_lock(&sched_lock);
        dom_end_locked(d, END_EXIT, (int)f[F_RDI]);
        switch_away(f, c);
        return 1;
    case SYS_IPC_RECV: return sys_recv(d, c, f, 0);
    case SYS_IPC_WAIT: return sys_recv(d, c, f, 1);
    case SYS_IRQ_WAIT: return sys_irq_wait(d, c, f);
    case SYS_DOMAIN_KILL: {
        i64 r = sys_kill(d, c, f, &sw);
        if (!sw) f[F_RAX] = (u64)r;
        return sw;
    }
    default: return -1;
    }
}
static i64 dispatch_plain(unsigned d, u64 *f, u64 nr) {
    u64 a = f[F_RDI], b = f[F_RSI], x = f[F_RDX];
    switch (nr) {
    case SYS_MEM_ALLOC_PAGES:
    case SYS_MEM_UNMAP: return sys_mem(d, nr, a, b);
    case SYS_DMA_ALLOC_PINNED: return sys_dma(d, a, b);
    case SYS_CAP_DERIVE:
    case SYS_CAP_REVOKE:
    case SYS_CAP_INSPECT: return sys_cap(d, nr, a, b, x);
    case SYS_IPC_SEND_MOVE: {
        spin_lock(&sched_lock);
        i64 r = send_locked(d, a, b, x);
        spin_unlock(&sched_lock);
        return r;
    }
    case SYS_DOMAIN_SPAWN: return sys_spawn(d, f, 0);
    case SYS_DOMAIN_SPAWN_ELF: return sys_spawn(d, f, 1);
    case SYS_IRQ_REGISTER:
    case SYS_IRQ_ACK: return sys_irq_ctl(d, nr, a);
    case SYS_CLOCK_NS: return (i64)clock_ns();
    case SYS_CONSOLE_WRITE: return sys_console(d, a, b, x);
    case SYS_BLK_IO: return sys_io(d, f);
    default: return AOS_ENOSYS;
    }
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
    u64 nr = f[F_RAX];
    int sw = dispatch_switching((unsigned)d, c, f, nr);
    if (sw < 0) {
        f[F_RAX] = (u64)dispatch_plain((unsigned)d, f, nr);
        sw = 0;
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
