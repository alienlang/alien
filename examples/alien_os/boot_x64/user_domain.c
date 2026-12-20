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
#define USER UINT64_C(4)
#define MOVED UINT64_C(512) /* Software bit; no frame address retained in a tombstone. */
#define NX (UINT64_C(1) << 63)
#define ADDR UINT64_C(0x000ffffffffff000)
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
_Static_assert(sizeof(struct user_regs) == 128 && offsetof(struct user_regs, rip) == 104 &&
               offsetof(struct user_regs, rsp) == 120, "assembly syscall/spill layout");

struct entry_data { uintptr_t kernel_sp, user_sp; };
_Static_assert(offsetof(struct entry_data, user_sp) == 8, "SWAPGS entry layout");
struct cap { uint64_t handle, parent, generation; unsigned rights, target; };
enum state { UNUSED, READY, WAITING, EXITED, FAULTED };
struct process {
    struct entry_data entry;
    struct user_regs regs;
    struct cap caps[NCAP];
    uint64_t generation, next_handle, message;
    uint64_t y, moves;
    int full, status, quiet_fault;
    enum state state;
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
static uint64_t dirty_traps, dirty_flag_bits, flag_leaks;
static uint64_t umip_vec; /* vector of the last live Ring-3 sgdt witness (13 = #GP), 0 when UMIP is off */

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
extern int64_t ud_aln_mutate_elf(uint8_t *buf, uint64_t n, int64_t fault, int64_t phoff, int64_t size);
extern int64_t ud_aln_cap_find(const uint8_t *caps, uint64_t n, int64_t h);
extern int64_t ud_aln_cap_revoke(uint8_t *caps, uint64_t n, int64_t parent_h, int64_t target_h);
extern int64_t ud_aln_kv_reply_ok(const uint8_t *req, uint64_t rn, const uint8_t *rep, uint64_t pn, int64_t op);
extern int64_t ud_aln_protect_kernel(uint8_t *kpt, uint64_t kn, uint8_t *pd_mmio, uint64_t mn,
                                     const uint8_t *args, uint64_t an);
extern int64_t ud_aln_kernel_mappings_ok(const uint8_t *kpt, uint64_t kn, const uint8_t *args, uint64_t an);
extern int64_t ud_aln_verify_kv_bounds(uint8_t *req, uint64_t rn, uint8_t *rep, uint64_t pn);
extern int64_t ud_aln_new_tables(uint8_t *tbl, uint64_t tn, const uint8_t *args, uint64_t an);
extern int64_t ud_aln_cap_mint(uint8_t *caps, uint64_t cn, const uint8_t *args, uint64_t an);
extern int64_t ud_aln_user_span(const uint8_t *pt, uint64_t pn, const uint8_t *owners, uint64_t on,
                                const uint8_t *args, uint64_t an);
extern int64_t ud_aln_rx_alias_ok(const uint8_t *pt, uint64_t pn, const uint8_t *kpt, uint64_t kn);
extern int64_t ud_aln_reject_wx(const uint8_t *elf, uint64_t en, uint8_t *copy, uint64_t cn,
                                uint8_t *pbuf, uint64_t pn);
extern int64_t ud_aln_valid_return(const uint8_t *pt, uint64_t pn, const uint8_t *owners, uint64_t on,
                                   const uint8_t *args, uint64_t an);
extern int64_t ud_aln_alloc_page(uint8_t *pt, uint64_t pn, uint8_t *owners, uint64_t on,
                                 const uint8_t *args, uint64_t an);
extern int64_t ud_aln_service_clean(const uint8_t *pt, uint64_t pn, const uint8_t *owners, uint64_t on);

_Static_assert(sizeof(struct cap) == 32 && offsetof(struct cap, handle) == 0 &&
               offsetof(struct cap, parent) == 8 && offsetof(struct cap, generation) == 16 &&
               offsetof(struct cap, rights) == 24 && offsetof(struct cap, target) == 28 &&
               sizeof(struct kv_request) >= 32 &&
               offsetof(struct kv_request, key_len) == 0 && offsetof(struct kv_request, value_len) == 8 &&
               offsetof(struct kv_request, cursor) == 16 && offsetof(struct kv_request, result) == 24 &&
               SYS_FS_PUT == 7 && SYS_FS_GET == 8 && SYS_FS_LIST == 9 && SYS_FS_DEL == 12 &&
               USER_KEY_BYTES == 32 && USER_VALUE_BYTES == 256 && ALIENFS_RECORDS == 127 &&
               USER_BASE == 0x40000000u && USER_STACK == 0x4001f000u && USER_TOP == 0x40020000u &&
               NFRAME == 64u && RAM_PAGES == 2048u,
               "struct cap, kv_request, and syscall/VM ABI must match ud_aln_* leaves");

static inline void cr3(uint64_t value) { __asm__ volatile("mov %0,%%cr3" :: "r"(value) : "memory"); }
static inline void invlpg(uint64_t va) { __asm__ volatile("invlpg (%0)" :: "r"(va) : "memory"); }
static void wrmsr(uint32_t n, uint64_t value) { (void)boot_wrmsr((int64_t)n, (int64_t)value); }
static uint64_t rdmsr(uint32_t n) { return (uint64_t)boot_rdmsr((int64_t)n); }
static unsigned id(const struct process *p) { return (unsigned)(p - proc); }
static int alive(const struct process *p) { return p->state == READY || p->state == WAITING; }
static size_t page_ix(uint64_t va) { return (va - USER_BASE) / PAGE; }
static uint64_t *pte(const struct process *p, uint64_t va) { return &table[id(p)][3][page_ix(va)]; }

/* Demote bootstrap huge pages to supervisor RX, RO/NX, or RW/NX. Leave page zero unmapped. */
static void protect_kernel(void) {
    uint64_t args[5] = {(uintptr_t)__kernel_text_start, (uintptr_t)__kernel_text_end,
                        (uintptr_t)__kernel_ro_end, (uintptr_t)__alien_leaves_vma & ~(uintptr_t)(PAGE - 1),
                        (uintptr_t)__alien_leaves_end};
    if (ud_aln_protect_kernel((uint8_t *)kernel_pt, sizeof kernel_pt, (uint8_t *)pd_mmio, sizeof pd_mmio,
                              (const uint8_t *)args, sizeof args) != 0) os_panic("protect_kernel");
    for (unsigned i = 0; i < RAM_PAGES / 512; ++i) pd_low[i] = (uintptr_t)kernel_pt[i] | PRESENT | WRITE;
    cr3((uintptr_t)pml4);
}

/* User buffers are accessed only through supervisor aliases, so SMAP needs no bypass. */
static uintptr_t supported_cr4(uint32_t max_basic, uint32_t leaf1_c) {
    uintptr_t bits = leaf1_c & (1u << 17) ? CR4_PCIDE : 0;
    if (max_basic >= 7) {
        uint32_t a, b, c, d;
        __asm__ volatile("cpuid" : "=a"(a), "=b"(b), "=c"(c), "=d"(d) : "a"(7u), "c"(0u));
        if (b & (1u << 7)) bits |= CR4_SMEP;
        if (b & (1u << 20)) bits |= CR4_SMAP;
        if (c & (1u << 2)) bits |= CR4_UMIP;
    }
    return bits;
}

/* NX and SYSCALL are mandatory; a guest without PCID falls back to flushing whole CR3. */
void os_user_init(void) {
    uint32_t a, b, c, d;
    uintptr_t cr;
    __asm__ volatile("cpuid" : "=a"(a), "=b"(b), "=c"(c), "=d"(d) : "a"(0x80000000u));
    if (a < 0x80000001u) os_panic("CPU lacks extended features");
    __asm__ volatile("cpuid" : "=a"(a), "=b"(b), "=c"(c), "=d"(d) : "a"(0x80000001u));
    if ((d & ((1u << 20) | (1u << 11))) != ((1u << 20) | (1u << 11))) os_panic("CPU lacks NX or SYSCALL");
    wrmsr(0xc0000080, rdmsr(0xc0000080) | 0x801); /* EFER.NXE and SCE */
    wrmsr(0xc0000081, (UINT64_C(0x20) << 48) | (UINT64_C(0x18) << 32));
    wrmsr(0xc0000082, (uintptr_t)os_syscall_entry);
    wrmsr(0xc0000084, UINT64_C(0x3f7fd5)); /* IA32_FMASK: clear architectural user flags. */
    wrmsr(0xc0000100, 0); /* FS_BASE */
    wrmsr(0xc0000101, 0); /* GS_BASE; user mode never gets the kernel base. */
    wrmsr(0xc0000102, 0);
    __asm__ volatile("cpuid" : "=a"(a), "=b"(b), "=c"(c), "=d"(d) : "a"(0u));
    uint32_t max_basic = a;
    /* CSTAR is AMD/Hygon-specific; the GDT has no user compatibility code selector. */
    amd_syscall = (b == 0x68747541u && d == 0x69746e65u && c == 0x444d4163u) ||
                  (b == 0x6f677948u && d == 0x6e65476eu && c == 0x656e6975u);
    if (amd_syscall) wrmsr(0xc0000083, 0);
    __asm__ volatile("cpuid" : "=a"(a), "=b"(b), "=c"(c), "=d"(d) : "a"(1u));
    sep = (d & (1u << 11)) != 0;
    if (sep) { /* Never inherit an alternate Ring-0 entry point from the loader. */
        wrmsr(0x174, 0);
        wrmsr(0x175, 0);
        wrmsr(0x176, 0);
    }
    protect_kernel();
    cr4_protection = supported_cr4(max_basic, c);
    pcid = (cr4_protection & CR4_PCIDE) != 0;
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

static void new_tables(struct process *p) {
    uint64_t (*t)[512] = table[id(p)];
    uint64_t args[3] = {(uintptr_t)t, (uintptr_t)pd_low, (uintptr_t)pd_mmio};
    if (ud_aln_new_tables((uint8_t *)t, sizeof(table[0]), (const uint8_t *)args, sizeof args) != 0)
        os_panic("new_tables");
}

/* Executable user frames have no writable supervisor alias while runnable. These
 * edits occur under kernel PCID 0; each process CR3 entry also flushes its own tag. */
static void kernel_alias_write(uintptr_t pa, int write) {
    size_t page = pa / PAGE;
    uint64_t *entry = &kernel_pt[page / 512][page % 512];
    uint64_t old = *entry, updated = write ? old | WRITE : old & ~WRITE;
    if (old != updated) {
        *entry = updated;
        invlpg(pa);
    }
}

static void *alloc_page(struct process *p, uint64_t va, uint64_t flags) {
    uint64_t args[4] = {va, flags, (uintptr_t)pages, id(p) + 1u};
    int64_t idx = ud_aln_alloc_page((uint8_t *)table[id(p)][3], sizeof(table[0][3]),
                                    owners, sizeof owners, (const uint8_t *)args, sizeof args);
    if (idx < 0) return NULL;
    memset(pages[idx], 0, PAGE);
    return pages[idx];
}
static void release_pages(struct process *p) {
    memset(table[id(p)][3], 0, PAGE);
    if (pcid) {
        cr3((uintptr_t)table[id(p)][0] | (id(p) + 1));
        cr3((uintptr_t)pml4);
    }
    for (unsigned i = 0; i < NFRAME; ++i) {
        if (owners[i] != id(p) + 1) continue;
        kernel_alias_write((uintptr_t)pages[i], 1);
        memset(pages[i], 0, PAGE);
        owners[i] = 0;
    }
}

struct ehdr {
    uint8_t ident[16];
    uint16_t type, machine;
    uint32_t version;
    uint64_t entry, phoff, shoff;
    uint32_t flags;
    uint16_t ehsize, phentsize, phnum, shentsize, shnum, shstrndx;
};
struct phdr { uint32_t type, flags; uint64_t off, va, pa, filesz, memsz, align; };
_Static_assert(sizeof(struct ehdr) == 64 && sizeof(struct phdr) == 56, "ELF64 LE layouts");

/* Parse all headers and the entry point in freestanding Typed Alien-S before creating an address space. */
static int elf_plan(const uint8_t *elf, size_t n, struct ehdr *h, struct phdr plan[16]) {
    uint8_t buf[sizeof(*h) + 16 * sizeof(*plan)];
    int rc = (int)ud_aln_elf_plan(elf, n, buf, sizeof buf);
    if (rc == 0) {
        memcpy(h, buf, sizeof(*h));
        memcpy(plan, buf + sizeof(*h), (size_t)h->phnum * sizeof(*plan));
    }
    return rc;
}

static int load_segment(struct process *p, const uint8_t *elf, const struct phdr *s) {
    if (!s->memsz) return 1;
    size_t copied = 0;
    uint64_t base = s->va & ~(uint64_t)(PAGE - 1), off = s->va & (PAGE - 1);
    uint64_t flags = (s->flags & 1 ? 0 : NX) | (s->flags & 2 ? WRITE : 0);
    for (; base < s->va + s->memsz; base += PAGE, off = 0) {
        uint8_t *dst = alloc_page(p, base, flags | NX);
        if (!dst) return 0;
        size_t take = s->filesz - copied;
        if (take > PAGE - off) take = PAGE - off;
        if (take) memcpy(dst + off, elf + s->off + copied, take);
        if (s->flags & 1) {
            kernel_alias_write((uintptr_t)dst, 0);
            *pte(p, base) &= ~NX;
        }
        copied += take;
    }
    return 1;
}

static int load(struct process *p, const struct image *image, unsigned roles, uint64_t arg) {
    struct ehdr h;
    struct phdr plan[16];
    if (alive(p) || p->generation == UINT64_MAX ||
        elf_plan(image->start, (uintptr_t)image->end - (uintptr_t)image->start, &h, plan)) return 0;
    uint64_t generation = p->generation + 1;
    memset(p, 0, sizeof(*p));
    p->generation = generation;
    p->name = image->name;
    p->entry.kernel_sp = (uintptr_t)stacks[id(p)] + sizeof(stacks[0]);
    p->caps[0] = (struct cap){0, 0, generation, roles | CAP_RUN, id(p)};
    p->next_handle = 2;
    new_tables(p);
    for (unsigned i = 0; i < h.phnum; ++i) {
        if (!load_segment(p, image->start, &plan[i])) goto fail;
    }
    if (!alloc_page(p, USER_STACK, WRITE | NX)) goto fail;
    p->regs = (struct user_regs){.rip = h.entry, .rsp = USER_TOP, .flags = 2, .rdi = arg};
    p->state = READY;
    return 1;
fail:
    release_pages(p);
    return 0;
}

/* A user leaf may address only a private frame currently owned by this process. */
static int frame_owned(struct process const *p, uintptr_t pa) {
    uintptr_t offset = pa - (uintptr_t)pages;
    return offset < sizeof(pages) && owners[offset / PAGE] == id(p) + 1;
}

/* Check a complete one-page user span before doing any I/O, then use its supervisor alias. */
static void *user_span(const struct process *p, uint64_t va, size_t n, uint64_t required) {
    uint64_t args[5] = {va, n, required, (uintptr_t)pages, id(p) + 1u};
    int64_t pa = ud_aln_user_span((const uint8_t *)table[id(p)][3], sizeof(table[0][3]),
                                  owners, sizeof owners, (const uint8_t *)args, sizeof args);
    return pa ? (void *)(uintptr_t)pa : NULL;
}

static struct cap *find_cap(struct process *p, uint64_t h) {
    int64_t idx = ud_aln_cap_find((const uint8_t *)p->caps, sizeof p->caps, (int64_t)h);
    return (idx >= 0) ? &p->caps[idx] : NULL;
}
static struct cap *authorize(struct process *p, uint64_t handle, unsigned right) {
    struct cap *c = find_cap(p, handle);
    if (!c || !(c->rights & right)) return NULL;
    struct process *target = &proc[c->target];
    return alive(target) && c->generation == target->generation ? c : NULL;
}
static int authorize_local(struct process *p, uint64_t handle, unsigned right) {
    struct cap *c = authorize(p, handle, right);
    return c && c->target == id(p);
}
static void grant_peer(struct process *p, struct process *peer) {
    p->caps[1] = (struct cap){1, 1, peer->generation, CAP_MOVE | CAP_SEND | CAP_GRANT, id(peer)};
}
static int64_t mint(struct process *p, uint64_t parent, uint64_t rights) {
    struct cap *c = authorize(p, parent, CAP_GRANT);
    if (!c) return -13;
    uint64_t args[6] = {parent, c->rights, c->generation, c->target, rights, p->next_handle};
    int64_t h = ud_aln_cap_mint((uint8_t *)p->caps, sizeof p->caps, (const uint8_t *)args, sizeof args);
    if (h >= 0) ++p->next_handle;
    return h;
}

/* Mark descendants before erasing the lineage via freestanding Typed Alien-S leaf. */
static int64_t revoke(struct process *p, uint64_t parent, uint64_t handle) {
    if (!authorize(p, parent, CAP_GRANT)) return -13;
    return ud_aln_cap_revoke((uint8_t *)p->caps, sizeof p->caps, (int64_t)parent, (int64_t)handle);
}

/* Deliver directly to a receiver blocked in RECV, or queue one bounded word. */
static int enqueue(struct process *p, uint64_t value) {
    if (value > INT64_MAX) return -22;
    if (p->state == WAITING) {
        p->regs.rax = value;
        p->state = READY;
    } else {
        if (p->full) return -11;
        p->message = value;
        p->full = 1;
    }
    return 0;
}

/* The source is the only current CR3 on this vCPU. Revoke it before publishing the target. */
static int64_t move_page(struct process *src, const struct cap *c, uint64_t from, uint64_t to) {
    if (from != USER_MOVE || to != USER_MOVE || c->target == id(src)) return -22;
    struct process *dst = &proc[c->target];
    uint64_t *in = pte(src, from), *out = pte(dst, to), old = *in;
    const uint64_t need = PRESENT | WRITE | USER | NX;
    if (old == MOVED) return -116;
    if ((old & need) != need || (*out != 0 && *out != MOVED)) return -22;
    uintptr_t pa = old & ADDR;
    if (!frame_owned(src, pa)) os_panic("move ownership");
    *in = MOVED;
    invlpg(from);
    owners[(pa - (uintptr_t)pages) / PAGE] = (uint8_t)(id(dst) + 1);
    *out = pa | need;
    ++src->moves;
    return 0;
}

static int64_t fs_call(struct process *p, uint64_t op, uint64_t addr) {
    struct kv_request *u = user_span(p, addr, sizeof(*u), WRITE);
    if (!u) return -14;
    struct kv_request r;
    memcpy(&r, u, sizeof(r));
    if (r.key_len > sizeof(r.key) || r.value_len > sizeof(r.value)) return -22;
    if (os_fs_ensure() < 0) return -19;
    if (op == SYS_FS_LIST) {
        uint64_t next = 0;
        int n = alienfs_list_from(r.cursor, r.value, sizeof(r.value), &next);
        if (n > (int)sizeof(r.value)) return -5;
        if (n >= 0) {
            memcpy((uint8_t *)u + offsetof(struct kv_request, cursor), &next, sizeof(next));
            memcpy((uint8_t *)u + offsetof(struct kv_request, value), r.value, (size_t)n);
        }
        return n;
    }
    if (op == SYS_FS_PUT) return alienfs_put(r.key, r.key_len, r.value, r.value_len);
    if (op == SYS_FS_DEL) return alienfs_del(r.key, r.key_len);
    int n = alienfs_get(r.key, r.key_len, r.value, sizeof(r.value));
    if (n > (int)sizeof(r.value)) return -5;
    if (n > 0) memcpy((uint8_t *)u + offsetof(struct kv_request, value), r.value, (size_t)n);
    return n;
}

static int64_t perform(struct process *p, const struct user_regs *r) {
    uint64_t op = r->rax, handle = r->rdi;
    struct cap *c;
    switch (op) {
    case SYS_CONSOLE_WRITE: {
        if (!authorize_local(p, handle, CAP_CONSOLE)) return -13;
        const void *buf = user_span(p, r->rsi, r->rdx, 0);
        if (!buf || r->rdx > USER_VALUE_BYTES) return -14;
        os_write(buf, r->rdx);
        return (int64_t)r->rdx;
    }
    case SYS_CAP_SEND:
        c = authorize(p, handle, CAP_SEND);
        return c ? enqueue(&proc[c->target], r->rsi) : -13;
    case SYS_CAP_RECV:
        if (!authorize_local(p, handle, CAP_RECV)) return -13;
        if (p->full) { p->full = 0; return (int64_t)p->message; }
        p->state = WAITING;
        return 0;
    case SYS_CAP_MINT: return mint(p, handle, r->rsi);
    case SYS_CAP_REVOKE: return revoke(p, handle, r->rsi);
    case SYS_MOVE_PAGE:
        c = authorize(p, handle, CAP_MOVE);
        return c ? move_page(p, c, r->rsi, r->rdx) : -13;
    case SYS_FS_PUT: case SYS_FS_GET: case SYS_FS_LIST: case SYS_FS_DEL:
        return authorize_local(p, handle, CAP_FS) ? fs_call(p, op, r->rsi) : -13;
    case SYS_YIELD:
        if (!authorize_local(p, handle, CAP_RUN)) return -13;
        ++p->y;
        return 0;
    case SYS_EXIT:
        if (!authorize_local(p, handle, CAP_RUN)) return -13;
        p->status = (uint8_t)r->rsi;
        p->state = EXITED;
        return 0;
    default: return -38;
    }
}

/* SYSRET faults in Ring 0 on some CPUs if RCX is noncanonical. The allowed RIP
 * and RSP windows are strictly canonical and require the matching PTE permissions. */
static int valid_return(const struct process *p, uint64_t rip, uint64_t rsp) {
    uint64_t args[4] = {rip, rsp, (uintptr_t)pages, id(p) + 1u};
    return ud_aln_valid_return((const uint8_t *)table[id(p)][3], sizeof(table[0][3]),
                               owners, sizeof owners, (const uint8_t *)args, sizeof args) == 1;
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
    r->rax = (uint64_t)perform(p, r);
    if (p->state != READY || (op == SYS_YIELD && !r->rax)) {
        p->regs = *r;
        return 1;
    }
    return 0;
}

/* Only a confirmed user-origin trap may take the no-SWAPGS retirement path. */
static void retire_trap(struct process *p, uint64_t vector, uint64_t error, uintptr_t addr) {
    p->state = FAULTED;
    int moved = vector == 14 && (error & 29) == 4 && addr >= USER_MOVE && addr < USER_MOVE + PAGE &&
                *pte(p, addr) == MOVED;
    p->status = moved ? -116 : (int)vector;
    if (p->quiet_fault) return;
    os_print("elf fault "); os_print(p->name);
    if (vector == 14) {
        os_print(moved ? " #PF ERR_MOVED" : " #PF");
        os_print(" error="); os_number(error); os_print(" addr="); os_number(addr);
    } else { os_print(" vector="); os_number(vector); }
    os_print("\n");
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
    if (proc[0].state == WAITING) return 1;
    return load(&proc[0], &kv, CAP_CONSOLE | CAP_RECV | CAP_FS, role) && run_service();
}
int os_kv_start(void) { return start_service(0); }
static int kv_lengths_ok(const struct kv_request *r) {
    return r->key_len <= USER_KEY_BYTES && r->value_len <= USER_VALUE_BYTES;
}

/* Check a fixed-size snapshot before publishing any untrusted reply to the shell. */
static int kv_reply_ok(unsigned op, const struct kv_request *req, const struct kv_request *reply) {
    return ud_aln_kv_reply_ok((const uint8_t *)req, sizeof *req,
                              (const uint8_t *)reply, sizeof *reply, (int64_t)op) == 1;
}

int os_kv_call(unsigned op, struct kv_request *r) {
    if (proc[0].state != WAITING || !kv_lengths_ok(r)) return 0;
    void *box = user_span(&proc[0], USER_PRIVATE, sizeof(*r), WRITE);
    if (!box) return 0;
    memcpy(box, r, sizeof(*r));
    if (enqueue(&proc[0], op) || !run_service()) return 0;
    struct kv_request reply;
    memcpy(&reply, box, sizeof(reply));
    if (kv_reply_ok(op, r, &reply)) { *r = reply; return 1; }
    drop(&proc[0]);
    return 0;
}

static int equal(const char *a, const char *b) {
    while (*a && *a == *b) { ++a; ++b; }
    return *a == *b;
}

/* Run two independent address spaces, then check exact transitions and work counts. */
static int pair(unsigned left, unsigned right, int demo) {
    struct process *a = &proc[1], *b = &proc[2];
    if (!load(a, &mover, CAP_RECV, left) || !load(b, &mover, CAP_RECV, right)) goto fail;
    grant_peer(a, b);
    grant_peer(b, a);
    if (left != BENCH_SYS && !alloc_page(a, USER_MOVE, WRITE | NX)) goto fail;
    if (!schedule()) goto fail;
    if (demo && a->state == FAULTED && a->status == -116 && a->moves == 1 &&
        b->state == EXITED && b->status == 0) return 1;
    if (!demo && a->state == EXITED && b->state == EXITED && !a->status && !b->status &&
        a->y == USER_BENCH_STEPS && b->y == USER_BENCH_STEPS &&
        a->moves == (left == BENCH_SYS ? 0 : USER_BENCH_STEPS) && a->moves == b->moves) return 1;
fail:
    drop(a);
    drop(b);
    return 0;
}

static int reject_wx(void) {
    uint8_t pbuf[sizeof(struct ehdr) + 16 * sizeof(struct phdr)];
    size_t n = (uintptr_t)elf_rogue_end - (uintptr_t)elf_rogue;
    return ud_aln_reject_wx(elf_rogue, n, elf_test_copy, sizeof elf_test_copy, pbuf, sizeof pbuf) == 1;
}

enum elf_fault {
    MEM_WRAP, FILE_GT_MEM, FILE_OVERRUN, OFF_WRAP, PHOFF_WRAP, LOAD_OVERLAP, SAME_PAGE_OVERLAP,
    VA_ZERO, SUPERVISOR_VA, VA_NONCANON, UPPER_VA, VA_STRADDLE, NO_READ_PERM,
    ENTRY_DATA, ENTRY_OUTSIDE, ENTRY_NONCANON
};

/* Mutate one checked ELF field at a time via freestanding Alien leaf and exercise elf_plan. */
static int reject_elf_case(enum elf_fault fault) {
    uint8_t *copy = elf_test_copy;
    size_t size = (uintptr_t)elf_kv_end - (uintptr_t)elf_kv;
    struct ehdr h;
    struct phdr plan[16];
    if (size > sizeof(elf_test_copy) || elf_plan(elf_kv, size, &h, plan) || h.phnum < 2 || !(plan[0].flags & 1)) return 0;
    memcpy(copy, elf_kv, size);
    if (ud_aln_mutate_elf(copy, size, (int64_t)fault, (int64_t)h.phoff, (int64_t)size) != 0) return 0;
    return elf_plan(copy, size, &h, plan) == -1;
}

static int verify_elf_rejections(void) {
    for (enum elf_fault f = MEM_WRAP; f <= ENTRY_NONCANON; ++f) if (!reject_elf_case(f)) return 0;
    return 1;
}

/* Exercise alias permissions without ever running the test process. */
static int verify_rx_alias(void) {
    struct process *p = &proc[3];
    if (!load(p, &rogue, 0, ROGUE_KERNEL)) return 0;
    int64_t rxc = ud_aln_rx_alias_ok((const uint8_t *)table[id(p)][3], sizeof(table[0][3]),
                                     (const uint8_t *)kernel_pt, sizeof kernel_pt);
    int valid = (rxc > 0), count = (rxc > 0) ? (int)rxc : 0;
    /* Exercise the same guard assembly relies on, without executing an invalid return. */
    valid &= valid_return(p, p->regs.rip, USER_TOP) && !valid_return(p, USER_STACK, USER_TOP) &&
             !valid_return(p, p->regs.rip, USER_STACK) && !valid_return(p, p->regs.rip, USER_TOP + 1) &&
             !valid_return(p, UINT64_C(0x800000000000), USER_TOP) &&
             !valid_return(p, p->regs.rip, UINT64_C(0x800000000000));
    /* Synthetic PA 0, kernel RAM, and unowned pool aliases must all fail ownership checks. */
    uint64_t *slot = pte(p, USER_MOVE);
    valid &= (*slot == 0) && !frame_owned(p, 0) && !frame_owned(p, 0x100000);
    *slot = PRESENT | USER | WRITE | NX;
    valid &= !user_span(p, USER_MOVE, 1, 0) && !user_span(p, USER_MOVE, 1, WRITE);
    *slot = UINT64_C(0x100000) | PRESENT | USER | WRITE | NX;
    valid &= !user_span(p, USER_MOVE, 1, 0);
    for (unsigned i = 0; i < NFRAME; ++i) {
        if (owners[i] == id(p) + 1) continue;
        *slot = (uintptr_t)pages[i] | PRESENT | USER | WRITE | NX;
        valid &= !user_span(p, USER_MOVE, 1, 0);
        break;
    }
    *slot = 0;
    drop(p);
    return count && valid;
}

static int service_budget_ok(void) {
    if (alive(&proc[0])) return 0;
    if (start_service(KV_TEST_BUDGET) || proc[0].state != EXITED || proc[0].y != USER_SCHED_ROUNDS) return 0;
    return ud_aln_service_clean((const uint8_t *)table[0][3], sizeof(table[0][3]), owners, sizeof owners) == 1;
}

static int verify_kv_bounds(void) {
    uint8_t req[32], rep[32];
    return service_budget_ok() && ud_aln_verify_kv_bounds(req, sizeof req, rep, sizeof rep) == 1;
}

static int kernel_mappings_ok(void) {
    /* Executable user frames have a read-only supervisor alias inside the pool. */
    uintptr_t pool = (uintptr_t)pages;
    uint64_t args[8] = {(uintptr_t)__kernel_text_start, (uintptr_t)__kernel_text_end,
                        (uintptr_t)__kernel_ro_end, pool, pool + sizeof(pages), (uintptr_t)__bss_end,
                        (uintptr_t)__alien_leaves_vma, (uintptr_t)__alien_leaves_end};
    return ud_aln_kernel_mappings_ok((const uint8_t *)kernel_pt, sizeof kernel_pt,
                                     (const uint8_t *)args, sizeof args) == 1;
}

/* Run context-switch, live Ring-3 AC/DF, and UMIP witnesses, then read back privileged state. */
static int verify_arch(void) {
    struct process *a = &proc[1], *b = &proc[2], *rf = &proc[3];
    if (!load(a, &mover, 0, SEGMENT_SET) || !load(b, &mover, 0, SEGMENT_CHECK) || !schedule()) {
        drop(a); drop(b); return 0;
    }
    uint64_t dirty_before = dirty_traps;
    dirty_flag_bits = 0;
    if (!load(rf, &rogue, 0, ROGUE_FLAGS) || !schedule() ||
        rf->state != FAULTED || rf->status != 6 ||
        dirty_traps - dirty_before != 3u ||
        dirty_flag_bits != ((UINT64_C(1) << 10) | (UINT64_C(1) << 18)) ||
        flag_leaks != 0u) {
        drop(rf);
        os_print("elf-arch: AC/DF flag-leak witness failed\n");
        return 0;
    }
    umip_vec = 0;
    if ((cr4_protection & CR4_UMIP) != 0u) {
        if (!load(rf, &rogue, 0, ROGUE_UMIP)) {
            os_print("elf-arch: UMIP witness load failed\n");
            return 0;
        }
        rf->quiet_fault = 1;
        if (!schedule() || rf->state != FAULTED || rf->status != 13) {
            drop(rf);
            os_print("elf-arch: UMIP did not trap sgdt\n");
            return 0;
        }
        umip_vec = (uint64_t)rf->status;
    }
    uint16_t ds, es, ss, fs, gs;
    uintptr_t cr0, cr4;
    __asm__ volatile("mov %%ds,%0; mov %%es,%1; mov %%ss,%2; mov %%fs,%3; mov %%gs,%4"
                     : "=r"(ds), "=r"(es), "=r"(ss), "=r"(fs), "=r"(gs));
    __asm__ volatile("mov %%cr0,%0; mov %%cr4,%1" : "=r"(cr0), "=r"(cr4));
    if (!os_debug_gate_ok()) { os_print("elf-arch: unexpected TSS or IDT\n"); return 0; }
    if (!kernel_mappings_ok()) { os_print("elf-arch: unexpected kernel mappings\n"); return 0; }
    if ((cr4 & (CR4_UMIP | CR4_PCIDE | CR4_SMEP | CR4_SMAP)) != cr4_protection) {
        os_print("elf-arch: unexpected CR4 protection\n"); return 0;
    }
    return a->state == EXITED && b->state == EXITED && !a->status && !b->status && a->y == 1 &&
           ds == 0x10 && es == 0x10 && ss == 0x10 && !fs && !gs && (cr0 & 0x1000a) == 0x1000a && (rdmsr(0xc0000080) & 0x801) == 0x801 &&
           !rdmsr(0xc0000100) && !rdmsr(0xc0000101) && !rdmsr(0xc0000102) &&
           (!amd_syscall || !rdmsr(0xc0000083)) &&
           (!sep || (!rdmsr(0x174) && !rdmsr(0x175) && !rdmsr(0x176)));
}

static void rogue_command(const char *arg) {
    unsigned test = equal(arg, "kernel") ? ROGUE_KERNEL : equal(arg, "sibling") ? ROGUE_SIBLING :
                    equal(arg, "wx") ? ROGUE_RX_WRITE : equal(arg, "nx") ? ROGUE_NX :
                    equal(arg, "divide") ? ROGUE_DIVIDE : equal(arg, "flags") ? ROGUE_FLAGS :
                    equal(arg, "umip") ? ROGUE_UMIP : 0;
    if (!test || (test == ROGUE_SIBLING && proc[0].state != WAITING)) {
        os_print("error: elf-rogue <kernel|sibling|wx|nx|divide|flags|umip> (sibling requires kv-svc)\n"); return;
    }
    if (test == ROGUE_UMIP && !(cr4_protection & CR4_UMIP)) {
        os_print("umip=off\n"); return;
    }
    struct process *p = &proc[3];
    int want = test == ROGUE_DIVIDE ? 0 : test == ROGUE_FLAGS ? 6 : test == ROGUE_UMIP ? 13 : 14;
    if (load(p, &rogue, 0, test) && schedule() && p->state == FAULTED && p->status == want) return;
    drop(p);
    os_print("error: unexpected rogue result\n");
}

/* Exercise move_page rejection paths without running the test processes: unowned page,
 * self-move, occupied destination, valid transfer, double-move (-116), and post-move span check. */
static int verify_move_boundaries(void) {
    struct process *a = &proc[1], *b = &proc[2];
    if (alive(a) || alive(b)) return 0;
    if (!load(a, &mover, 0, DEMO_SEND) || !load(b, &mover, 0, DEMO_RECV)) {
        drop(a); drop(b); return 0;
    }
    grant_peer(a, b);
    struct cap self_cap = {.handle = 9, .generation = a->generation, .rights = CAP_MOVE, .target = id(a)};
    int ok = move_page(a, &a->caps[1], USER_MOVE, USER_MOVE) == -22; /* Source unmapped/unowned. */
    if (ok && alloc_page(a, USER_MOVE, WRITE | NX) && alloc_page(b, USER_MOVE, WRITE | NX)) {
        ok &= move_page(a, &a->caps[1], USER_MOVE, USER_MOVE) == -22; /* Occupied destination rejected. */
        ok &= move_page(a, &a->caps[1], USER_STACK, USER_MOVE) == -22;
        ok &= move_page(a, &a->caps[1], USER_MOVE, USER_STACK) == -22;
    } else ok = 0;
    /* Free b's page at USER_MOVE and verify valid move, double-move (-116), self-move (-22 on MOVED), and spans. */
    if (ok) {
        uintptr_t bpa = *pte(b, USER_MOVE) & ADDR;
        *pte(b, USER_MOVE) = 0;
        owners[(bpa - (uintptr_t)pages) / PAGE] = 0;
        ok &= move_page(a, &a->caps[1], USER_MOVE, USER_MOVE) == 0;
        ok &= move_page(a, &a->caps[1], USER_MOVE, USER_MOVE) == -116;
        /* With *in == MOVED, peer move returns -116 while self-move must still reject with -22. */
        ok &= move_page(a, &self_cap, USER_MOVE, USER_MOVE) == -22;
        ok &= !user_span(a, USER_MOVE, 1, 0) && user_span(b, USER_MOVE, 1, WRITE) != NULL;
    }
    drop(a);
    drop(b);
    return ok;
}

/* Give the test only the local rights its invalid-buffer calls must pass before validation. */
static int verify_user_pointers(void) {
    struct process *p = &proc[3];
    if (proc[0].state != WAITING || !user_span(&proc[0], USER_PRIVATE, 1, WRITE)) return 0;
    if (load(p, &rogue, CAP_CONSOLE | CAP_FS, ROGUE_POINTERS) &&
        !user_span(p, USER_PRIVATE, 1, 0) && schedule() && p->state == EXITED && !p->status &&
        verify_move_boundaries()) return 1;
    drop(p);
    return 0;
}

int os_user_command(const char *cmd, char *args) {
    if (equal(cmd, "elf-rogue")) rogue_command(args);
    else if (*args) return 0;
    else if (equal(cmd, "elf-start")) os_print(os_kv_start() ? "elf-start ok\n" : "error: elf-start failed\n");
    else if (equal(cmd, "elf-ps"))
        os_print(proc[0].state == WAITING ? "elf kv-svc waiting\n" : "elf kv-svc inactive\n");
    else if (equal(cmd, "elf-pcid")) os_print(pcid ? "pcid=on\n" : "pcid=off\n");
    else if (equal(cmd, "elf-wx")) os_print(reject_wx() && verify_rx_alias() ?
                                          "elf rejected PF_W|PF_X\n" : "error: W^X regression\n");
    else if (equal(cmd, "elf-invalid")) os_print(verify_elf_rejections() ?
                                               "elf-invalid ok\n" : "error: malformed ELF accepted\n");
    else if (equal(cmd, "elf-pointer-check")) os_print(verify_user_pointers() ?
                                       "elf-pointer-check ok\n" : "error: syscall pointer guard regression\n");
    else if (equal(cmd, "elf-arch")) {
        if (verify_arch()) {
            os_print("elf-arch ok dirty_traps="); os_number(dirty_traps);
            os_print(" flag_leaks="); os_number(flag_leaks);
            os_print(" smep="); os_number((cr4_protection & CR4_SMEP) != 0u);
            os_print(" smap="); os_number((cr4_protection & CR4_SMAP) != 0u);
            os_print(" umip="); os_number((cr4_protection & CR4_UMIP) != 0u);
            os_print(" umip_vec="); os_number(umip_vec); os_print("\n");
        } else {
            os_print("error: invalid ELF arch state\n");
        }
    }
    else if (equal(cmd, "elf-kv-bounds")) os_print(verify_kv_bounds() ?
                                                   "elf-kv-bounds ok\n" : "error: invalid KV bounds\n");
    else if (equal(cmd, "elf-move") || equal(cmd, "elf-move-write")) {
        unsigned role = equal(cmd, "elf-move") ? DEMO_SEND : DEMO_SEND_WRITE;
        os_print(pair(role, DEMO_RECV, 1) ? "elf-move ok: receiver verified page\n" : "error: elf-move failed\n");
    }
    else if (equal(cmd, "elf-bench-sys"))
        os_print(pair(BENCH_SYS, BENCH_SYS, 0) ? "elf-bench-sys ok\n" : "error: elf-bench-sys failed\n");
    else if (equal(cmd, "elf-bench-move"))
        os_print(pair(BENCH_SEND, BENCH_RECV, 0) ? "elf-bench-move ok\n" : "error: elf-bench-move failed\n");
    else return 0;
    return 1;
}
