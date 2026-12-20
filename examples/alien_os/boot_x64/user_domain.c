/* Single-vCPU address spaces, capability tables, and cooperative Ring-3 scheduler. */
#include "user_domain.h"
#include "alienfs.h"

#define PAGE 4096u
#define RAM_PAGES 2048u
#define NPROC 4u
#define NFRAME 64u
#define NCAP 8u
#define ELF_END USER_MOVE
#define PRESENT UINT64_C(1)
#define WRITE UINT64_C(2)
#define NX (UINT64_C(1) << 63)
#define USER_FLAGS UINT64_C(0x8d5) /* Arithmetic flags only; no IOPL, TF, DF, AC or IF. */
#define CR4_UMIP (UINT64_C(1) << 11)
#define CR4_PCIDE (UINT64_C(1) << 17)
#define CR4_SMEP (UINT64_C(1) << 20)
#define CR4_SMAP (UINT64_C(1) << 21)

_Static_assert(USER_KEY_BYTES == ALIENFS_KEY_MAX && USER_VALUE_BYTES == ALIENFS_VALUE_MAX &&
               sizeof(struct kv_request) <= PAGE, "kernel and service agree on filesystem limits");
_Static_assert(USER_BASE < ELF_END && ELF_END <= USER_STACK && USER_STACK < USER_TOP &&
               ((USER_BASE | ELF_END | USER_STACK | USER_TOP) & (PAGE - 1)) == 0 &&
               ELF_END - USER_BASE <= 32u * PAGE && USER_TOP - USER_BASE <= 512u * PAGE,
               "ELF page mask and user page table cover their entire address windows");

extern void *memset(void *, int, size_t), *memcpy(void *, const void *, size_t);
extern uint64_t pml4[512], pd_low[512], pd_mmio[512];
extern char __kernel_text_start[], __kernel_text_end[], __kernel_ro_end[], __bss_end[];
extern char __alien_leaves_vma[], __alien_leaves_end[];
extern void os_syscall_entry(void);
extern const uint8_t elf_kv[], elf_kv_end[], elf_mover[], elf_mover_end[], elf_rogue[], elf_rogue_end[];

struct user_regs {
    uint64_t rax, rbx, rdx, rsi, rdi, rbp, r8, r9, r10, r12, r13, r14, r15, rip, flags, rsp;
};
extern void os_enter_user(struct user_regs *r);
_Static_assert(sizeof(struct user_regs) == 128 && offsetof(struct user_regs, rax) == 0 &&
               offsetof(struct user_regs, rdx) == 16 && offsetof(struct user_regs, rsi) == 24 &&
               offsetof(struct user_regs, rdi) == 32 && offsetof(struct user_regs, rip) == 104 &&
               offsetof(struct user_regs, flags) == 112 && offsetof(struct user_regs, rsp) == 120,
               "assembly syscall/spill layout");

struct entry_data { uintptr_t kernel_sp, user_sp; };
_Static_assert(offsetof(struct entry_data, user_sp) == 8, "SWAPGS entry layout");
struct cap { uint64_t handle, parent, generation; unsigned rights, target; };
enum state { UNUSED = 0, READY = 1, WAITING = 2, EXITED = 3, FAULTED = 4 };
struct process {
    struct entry_data entry;
    struct user_regs regs;
    struct cap caps[NCAP];
    uint64_t generation, next_handle, message, y, moves;
    int64_t state, status, full, quiet_fault;
    const char *name;
};
struct image { const uint8_t *start, *end; const char *name; };
static const struct image kv = {elf_kv, elf_kv_end, "kv-svc"};
static const struct image mover = {elf_mover, elf_mover_end, "mover-worker"};
static const struct image rogue = {elf_rogue, elf_rogue_end, "rogue-fault"};

/* Physical addresses are identity aliases reachable only from supervisor mode. */
static _Alignas(PAGE) uint64_t kernel_pt[RAM_PAGES / 512][512];
static _Alignas(PAGE) uint64_t table[NPROC][4][512] __attribute__((section(".bss.cold")));
static _Alignas(PAGE) uint8_t pages[NFRAME][PAGE] __attribute__((section(".bss.cold")));
static _Alignas(PAGE) uint8_t stacks[NPROC][2 * PAGE] __attribute__((section(".bss.cold")));
static uint8_t elf_test_copy[16384] __attribute__((section(".bss.cold")));
static uint8_t owners[NFRAME];
static struct process proc[NPROC], *running;
static int pcid, sep, amd_syscall;
static uintptr_t cr4_protection;
static uint64_t dirty_traps, dirty_flag_bits, flag_leaks, umip_vec;

void os_note_entry_flag_leak(void) { ++flag_leaks; }

