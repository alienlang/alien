/* AlienOS unified x86-64 kernel: Ring-3 domains. Frame pools, per-domain CR3 address spaces with
 * W^X user PTEs, static ELF64 loader, capability tables, moved-page IPC and Layer-0 SYSCALL trampoline
 * around MIR-verified Typed Alien-S leaves (kernel_emit.aln + capstone_kcore{,2,3,4}_leaves.aln). */
#include "kernel.h"

#define PT_OWNER 0xfe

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
static i64 pool_call(int is_dma, unsigned op, unsigned arg, u64 pa) {
    u8 *m = is_dma ? dma_meta : frame_meta, *o = is_dma ? dma_owner : frame_owner;
    i64 ml = is_dma ? (i64)sizeof dma_meta : (i64)sizeof frame_meta;
    i64 nf = is_dma ? (i64)sizeof dma_owner : (i64)sizeof frame_owner;
    return kc4_pool_op(m, ml, o, nf, (i64)(op | ((unsigned)is_dma << 4) | (arg << 8)), (i64)pa);
}
static u64 pool_alloc_pa(int is_dma, u8 owner, int zero) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    u64 res = (u64)pool_call(is_dma, 0, owner, 0);
    spin_unlock_irqrestore(&frame_lock, rf);
    u64 pa = res & ~(1ull << 63);
    if (pa && zero && (res >> 63)) memset(pa_ptr(pa), 0, PG);
    return pa;
}
u64 frame_alloc(u8 owner) { return pool_alloc_pa(0, owner, 1); }
u64 frame_alloc_raw(u8 owner) { return pool_alloc_pa(0, owner, 0); }
u64 dma_alloc(unsigned d) { return pool_alloc_pa(1, (u8)(d + 1), 1); }
static void pool_free_locked(u64 pa, int is_dma) {
    i64 rc = pool_call(is_dma, 1, 0, pa);
    if (!is_dma && rc != 0) panic(rc == -1 ? "frame_free outside the pool" : "phys_free_frame");
}
void frame_free_locked(u64 pa) { pool_free_locked(pa, 0); }
void dma_free_locked(u64 pa) { pool_free_locked(pa, 1); }
static void pool_free_pa(u64 pa, int is_dma) {
    if (!is_dma && (pa < G_POOL || pa >= G_POOL + (u64)G_POOL_FRAMES * PG)) panic("frame_free outside the pool");
    memset(pa_ptr(pa), 0, PG);
    u64 rf = spin_lock_irqsave(&frame_lock);
    pool_free_locked(pa, is_dma);
    spin_unlock_irqrestore(&frame_lock, rf);
}
void frame_free(u64 pa) { pool_free_pa(pa, 0); }
void dma_free(u64 pa) { pool_free_pa(pa, 1); }