void os_note_dirty_trap(uint64_t saved_rflags) {
    uint64_t bits = saved_rflags & ((UINT64_C(1) << 10) | (UINT64_C(1) << 18));
    if (bits != 0u) {
        ++dirty_traps;
        dirty_flag_bits |= bits;
    }
}

extern int64_t boot_rdmsr(int64_t msr);
extern int64_t boot_wrmsr(int64_t msr, int64_t val);
extern int64_t ud_aln_elf_plan(const uint8_t *elf, uint64_t n, uint8_t *out, uint64_t out_n);
extern int64_t ud_aln_kv_reply_ok(const uint8_t *req, uint64_t rn, const uint8_t *rep, uint64_t pn, int64_t op);
extern int64_t ud_aln_protect_kernel(uint8_t *kpt, uint64_t kn, uint8_t *pd_mmio, uint64_t mn,
                                     const uint8_t *args, uint64_t an);
extern int64_t ud_aln_verify_kv_bounds(uint8_t *req, uint64_t rn, uint8_t *rep, uint64_t pn);
extern int64_t ud_aln_new_tables(uint8_t *tbl, uint64_t tn, const uint8_t *args, uint64_t an);
extern int64_t ud_aln_user_span(const uint8_t *pt, uint64_t pn, const uint8_t *owners, uint64_t on,
                                const uint8_t *args, uint64_t an);
extern int64_t ud_aln_rx_alias_ok(const uint8_t *pt, uint64_t pn, const uint8_t *kpt, uint64_t kn);
extern int64_t ud_aln_alloc_page(uint8_t *pt, uint64_t pn, uint8_t *owners, uint64_t on,
                                 const uint8_t *args, uint64_t an);
extern int64_t ud_aln_service_clean(const uint8_t *pt, uint64_t pn, const uint8_t *owners, uint64_t on);
extern int64_t ud_aln_enqueue(uint8_t *procs, uint64_t pn, int64_t tgt, int64_t val);
extern int64_t ud_aln_grant_peer(uint8_t *procs, uint64_t pn, int64_t pid, int64_t peer);
extern int64_t ud_aln_perform(uint8_t *procs, uint64_t pn, uint8_t *regs, uint64_t rn, int64_t pid);
extern int64_t ud_aln_init_proc(uint8_t *procs, uint64_t pn, const uint8_t *args, uint64_t an, int64_t pid);
extern int64_t ud_aln_load_plan_alloc(uint8_t *pt, uint64_t pn, uint8_t *owners, uint64_t on,
                                      uint8_t *pbuf, uint64_t pbn);
extern int64_t ud_aln_load_copy_pages(uint8_t *pages, uint64_t pgn, const uint8_t *elf, uint64_t en,
                                      const uint8_t *pbuf, uint64_t pbn);
extern int64_t ud_aln_retire_trap(uint8_t *procs, uint64_t pn, const uint8_t *tables, uint64_t tn,
                                  uint8_t *args, uint64_t an);
extern int64_t ud_aln_move_page(uint8_t *tables, uint64_t tn, uint8_t *owners, uint64_t on,
                                const uint8_t *args, uint64_t an);
extern int64_t ud_aln_verify_rx_guards(uint8_t *pt, uint64_t pn, const uint8_t *owners, uint64_t on,
                                       uint8_t *args, uint64_t an);
extern int64_t ud_aln_verify_move_bounds(uint8_t *tables, uint64_t tn, uint8_t *owners, uint64_t on,
                                         uint8_t *args, uint64_t an);
extern int64_t ud_aln_pair_ok(const uint8_t *procs, uint64_t pn, int64_t left, int64_t demo);
extern int64_t ud_aln_fmt_trap(uint8_t *out, uint64_t cap, const uint8_t *name, uint64_t nlen,
                               const uint8_t *args, uint64_t an);
extern int64_t ud_aln_classify_cmd(const uint8_t *cmd, uint64_t len, int64_t has_args);
extern int64_t ud_aln_decode_cpuid(const uint8_t *cp, uint64_t cn, uint8_t *out, uint64_t on);
extern int64_t ud_aln_rogue_plan(const uint8_t *arg, uint64_t alen, uint8_t *out, uint64_t cap, int64_t meta);
extern int64_t ud_aln_ucmd_msg(uint8_t *out, uint64_t cap, int64_t idc, int64_t ok);
extern int64_t ud_aln_arch_check_fmt(const uint8_t *kpt, uint64_t kn, const uint8_t *args, uint64_t an,
                                     uint8_t *out, uint64_t cap);
extern int64_t ud_aln_load_rx_protect(uint8_t *pt, uint64_t pn, uint8_t *kpt, uint64_t kn,
                                      uint8_t *pbuf, uint64_t pbn);
extern int64_t ud_aln_release_scan(uint8_t *owners, uint64_t on, uint8_t *kpt, uint64_t kn,
                                   uint8_t *pbuf, uint64_t pbn);
extern int64_t ud_aln_elf_neg_test(const uint8_t *elf, uint64_t en, uint8_t *copy, uint64_t cn,
                                   uint8_t *pbuf, uint64_t pbn);

_Static_assert(sizeof(struct process) == 480 && sizeof(proc) == 1920 &&
               offsetof(struct process, regs) == 16 && offsetof(struct process, caps) == 144 &&
               offsetof(struct process, generation) == 400 && offsetof(struct process, next_handle) == 408 &&
               offsetof(struct process, message) == 416 && offsetof(struct process, y) == 424 &&
               offsetof(struct process, moves) == 432 && offsetof(struct process, state) == 440 &&
               offsetof(struct process, status) == 448 && offsetof(struct process, full) == 456 &&
               offsetof(struct process, quiet_fault) == 464 && offsetof(struct process, name) == 472 &&
               sizeof(pages) == 262144 && sizeof(table) == 65536 &&
               sizeof(struct cap) == 32 && offsetof(struct cap, handle) == 0 &&
               offsetof(struct cap, parent) == 8 && offsetof(struct cap, generation) == 16 &&
               offsetof(struct cap, rights) == 24 && offsetof(struct cap, target) == 28 &&
               sizeof(struct kv_request) >= 32 &&
               offsetof(struct kv_request, key_len) == 0 && offsetof(struct kv_request, value_len) == 8 &&
               offsetof(struct kv_request, cursor) == 16 && offsetof(struct kv_request, result) == 24 &&
               SYS_FS_PUT == 7 && SYS_FS_GET == 8 && SYS_FS_LIST == 9 && SYS_FS_DEL == 12 &&
               USER_KEY_BYTES == 32 && USER_VALUE_BYTES == 256 && ALIENFS_RECORDS == 127 &&
               ROGUE_KERNEL == 6 && ROGUE_UMIP == 17 && USER_BENCH_STEPS == 256u &&
               USER_BASE == 0x40000000u && USER_MOVE == 0x40010000u &&
               USER_STACK == 0x4001f000u && USER_TOP == 0x40020000u && NFRAME == 64u && RAM_PAGES == 2048u,
               "struct process, cap, kv_request, and VM ABI must match ud_aln_* leaves");

static inline void cr3(uint64_t value) { __asm__ volatile("mov %0,%%cr3" :: "r"(value) : "memory"); }
static inline void invlpg(uint64_t va) { __asm__ volatile("invlpg (%0)" :: "r"(va) : "memory"); }
static inline void cpuid_leaf(uint32_t leaf, uint32_t sub, uint32_t out[4]) {
    __asm__ volatile("cpuid" : "=a"(out[0]), "=b"(out[1]), "=c"(out[2]), "=d"(out[3]) : "a"(leaf), "c"(sub));
}
static void wrmsr(uint32_t n, uint64_t value) { (void)boot_wrmsr((int64_t)n, (int64_t)value); }
static uint64_t rdmsr(uint32_t n) { return (uint64_t)boot_rdmsr((int64_t)n); }
static unsigned id(const struct process *p) { return (unsigned)(p - proc); }
static int alive(const struct process *p) { return p->state == READY || p->state == WAITING; }
static uint64_t *pte(const struct process *p, uint64_t va) { return &table[id(p)][3][(va - USER_BASE) / PAGE]; }

static size_t cstrlen(const char *s) {
    size_t n = 0;
    while (s[n]) ++n;
    return n;
}