/* ---- Address spaces & ELF64 loader ---- */
static i64 dom_life(unsigned op, unsigned d, u64 arg) {
    return kc4_dom_life_op((u8 *)doms, sizeof doms, st, ST_LEN, (i64)(op | (d << 8)), (i64)arg);
}
int dom_as_create(unsigned d) {
    u64 *ptrs[4] = {&doms[d].pml4, &doms[d].pdpt, &doms[d].pd, &doms[d].pt};
    for (unsigned i = 0; i < 4; ++i)
        if (!(*ptrs[i] = frame_alloc(PT_OWNER))) return 0;
    u64 w[5] = {doms[d].pdpt, doms[d].pd, doms[d].pt, kernel_pdpt[0], kernel_pdpt[3]};
    memcpy(pa_ptr(doms[d].pml4), w, sizeof w);
    (void)kcore_leaf_as_wire_pt(pa_ptr(doms[d].pml4), PG, pa_ptr(doms[d].pdpt), PG, pa_ptr(doms[d].pd), PG);
    return (int)dom_life(9u, d, pcid_on);
}
static void as_destroy(unsigned d) {
    u64 vm[64] = {0, 0, d};
    (void)kcore_run_fsm(2u | (1u << 8), vm, 0);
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

_Static_assert(U_LO == 0x40000000ull && G_POOL == 0x1000000ull && G_DMA_USER == 0x2044000ull,
               "ELF/pool window ABI mismatch with capstone_kcore{,3,4}_leaves.aln");
i64 dom_elf_plan(const u8 *img, u64 n, u64 *nload) {
    u64 used[4];
    i64 nl = kc4_dom_elf_plan(img, (i64)n, (u8 *)used, sizeof used);
    if (nl < 0) return nl;
    *nload = (u64)nl;
    return 0;
}
static i64 dom_core(void *a, i64 alen, void *b, i64 blen, u64 w0, u64 w1, u64 w2, u64 w3, u64 op) {
    u64 c[5] = {w0, w1, w2, w3, op};
    return kc4_core_op((u8 *)a, alen, (u8 *)b, blen, (u8 *)c, sizeof c);
}
i64 dom_elf_map(unsigned d, const u8 *img, u64 n) {
    i64 ph = elf_hdr_check(img, (i64)n), rc;
    u64 it[8] = {0, 0, 0, 0, 0, 0, 0, (u64)ph}, op1 = 1;
    while ((rc = kc4_core_op((u8 *)img, (i64)n, (u8 *)it, sizeof it, (u8 *)&op1, 8)) == 1) {
        u64 pa = frame_alloc((u8)(d + 1));
        if (!pa) return -13;
        u64 seg[6] = {it[3], it[4], it[5], 0, it[6], 2};
        (void)kc4_core_op((u8 *)img, (i64)n, pa_ptr(pa), PG, (u8 *)seg, sizeof seg);
        if (upt_map(dom_pt(d), PG, (i64)it[6], (i64)pa, (i64)it[2]) != 0) {
            frame_free(pa);
            return -2;
        }
        __atomic_add_fetch(&doms[d].pages, 1, __ATOMIC_RELAXED);
    }
    return rc < 0 ? rc : 0;
}

static int dom_copy_user(unsigned d, u64 va, u8 *buf, u64 len, int to_user) {
    if (va < U_LO || va >= U_HI || len > U_HI - va) return 0;
    u64 op3 = 3;
    for (u64 i = 0; i < len;) {
        u64 stp[3] = {va + i, len - i, (u64)to_user};
        if (!kc4_core_op(dom_pt(d), PG, (u8 *)stp, sizeof stp, (u8 *)&op3, 8)) return 0;
        memcpy(to_user ? pa_ptr(stp[0]) : (buf + i), to_user ? (buf + i) : pa_ptr(stp[0]), stp[1]);
        i += stp[1];
    }
    return 1;
}
int dom_copy_from_user(unsigned d, void *dst, u64 va, u64 len) { return dom_copy_user(d, va, (u8 *)dst, len, 0); }
int dom_copy_to_user(unsigned d, u64 va, const void *src, u64 len) { return dom_copy_user(d, va, (u8 *)src, len, 1); }

/* ---- Domains ---- */
void dom_boot(void) {
    u64 c[4] = {3, (u64)(i64)-1, 0, 32};
    if (kc4_core_op(caps_all, sizeof caps_all, objs, OBJS_LEN, (u8 *)c, sizeof c) != 0) panic("kernel object table");
}
void dom_ctx_reset(unsigned d) {
    u64 hw = ((xcr0_val & 4) ? AOS_HW_AVX : 0) | (xsave_mode ? AOS_HW_XSAVE : 0);
    if (dom_life(6u, d, hw) != 0) panic("ctx_reset");
}
_Static_assert(sizeof(struct dom) == 1256 && offsetof(struct dom, pml4) == 0 && offsetof(struct dom, cr3) == 32 &&
                   offsetof(struct dom, used) == 72 && offsetof(struct dom, move_slots) == 108 &&
                   offsetof(struct dom, pages) == 152 && offsetof(struct dom, dom_id) == 368 &&
                   offsetof(struct dom, svc_ready) == 392 && offsetof(struct dom, dom_gen) == 400 &&
                   offsetof(struct dom, ring32) == 456 && offsetof(struct dom, move_pa) == 984 &&
                   offsetof(struct dom, move_slot_state) == 1112 && offsetof(struct dom, move_slot_owner_gen) == 1128 &&
                   offsetof(struct percpu, cr3) == 40,
               "struct dom/percpu ABI mismatch with capstone_kcore{,2,3,4}_leaves.aln");
i64 dom_spawn(const u8 *img, u64 len, int parent, u32 capmask, u32 aff, const u64 arg[3], int peer) {
    u64 nload;
    i64 rc = dom_elf_plan(img, len, &nload);
    if (rc < 0) return rc;
    u64 hw = ((xcr0_val & 4) ? AOS_HW_AVX : 0) | (xsave_mode ? AOS_HW_XSAVE : 0);
    u64 vm[64] = {0,
                  0,
                  0,
                  0,
                  0,
                  0,
                  0,
                  0,
                  0,
                  0,
                  (u64)(i64)parent,
                  capmask,
                  aff,
                  arg[0],
                  arg[1],
                  arg[2],
                  (u64)(i64)peer,
                  (1u << ncpu) - 1u,
                  hw,
                  g64(img, 24)};
    vm[62] = (u64)(uintptr_t)img;
    vm[63] = len;
    return kcore_run_fsm(2u, vm, 0);
}
u64 *dom_user_word(unsigned d, u64 va) {
    i64 pa = upt_lookup(dom_pt(d), PG, (i64)(va & ~(PG - 1)), 0);
    return pa < 0 ? 0 : (u64 *)(uintptr_t)((u64)pa + (va & (PG - 1) & ~7ull));
}
int dom_map_shared(unsigned d, u64 phys) { return upt_map(dom_pt(d), PG, (i64)U_SHARED, (i64)phys, 0) == 0; }
static void dom_end_locked(unsigned d, int why, int code) {
    if (dom_life(0u, d, (u64)(u32)why | ((u64)(u32)code << 32))) obj_revoke_all(objs, OBJS_LEN, OBJ_DOM(d));
}
void dom_irq_wake(int owner, unsigned which) {
    if (owner < 0 || owner >= ST_ND) return;
    spin_lock(&sched_lock);
    if (dom_life(1u, (unsigned)owner, which)) sched_wake(st, ST_LEN, owner);
    spin_unlock(&sched_lock);
}
static i64 sys_mem(unsigned d, u64 nr, u64 va, u64 n);
static i64 send_locked(unsigned d, u64 slot, u64 msg, u64 va);

i64 kcore_run_fsm(u64 fid, u64 vm[64], u64 *f) {
    static volatile u32 *const locks[3] = {&sched_lock, &frame_lock, &print_lock};
    u64 lrf[4] = {0};
    vm[0] = fid;
    for (i64 act; (act = kc4_fsm_step((u8 *)doms, sizeof doms, st, ST_LEN, (u8 *)vm, 64 * 8)) != 0;) {
        u64 a0 = vm[4], a1 = vm[5], a2 = vm[6], a3 = vm[7], a4 = vm[8], a5 = vm[9];
        if (act == 1) {
            if (a1)
                lrf[a2] = spin_lock_irqsave(locks[a0]);
            else
                spin_lock(locks[a0]);
        } else if (act == 2) {
            if (a1)
                spin_unlock_irqrestore(locks[a0], lrf[a2]);
            else
                spin_unlock(locks[a0]);
        } else if (act == 3) {
            u8 *const tabs[13] = {0,
                                  (u8 *)doms,
                                  st,
                                  caps_all,
                                  objs,
                                  frame_owner,
                                  dma_owner,
                                  (u8 *)percpu,
                                  mbox,
                                  LAPIC,
                                  (u8 *)f,
                                  (a1 == 11 || a2 == 11) ? dom_pt((unsigned)(a5 & 255)) : 0,
                                  (a1 == 12 || a2 == 12) ? dom_pt((unsigned)(a5 >> 8)) : 0};
            static const i64 tl[13] = {0,        sizeof doms,        ST_LEN,           sizeof caps_all,
                                       OBJS_LEN, sizeof frame_owner, sizeof dma_owner, sizeof percpu,
                                       MBOX_LEN, LAPIC_LEN,          CTX_BYTES,        PG,
                                       PG};
            u8 *pa = tabs[a1], *pb = tabs[a2], *pc = (u8 *)vm + a3;
            if (a0 == 2 || a0 == 3) {
                u64 wb[8];
                memcpy(wb, pc, a4);
                wb[a4 / 8] = a0 == 2 ? 32 : 33;
                vm[3] = (u64)kc4_core_op(pa, tl[a1], pb, tl[a2], (u8 *)wb, (i64)a4 + 8);
            } else
                vm[3] = (u64)(a0 == 0   ? kc4_core_op(pa, tl[a1], pb, tl[a2], pc, (i64)a4)
                              : a0 == 4 ? pool_call((unsigned)g64(pc, 0), (unsigned)g64(pc, 8), (unsigned)g64(pc, 16),
                                                    g64(pc, 24))
                                        : -22);
        } else if (act == 4) {
            if (a0 == 1)
                frame_free(a1);
            else if (a0 == 2)
                vm[3] = dma_alloc((unsigned)a1);
            else if (a0 == 3)
                dma_free(a1);
            else if (a0 == 4)
                vm[3] = (u64)upt_map(dom_pt((unsigned)a1), PG, (i64)a2, (i64)a3, (i64)a4);
            else if (a0 == 5)
                vm[3] = (u64)upt_lookup(dom_pt((unsigned)a1), PG, (i64)a2, (i64)a3);
            else if (a0 == 7)
                invlpg(a1);
            else if (a0 == 8)
                vm[3] = (u64)dom_map_fresh((unsigned)a1, a2, (i64)a3);
        } else if (act == 5) {
            if (a0 == 0)
                sched_wake(st, ST_LEN, (unsigned)a1);
            else if (a0 == 1) {
                if (obj_get_epoch(objs, OBJS_LEN, (i64)a1) > 0) obj_revoke_all(objs, OBJS_LEN, (i64)a1);
            } else if (a0 == 2)
                kick_cpu((unsigned)a1);
            else if (a0 == 3) {
                resched_locked(f, (unsigned)a1);
                spin_unlock(&sched_lock);
                stop_if_idle_now((unsigned)a1);
            } else if (a0 == 4)
                fpu_scrub((unsigned)a1);
            else if (a0 == 5)
                vm[3] = clock_ns();
            else if (a0 == 7)
                uart_write((const char *)vm + a1, a2);
            else if (a0 == 8)
                panic(a1 ? "domain object retired" : "ipc ring");
            else if (a0 == 9)
                vm[3] = (u64)dom_copy_from_user((unsigned)a1, (u8 *)vm + a2, a3, a4);
            else if (a0 == 10)
                vm[3] = (u64)dom_as_create((unsigned)a1);
            else if (a0 == 11)
                as_destroy((unsigned)a1);
            else if (a0 == 12)
                dev_release((unsigned)a1);
            else if (a0 == 13)
                memset(caps_of((unsigned)a1), 0, CAPS_DOM);
        } else if (act == 6) {
            if (a0 == 0)
                vm[3] = (u64)irq_take((unsigned)a1, (unsigned)a2);
            else if (a0 == 1)
                vm[3] = (u64)irq_register((unsigned)a1, (unsigned)a2);
            else if (a0 == 2)
                vm[3] = (u64)irq_ack((unsigned)a1, (unsigned)a2);
            else if (a0 == 3)
                vm[3] = (u64)dev_io((unsigned)a1, a2, a3, a4, a5);
            else if (a0 == 4 || a0 == 5) {
                u64 av[3] = {f[F_R8], a1, 0};
                vm[3] = (u64)(a0 == 4 ? dom_spawn(img_bench, (u64)(img_bench_end - img_bench), (int)a1, (u32)a3 & 0xff,
                                                  0, av, -1)
                                      : stage_spawn(a2, a3, (int)a1, (u32)a4 & 0xff, 0, av, -1));
            } else if (a0 == 7) {
                if (a1)
                    memcpy(f, (u8 *)vm + a2, CTX_BYTES);
                else
                    memcpy((u8 *)vm + a2, f, CTX_BYTES);
            } else if (a0 == 11)
                vm[3] = (u64)sys_mem((unsigned)a1, a2, a3, a4);
            else if (a0 == 12)
                vm[3] = (u64)send_locked((unsigned)a1, a2, a3, a4);
            else if (a0 == 13) {
                f[F_RIP] -= 2;
                resched_locked(f, (unsigned)a1);
                spin_unlock(&sched_lock);
                stop_if_idle_now((unsigned)a1);
            } else if (a0 == 14)
                f[F_RAX] = a1;
            else if (a0 == 15)
                ++percpu[a1].sysret_slow;
            else if (a0 == 16) {
                for (int is_dma = 0; is_dma < 2; ++is_dma) {
                    u8 *o = is_dma ? dma_owner : frame_owner;
                    i64 nf = is_dma ? (i64)sizeof dma_owner : (i64)sizeof frame_owner;
                    u64 base = is_dma ? G_DMA_USER : G_POOL, batch[65] = {0};
                    for (i64 n; (n = kcore_leaf_owner_detach_batch(o, nf, (u8 *)batch, sizeof batch, (i64)base,
                                                                   (i64)((a1 + 1u) | (0xfcu << 8)))) > 0;)
                        for (i64 i = 0; i < n; ++i)
                            pool_free_pa(batch[1 + i], is_dma);
                }
            } else if (a0 == 17) {
                fault_resched_locked(f, (unsigned)a1, a2);
                spin_unlock(&sched_lock);
                stop_if_idle_now((unsigned)a1);
            } else if (a0 == 18)
                vm[3] = (u64)dom_elf_map((unsigned)a1, (const u8 *)(uintptr_t)vm[62], vm[63]);
        }
    }
    return (i64)vm[3];
}

void dom_reap_all(void) {
    u64 vm[64] = {0};
    (void)kcore_run_fsm(0u | (2u << 8), vm, 0);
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
    u64 vm[64] = {0, 0, 0, 0, 0, 0, 0, 0, 0, 0, c, vec, read_cr2(), f[F_RIP]};
    (void)kcore_run_fsm(2u | (2u << 8), vm, f);
}

static i64 sys_mem(unsigned d, u64 nr, u64 va, u64 n) {
    u64 vm[64] = {0, 0, d, 0, 0, 0, 0, 0, 0, 0, nr, va, n};
    return kcore_run_fsm(0u, vm, 0);
}
static i64 send_locked(unsigned d, u64 slot, u64 msg, u64 va) {
    u64 vm[64] = {0, 0, d, 0, 0, 0, 0, 0, 0, 0, slot, msg, va};
    return kcore_run_fsm(0u | (1u << 8), vm, 0);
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
    i64 act = dom_core(f, CTX_BYTES, percpu, sizeof percpu, c | ((capstone_mode ? 1ull : 0ull) << 8), 0, 0, 0, 10);
    if (act < 0) {
        if (capstone_mode)
            capstone_cut1_fault(f, c, 13);
        else {
            spin_lock(&sched_lock);
            dom_end_locked(d, END_GUARD, -1);
            resched_locked(f, c);
            spin_unlock(&sched_lock);
            stop_if_idle_now(c);
        }
        ++percpu[c].sysret_slow;
        return 0;
    }
    if (act == 99) return capstone_syscall_dispatch(d, c, f);
    u64 vm[64] = {0, 0, d, 0, 0, 0, 0, 0, 0, 0, c, f[F_RAX], f[F_RDI], f[F_RSI], f[F_RDX], f[F_R10], f[F_R8], ncpu};
    return (int)kcore_run_fsm(1u | ((u64)act << 8), vm, f);
}