/* NX and SYSCALL are mandatory; a guest without PCID falls back to flushing whole CR3. */
void os_user_init(void) {
    uint32_t cp[20] = {0};
    uint64_t feat[3] = {0};
    uintptr_t cr;
    cpuid_leaf(0x80000000u, 0u, &cp[0]);
    if (cp[0] >= 0x80000001u) cpuid_leaf(0x80000001u, 0u, &cp[4]);
    cpuid_leaf(0u, 0u, &cp[8]);
    cpuid_leaf(1u, 0u, &cp[12]);
    if (cp[8] >= 7u) cpuid_leaf(7u, 0u, &cp[16]);
    int64_t crc = ud_aln_decode_cpuid((const uint8_t *)cp, sizeof cp, (uint8_t *)feat, sizeof feat);
    if (crc == -1) os_panic("CPU lacks extended features");
    if (crc != 0) os_panic("CPU lacks NX or SYSCALL");
    amd_syscall = (int)feat[0];
    sep = (int)feat[1];
    cr4_protection = (uintptr_t)feat[2];
    pcid = (cr4_protection & CR4_PCIDE) != 0;
    wrmsr(0xc0000080, rdmsr(0xc0000080) | 0x801); /* EFER.NXE and SCE */
    wrmsr(0xc0000081, (UINT64_C(0x20) << 48) | (UINT64_C(0x18) << 32));
    wrmsr(0xc0000082, (uintptr_t)os_syscall_entry);
    wrmsr(0xc0000084, UINT64_C(0x3f7fd5)); /* IA32_FMASK: clear architectural user flags. */
    wrmsr(0xc0000100, 0); /* FS_BASE */
    wrmsr(0xc0000101, 0); /* GS_BASE; user mode never gets the kernel base. */
    wrmsr(0xc0000102, 0);
    if (amd_syscall) wrmsr(0xc0000083, 0);
    if (sep) { /* Never inherit an alternate Ring-0 entry point from the loader. */
        wrmsr(0x174, 0);
        wrmsr(0x175, 0);
        wrmsr(0x176, 0);
    }
    /* Demote bootstrap huge pages to supervisor RX, RO/NX, or RW/NX. Leave page zero unmapped. */
    uint64_t pargs[5] = {(uintptr_t)__kernel_text_start, (uintptr_t)__kernel_text_end,
                         (uintptr_t)__kernel_ro_end, (uintptr_t)__alien_leaves_vma & ~(uintptr_t)(PAGE - 1),
                         (uintptr_t)__alien_leaves_end};
    if (ud_aln_protect_kernel((uint8_t *)kernel_pt, sizeof kernel_pt, (uint8_t *)pd_mmio, sizeof pd_mmio,
                              (const uint8_t *)pargs, sizeof pargs) != 0) os_panic("protect_kernel");
    for (unsigned i = 0; i < RAM_PAGES / 512; ++i) pd_low[i] = (uintptr_t)kernel_pt[i] | PRESENT | WRITE;
    cr3((uintptr_t)pml4);
    if (cr4_protection) {
        __asm__ volatile("mov %%cr4,%0" : "=r"(cr));
        cr |= cr4_protection;
        __asm__ volatile("mov %0,%%cr4" :: "r"(cr) : "memory");
    }
    /* These integer-only processes cannot use or observe an unsaved vector/FPU context. */
    __asm__ volatile("mov %%cr0,%0" : "=r"(cr));
    cr |= 10; /* TS and MP, including FWAIT in the disabled x87 contract. */
    __asm__ volatile("mov %0,%%cr0" :: "r"(cr) : "memory");
}

static void *alloc_page(struct process *p, uint64_t va, uint64_t flags) {
    uint64_t args[4] = {va, flags, (uintptr_t)pages, id(p) + 1u};
    int64_t idx = ud_aln_alloc_page((uint8_t *)table[id(p)][3], sizeof(table[0][3]),
                                    owners, sizeof owners, (const uint8_t *)args, sizeof args);
    if (idx < 0) return NULL;
    memset(pages[idx], 0, PAGE);
    return pages[idx];
}

/* Executable user frames have no writable supervisor alias while runnable; restore on release. */
static void release_pages(struct process *p) {
    memset(table[id(p)][3], 0, PAGE);
    if (pcid) {
        cr3((uintptr_t)table[id(p)][0] | (id(p) + 1));
        cr3((uintptr_t)pml4);
    }
    uint64_t rbuf[64] = {(uintptr_t)pages, id(p) + 1u};
    int64_t cnt = ud_aln_release_scan(owners, sizeof owners, (uint8_t *)kernel_pt, sizeof kernel_pt,
                                      (uint8_t *)rbuf, sizeof rbuf);
    for (int64_t i = 0; i < cnt; ++i) {
        unsigned idx = (unsigned)(rbuf[i] & 255u);
        if (rbuf[i] >> 8) invlpg((uintptr_t)pages[idx]);
        memset(pages[idx], 0, PAGE);
    }
}

static int load(struct process *p, const struct image *image, unsigned roles, uint64_t arg) {
    uint8_t pbuf[2048];
    size_t elen = (uintptr_t)image->end - (uintptr_t)image->start;
    if (alive(p) || p->generation == UINT64_MAX || ud_aln_elf_plan(image->start, elen, pbuf, 960) != 0)
        return 0;
    uint64_t (*t)[512] = table[id(p)];
    uint64_t targs[3] = {(uintptr_t)t, (uintptr_t)pd_low, (uintptr_t)pd_mmio};
    if (ud_aln_new_tables((uint8_t *)t, sizeof(table[0]), (const uint8_t *)targs, sizeof targs) != 0)
        os_panic("new_tables");
    uint64_t meta[2] = {(uintptr_t)pages, id(p) + 1u};
    memcpy(pbuf + 960, meta, sizeof meta);
    int64_t nd = ud_aln_load_plan_alloc((uint8_t *)t[3], sizeof(table[0][3]),
                                        owners, sizeof owners, pbuf, sizeof pbuf);
    if (nd < 0 || ud_aln_load_copy_pages((uint8_t *)pages, sizeof pages, image->start, elen, pbuf, sizeof pbuf) != 0) {
        release_pages(p);
        return 0;
    }
    uint64_t nd_u = (uint64_t)nd, entry = 0;
    memcpy(pbuf + 984, &nd_u, sizeof nd_u);
    memcpy(&entry, pbuf + 976, sizeof entry);
    int64_t icnt = ud_aln_load_rx_protect((uint8_t *)t[3], sizeof(table[0][3]),
                                          (uint8_t *)kernel_pt, sizeof kernel_pt, pbuf, sizeof pbuf);
    for (int64_t i = 0; i < icnt; ++i) {
        uint64_t pa;
        memcpy(&pa, pbuf + (size_t)i * 8, sizeof pa);
        invlpg(pa);
    }
    uint64_t pargs[5] = {(uintptr_t)stacks[id(p)] + sizeof(stacks[0]), roles, entry, arg, (uintptr_t)image->name};
    ud_aln_init_proc((uint8_t *)proc, sizeof proc, (const uint8_t *)pargs, sizeof pargs, id(p));
    return 1;
}

/* Check a complete one-page user span before doing any I/O, then use its supervisor alias. */
static void *user_span(const struct process *p, uint64_t va, size_t n, uint64_t required) {
    if (va < USER_BASE || va >= USER_TOP || n > PAGE - (va & (PAGE - 1))) return NULL;
    uint64_t args[5] = {va, n, required, (uintptr_t)pages, id(p) + 1u};
    int64_t pa = ud_aln_user_span((const uint8_t *)table[id(p)][3], sizeof(table[0][3]),
                                  owners, sizeof owners, (const uint8_t *)args, sizeof args);
    return pa ? (void *)(uintptr_t)pa : NULL;
}

/* SYSRET faults in Ring 0 on some CPUs if RCX is noncanonical. The allowed RIP
 * and RSP windows are strictly canonical and require the matching PTE permissions. */
static int valid_return(const struct process *p, uint64_t rip, uint64_t rsp) {
    return user_span(p, rip, 1, 0) && !(*pte(p, rip) & (NX | WRITE)) &&
           rsp > USER_STACK && rsp <= USER_TOP && user_span(p, rsp - 1, 1, WRITE);
}

/* The source is the only current CR3 on this vCPU. Revoke it before publishing the target. */
static int64_t move_page_checked(struct process *src, unsigned dst_id, uint64_t from, uint64_t to) {
    uint64_t args[5] = {from, to, id(src), dst_id, (uintptr_t)pages};
    int64_t rc = ud_aln_move_page((uint8_t *)table, sizeof table, owners, sizeof owners,
                                  (const uint8_t *)args, sizeof args);
    if (rc == -999) os_panic("move ownership");
    if (rc == 0) {
        invlpg(from);
        ++src->moves;
    }
    return rc;
}

static int64_t fs_call(struct process *p, uint64_t op, uint64_t addr) {
    struct kv_request *u = user_span(p, addr, sizeof(*u), WRITE);
    if (!u) return -14;
    struct kv_request r;
    memcpy(&r, u, sizeof(r));
    if (r.key_len > sizeof(r.key) || r.value_len > sizeof(r.value)) return -22;
    if (os_fs_ensure() < 0) return -19;
    if (op == SYS_FS_PUT) return alienfs_put(r.key, r.key_len, r.value, r.value_len);
    if (op == SYS_FS_DEL) return alienfs_del(r.key, r.key_len);
    uint64_t next = 0;
    int n = (op == SYS_FS_LIST) ? alienfs_list_from(r.cursor, r.value, sizeof(r.value), &next)
                                : alienfs_get(r.key, r.key_len, r.value, sizeof(r.value));
    if (n > (int)sizeof(r.value)) return -5;
    if (n >= 0 && op == SYS_FS_LIST) memcpy((uint8_t *)u + offsetof(struct kv_request, cursor), &next, sizeof(next));
    if (n > 0) memcpy((uint8_t *)u + offsetof(struct kv_request, value), r.value, (size_t)n);
    return n;
}

int os_user_syscall(struct user_regs *r) {
    if (!os_supervisor_flags_ok()) {
        os_note_entry_flag_leak();
        os_panic("syscall entry flags");
    }
    struct process *p = running;
    if (!p) os_panic("syscall outside user dispatch");
    os_note_dirty_trap(r->flags);
    if (!valid_return(p, r->rip, r->rsp)) {
        p->state = FAULTED;
        p->status = -1;
        os_print("elf fault: invalid syscall return state\n");
        return 1;
    }
    uint64_t op = r->rax;
    r->flags = (r->flags & USER_FLAGS) | 2;
    int64_t act = ud_aln_perform((uint8_t *)proc, sizeof proc, (uint8_t *)r, sizeof *r, (int64_t)id(p));
    if (act == 1) {
        const void *buf = user_span(p, r->rsi, r->rdx, 0);
        if (!buf || r->rdx > USER_VALUE_BYTES) {
            r->rax = (uint64_t)(int64_t)-14;
        } else {
            os_write(buf, r->rdx);
            r->rax = r->rdx;
        }
    } else if (act == 2) {
        r->rax = (uint64_t)move_page_checked(p, (unsigned)r->rax, r->rsi, r->rdx);
    } else if (act == 3) {
        r->rax = (uint64_t)fs_call(p, op, r->rsi);
    }
    if (p->state != READY || (op == SYS_YIELD && !r->rax)) {
        p->regs = *r;
        return 1;
    }
    return 0;
}

/* Only a confirmed user-origin trap may take the no-SWAPGS retirement path. */
static void retire_trap(struct process *p, uint64_t vector, uint64_t error, uintptr_t addr) {
    uint64_t args[4] = {id(p), vector, error, (uint64_t)addr};
    if (ud_aln_retire_trap((uint8_t *)proc, sizeof proc, (const uint8_t *)table, sizeof table,
                           (uint8_t *)args, sizeof args) != 1) return;
    uint8_t line[128];
    int64_t n = ud_aln_fmt_trap(line, sizeof line, (const uint8_t *)p->name, cstrlen(p->name),
                                (const uint8_t *)args, sizeof args);
    if (n > 0) {
        os_write((const char *)line, (size_t)n);
    } else {
        os_print("elf fault ");
        os_print(p->name);
        os_print(" vector=");
        os_number(vector);
        os_print("\n");
    }
}

int os_user_fault(uint64_t vector, uint64_t error, uintptr_t addr, uint64_t cs) {
    if ((cs & 3) != 3 || !running) return 0;
    retire_trap(running, vector, error, addr);
    return 1;
}

int os_user_debug_entry_fault(void) {
    /* Exact Ring-0 pre-SWAPGS RIP, verified by kernel_fault. There is no return to this user. */
    if (!running) os_panic("debug boundary outside user dispatch");
    retire_trap(running, 1, 0, 0);
    return 1;
}

static void turn(struct process *p) {
    running = p;
    os_rsp0(p->entry.kernel_sp);
    wrmsr(0xc0000102, (uintptr_t)&p->entry);
    /* No CR3 no-flush bit: even a recycled PCID or changed receiver PTE starts cold. */
    cr3((uintptr_t)table[id(p)][0] | (pcid ? id(p) + 1 : 0));
    os_enter_user(&p->regs);
    cr3((uintptr_t)pml4);
    wrmsr(0xc0000102, 0);
    os_rsp0_reset();
    running = NULL;
    if (!alive(p)) release_pages(p);
}

static int schedule(void) {
    for (unsigned rounds = 0; rounds < USER_SCHED_ROUNDS; ++rounds) {
        int again = 0;
        for (unsigned i = 0; i < NPROC; ++i) {
            if (proc[i].state != READY) continue;
            again = 1;
            turn(&proc[i]);
        }
        if (!again) return 1;
    }
    return 0;
}

static void drop(struct process *p) {
    if (!alive(p)) return;
    p->state = EXITED;
    release_pages(p);
}

static int run_service(void) {
    if (schedule() && proc[0].state == WAITING) return 1;
    drop(&proc[0]);
    return 0;
}

static int start_service(uint64_t role) {
    return proc[0].state == WAITING || (load(&proc[0], &kv, CAP_CONSOLE | CAP_RECV | CAP_FS, role) && run_service());
}

int os_kv_start(void) { return start_service(0); }

/* Check a fixed-size snapshot before publishing any untrusted reply to the shell. */
int os_kv_call(unsigned op, struct kv_request *r) {
    if (proc[0].state != WAITING || r->key_len > USER_KEY_BYTES || r->value_len > USER_VALUE_BYTES) return 0;
    void *box = user_span(&proc[0], USER_PRIVATE, sizeof(*r), WRITE);
    if (!box) return 0;
    memcpy(box, r, sizeof(*r));
    if (ud_aln_enqueue((uint8_t *)proc, sizeof proc, 0, op) || !run_service()) return 0;
    struct kv_request reply;
    memcpy(&reply, box, sizeof(reply));
    if (ud_aln_kv_reply_ok((const uint8_t *)r, sizeof *r, (const uint8_t *)&reply, sizeof reply, op) == 1) {
        *r = reply;
        return 1;
    }
    drop(&proc[0]);
    return 0;
}

/* Run two independent address spaces, then check exact transitions and work counts. */
static int pair(unsigned left, unsigned right, int demo) {
    struct process *a = &proc[1], *b = &proc[2];
    if (!load(a, &mover, CAP_RECV, left) || !load(b, &mover, CAP_RECV, right)) goto fail;
    ud_aln_grant_peer((uint8_t *)proc, sizeof proc, 1, 2);
    ud_aln_grant_peer((uint8_t *)proc, sizeof proc, 2, 1);
    if (left != BENCH_SYS && !alloc_page(a, USER_MOVE, WRITE | NX)) goto fail;
    if (schedule() && ud_aln_pair_ok((const uint8_t *)proc, sizeof proc, left, demo) == 1) return 1;
fail:
    drop(a);
    drop(b);
    return 0;
}

/* Exercise alias permissions without ever running the test process. */
static int verify_rx_alias(void) {
    struct process *p = &proc[3];
    if (!load(p, &rogue, 0, ROGUE_KERNEL)) return 0;
    uint64_t args[5] = {(uintptr_t)pages, id(p) + 1u, 0, 0, 0};
    int valid = ud_aln_rx_alias_ok((const uint8_t *)table[id(p)][3], sizeof(table[0][3]),
                                   (const uint8_t *)kernel_pt, sizeof kernel_pt) > 0;
    /* Exercise the same guard assembly relies on, without executing an invalid return. */
    valid &= valid_return(p, p->regs.rip, USER_TOP) &&
             !valid_return(p, USER_STACK, USER_TOP) &&
             !valid_return(p, p->regs.rip, USER_STACK) &&
             !valid_return(p, p->regs.rip, USER_TOP + 1) &&
             !valid_return(p, UINT64_C(0x800000000000), USER_TOP) &&
             !valid_return(p, p->regs.rip, UINT64_C(0x800000000000));
    /* Synthetic PA 0, kernel RAM, and unowned pool aliases must all fail ownership checks. */
    valid &= ud_aln_verify_rx_guards((uint8_t *)table[id(p)][3], sizeof(table[0][3]),
                                     owners, sizeof owners, (uint8_t *)args, sizeof args) == 1;
    drop(p);
    return valid;
}

static int run_expect(struct process *p, const struct image *img, unsigned rights, uint64_t role,
                      int quiet, int64_t want_st, int64_t want_status) {
    if (!load(p, img, rights, role)) return 0;
    p->quiet_fault = quiet;
    if (schedule() && p->state == want_st && p->status == want_status) return 1;
    drop(p);
    return 0;
}

/* Run context-switch, live Ring-3 AC/DF, and UMIP witnesses, then read back privileged state. */
static void run_verify_arch(void) {
    struct process *a = &proc[1], *b = &proc[2], *rf = &proc[3];
    if (!load(a, &mover, 0, SEGMENT_SET) || !load(b, &mover, 0, SEGMENT_CHECK) || !schedule()) {
        drop(a);
        drop(b);
        os_print("error: invalid ELF arch state\n");
        return;
    }
    uint64_t dirty_before = dirty_traps;
    dirty_flag_bits = 0;
    if (!run_expect(rf, &rogue, 0, ROGUE_FLAGS, 0, FAULTED, 6) ||
        dirty_traps - dirty_before != 3u || dirty_flag_bits != ((UINT64_C(1) << 10) | (UINT64_C(1) << 18)) ||
        flag_leaks != 0u) {
        os_print("elf-arch: AC/DF flag-leak witness failed\nerror: invalid ELF arch state\n");
        return;
    }
    umip_vec = 0;
    if ((cr4_protection & CR4_UMIP) != 0u) {
        if (!run_expect(rf, &rogue, 0, ROGUE_UMIP, 1, FAULTED, 13)) {
            os_print("elf-arch: UMIP did not trap sgdt\nerror: invalid ELF arch state\n");
            return;
        }
        umip_vec = (uint64_t)rf->status;
    }
    if (!os_debug_gate_ok()) {
        os_print("elf-arch: unexpected TSS or IDT\nerror: invalid ELF arch state\n");
        return;
    }
    uint16_t ds, es, ss, fs, gs;
    uintptr_t cr0, cr4;
    __asm__ volatile("mov %%ds,%0; mov %%es,%1; mov %%ss,%2; mov %%fs,%3; mov %%gs,%4"
                     : "=r"(ds), "=r"(es), "=r"(ss), "=r"(fs), "=r"(gs));
    __asm__ volatile("mov %%cr0,%0; mov %%cr4,%1" : "=r"(cr0), "=r"(cr4));
    uint64_t args[33] = {
        (uintptr_t)__kernel_text_start, (uintptr_t)__kernel_text_end,
        (uintptr_t)__kernel_ro_end, (uintptr_t)pages, (uintptr_t)pages + sizeof(pages),
        (uintptr_t)__bss_end, (uintptr_t)__alien_leaves_vma, (uintptr_t)__alien_leaves_end,
        ds, es, ss, fs, gs, cr0, cr4, cr4_protection, rdmsr(0xc0000080),
        rdmsr(0xc0000100), rdmsr(0xc0000101), rdmsr(0xc0000102),
        amd_syscall ? rdmsr(0xc0000083) : 0, sep ? rdmsr(0x174) : 0,
        sep ? rdmsr(0x175) : 0, sep ? rdmsr(0x176) : 0, (uint64_t)amd_syscall, (uint64_t)sep,
        dirty_traps, flag_leaks, (cr4_protection & CR4_SMEP) != 0u,
        (cr4_protection & CR4_SMAP) != 0u, (cr4_protection & CR4_UMIP) != 0u, umip_vec,
        (uint64_t)(a->state == EXITED && b->state == EXITED && !a->status && !b->status && a->y == 1)
    };
    uint8_t out[160];
    int64_t n = ud_aln_arch_check_fmt((const uint8_t *)kernel_pt, sizeof kernel_pt,
                                      (const uint8_t *)args, sizeof args, out, sizeof out);
    if (n > 0) os_write((const char *)out, (size_t)n);
}

/* Give the test only the local rights its invalid-buffer calls must pass before validation. */
static int verify_user_pointers(void) {
    struct process *p = &proc[3], *a = &proc[1], *b = &proc[2];
    if (proc[0].state != WAITING || !user_span(&proc[0], USER_PRIVATE, 1, WRITE)) return 0;
    if (!load(p, &rogue, CAP_CONSOLE | CAP_FS, ROGUE_POINTERS) || user_span(p, USER_PRIVATE, 1, 0) ||
        !schedule() || p->state != EXITED || p->status) {
        drop(p);
        return 0;
    }
    if (alive(a) || alive(b) || !load(a, &mover, 0, DEMO_SEND) || !load(b, &mover, 0, DEMO_RECV)) {
        drop(a);
        drop(b);
        return 0;
    }
    uint64_t margs[5] = {(uintptr_t)pages, 0, 0, 0, 0};
    int ok = ud_aln_verify_move_bounds((uint8_t *)table, sizeof table, owners, sizeof owners,
                                       (uint8_t *)margs, sizeof margs) == 1;
    drop(a);
    drop(b);
    return ok;
}

int os_user_command(const char *cmd, char *args) {
    int64_t idc = ud_aln_classify_cmd((const uint8_t *)cmd, cstrlen(cmd), *args != 0);
    if (!idc) return 0;
    uint8_t out[160], pbuf[960];
    if (idc == 1) {
        int64_t meta = (proc[0].state & 0xFF) | (((cr4_protection & CR4_UMIP) != 0u) << 8);
        int64_t r = ud_aln_rogue_plan((const uint8_t *)args, cstrlen(args), out, sizeof out, meta);
        if (r < 0) {
            os_write((const char *)out, (size_t)(-r));
            return 1;
        }
        if (!run_expect(&proc[3], &rogue, 0, (unsigned)(r & 0xFF), 0, FAULTED, r >> 8))
            os_print("error: unexpected rogue result\n");
        return 1;
    }
    if (idc == 8) {
        run_verify_arch();
        return 1;
    }
    int ok = 0;
    switch (idc) {
    case 2: ok = os_kv_start(); break;
    case 3: ok = (proc[0].state == WAITING); break;
    case 4: ok = pcid; break;
    case 5:
        pbuf[0] = 0;
        ok = (ud_aln_elf_neg_test(elf_rogue, (uintptr_t)elf_rogue_end - (uintptr_t)elf_rogue,
                                  elf_test_copy, sizeof elf_test_copy, pbuf, sizeof pbuf) == 1) && verify_rx_alias();
        break;
    case 6:
        pbuf[0] = 1;
        ok = ud_aln_elf_neg_test(elf_kv, (uintptr_t)elf_kv_end - (uintptr_t)elf_kv,
                                 elf_test_copy, sizeof elf_test_copy, pbuf, sizeof pbuf) == 1;
        break;
    case 7: ok = verify_user_pointers(); break;
    case 9:
        ok = !alive(&proc[0]) && !start_service(KV_TEST_BUDGET) && proc[0].state == EXITED &&
             proc[0].y == USER_SCHED_ROUNDS &&
             ud_aln_service_clean((const uint8_t *)table[0][3], sizeof(table[0][3]), owners, sizeof owners) == 1 &&
             ud_aln_verify_kv_bounds(pbuf, 32, pbuf + 32, 32) == 1;
        break;
    case 10: case 11: ok = pair(idc == 10 ? DEMO_SEND : DEMO_SEND_WRITE, DEMO_RECV, 1); break;
    case 12: ok = pair(BENCH_SYS, BENCH_SYS, 0); break;
    case 13: ok = pair(BENCH_SEND, BENCH_RECV, 0); break;
    }
    int64_t n = ud_aln_ucmd_msg(out, sizeof out, idc, ok);
    if (n > 0) os_write((const char *)out, (size_t)n);
    return 1;
}
