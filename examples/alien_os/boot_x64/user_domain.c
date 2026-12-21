/* Single-vCPU address spaces, capability tables, and cooperative Ring-3 scheduler.
 * Service calls, Ring-3 pair/arch/pointer/alias tests, page release/load, FS copies, and elf-*
 * commands run verified dual-arch Typed Alien-S leaves (boot-extra-leaves.o). */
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

_Static_assert(USER_KEY_BYTES == ALIENFS_KEY_MAX && USER_VALUE_BYTES == ALIENFS_VALUE_MAX &&
               sizeof(struct kv_request) <= PAGE, "kernel and service agree on filesystem limits");
_Static_assert(USER_BASE < ELF_END && ELF_END <= USER_STACK && USER_STACK < USER_TOP &&
               ((USER_BASE | ELF_END | USER_STACK | USER_TOP) & (PAGE - 1)) == 0 &&
               ELF_END - USER_BASE <= 32u * PAGE && USER_TOP - USER_BASE <= 512u * PAGE,
               "ELF page mask and user page table cover their entire address windows");
_Static_assert(DEMO_SEND < 256 && DEMO_SEND_WRITE < 256 && DEMO_RECV < 256 &&
               BENCH_SYS < 256 && BENCH_SEND < 256 && BENCH_RECV < 256 &&
               ROGUE_UMIP < 256 && KV_TEST_BUDGET < 256,
               "user role enum values must fit in 8-bit ud_aln_proc_op metadata");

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
enum ud_act {
    UD_ACT_DONE = 0, UD_ACT_LOAD = 1, UD_ACT_ENTER = 2, UD_ACT_DROP = 3, UD_ACT_PT = 4,
    UD_ACT_NEG_ELF = 6, UD_ACT_RX_ALIAS = 7, UD_ACT_BOX = 8, UD_ACT_ARCH = 9, UD_ACT_VALID_RET = 10
};
struct process {
    struct entry_data entry;
    struct user_regs regs;
    struct cap caps[NCAP];
    uint64_t generation, next_handle, message, y, moves;
    int64_t state, status, full, quiet_fault;
    const char *name;
};
struct ud_ctx {
    uint8_t out[160];
    uint64_t act[8], args[36];
    struct kv_request req, rep;
    uint64_t phase, op, v[6];
    uint64_t pcid, cr4_prot, dirty_traps, dirty_flag_bits, flag_leaks, umip_vec, pages_va, ret_mode;
};
static const struct { const uint8_t *start, *end; const char *name; } imgs[3] = {
    {elf_kv, elf_kv_end, "kv-svc"},
    {elf_mover, elf_mover_end, "mover-worker"},
    {elf_rogue, elf_rogue_end, "rogue-fault"},
};

/* Physical addresses are identity aliases reachable only from supervisor mode. */
static _Alignas(PAGE) uint64_t kernel_pt[RAM_PAGES / 512][512];
static _Alignas(PAGE) uint64_t table[NPROC][4][512] __attribute__((section(".bss.cold")));
static _Alignas(PAGE) uint8_t pages[NFRAME][PAGE] __attribute__((section(".bss.cold")));
static _Alignas(PAGE) uint8_t stacks[NPROC][2 * PAGE] __attribute__((section(".bss.cold")));
static uint8_t elf_test_copy[16384] __attribute__((section(".bss.cold")));
static uint8_t owners[NFRAME], pbuf[2048] __attribute__((section(".bss.cold")));
static struct process proc[NPROC], *running;
static struct ud_ctx uctx __attribute__((section(".bss.cold")));
static int sep, amd_syscall;

extern int64_t boot_wrmsr(int64_t, int64_t), hal_cpuid_decode(uint8_t *, uint64_t);
extern int64_t hal_init_msrs(int64_t, int64_t, int64_t), hal_read_arch_msrs(uint8_t *, uint64_t, int64_t, int64_t);
extern int64_t ud5_buf_op(uint8_t *, uint64_t, uint8_t *, uint64_t, uint8_t *, uint64_t);
extern int64_t ud5_fs_copy(uint8_t *, uint64_t, uint8_t *, uint64_t, int64_t);
extern int64_t ud5_syscall_step(uint8_t *, uint64_t, uint8_t *, uint64_t, int64_t);
extern int64_t ud5_cmd_init(const uint8_t *, uint64_t, const uint8_t *, uint64_t, uint8_t *, uint64_t);
extern int64_t ud5_cmd_step(uint8_t *, uint64_t, uint8_t *, uint64_t, uint8_t *, uint64_t);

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
               sizeof(struct kv_request) == 320 &&
               offsetof(struct kv_request, key_len) == 0 && offsetof(struct kv_request, value_len) == 8 &&
               offsetof(struct kv_request, cursor) == 16 && offsetof(struct kv_request, result) == 24 &&
               SYS_FS_PUT == 7 && SYS_FS_GET == 8 && SYS_FS_LIST == 9 && SYS_FS_DEL == 12 &&
               USER_KEY_BYTES == 32 && USER_VALUE_BYTES == 256 && ALIENFS_RECORDS == 127 &&
               ROGUE_KERNEL == 6 && ROGUE_UMIP == 17 && USER_BENCH_STEPS == 256u && USER_SCHED_ROUNDS == 264u &&
               USER_BASE == 0x40000000u && USER_MOVE == 0x40010000u &&
               USER_STACK == 0x4001f000u && USER_TOP == 0x40020000u && NFRAME == 64u && RAM_PAGES == 2048u,
               "struct process, cap, kv_request, and VM ABI must match ud_aln_* leaves");
_Static_assert(sizeof(struct ud_ctx) == 1280 && offsetof(struct ud_ctx, out) == 0 &&
               offsetof(struct ud_ctx, act) == 160 && offsetof(struct ud_ctx, args) == 224 &&
               offsetof(struct ud_ctx, req) == 512 && offsetof(struct ud_ctx, rep) == 832 &&
               offsetof(struct ud_ctx, phase) == 1152 && offsetof(struct ud_ctx, op) == 1160 &&
               offsetof(struct ud_ctx, v) == 1168 && offsetof(struct ud_ctx, pcid) == 1216 &&
               offsetof(struct ud_ctx, cr4_prot) == 1224 && offsetof(struct ud_ctx, dirty_traps) == 1232 &&
               offsetof(struct ud_ctx, dirty_flag_bits) == 1240 && offsetof(struct ud_ctx, flag_leaks) == 1248 &&
               offsetof(struct ud_ctx, umip_vec) == 1256 && offsetof(struct ud_ctx, pages_va) == 1264 &&
               offsetof(struct ud_ctx, ret_mode) == 1272,
               "struct ud_ctx ABI layout must match ud5_* leaves");

static inline void cr3(uint64_t value) { __asm__ volatile("mov %0,%%cr3" :: "r"(value) : "memory"); }
static inline void invlpg(uint64_t va) { __asm__ volatile("invlpg (%0)" :: "r"(va) : "memory"); }
static void wrmsr(uint32_t n, uint64_t value) { (void)boot_wrmsr((int64_t)n, (int64_t)value); }
static unsigned id(const struct process *p) { return (unsigned)(p - proc); }
static uint64_t *pte(const struct process *p, uint64_t va) { return &table[id(p)][3][(va - USER_BASE) / PAGE]; }

static int64_t buf_op(void *b1, size_t n1, void *b2, size_t n2, void *b3, size_t n3, uint64_t op) {
    memcpy((uint8_t *)b3 + n3 - 8, &op, 8);
    return ud5_buf_op(b1, n1, b2, n2, b3, n3);
}

void os_note_entry_flag_leak(void) { ++uctx.flag_leaks; }

void os_note_dirty_trap(uint64_t saved_rflags) {
    uint64_t bits = saved_rflags & ((UINT64_C(1) << 10) | (UINT64_C(1) << 18));
    if (bits != 0u) {
        ++uctx.dirty_traps;
        uctx.dirty_flag_bits |= bits;
    }
}

/* NX and SYSCALL are mandatory; a guest without PCID falls back to flushing whole CR3. */
void os_user_init(void) {
    uintptr_t cr;
    int64_t crc = hal_cpuid_decode((uint8_t *)&uctx.act[1], 24);
    if (crc != 0) os_panic(crc == -1 ? "CPU lacks extended features" : "CPU lacks NX or SYSCALL");
    amd_syscall = (int)uctx.act[1];
    sep = (int)uctx.act[2];
    const uint64_t k[8] = {(uintptr_t)__kernel_text_start, (uintptr_t)__kernel_text_end,
                           (uintptr_t)__kernel_ro_end, (uintptr_t)pages,
                           (uintptr_t)pages + sizeof(pages), (uintptr_t)__bss_end,
                           (uintptr_t)__alien_leaves_vma, (uintptr_t)__alien_leaves_end};
    memcpy(uctx.args, k, sizeof k);
    (void)hal_init_msrs((int64_t)(uintptr_t)os_syscall_entry, amd_syscall, sep);
    wrmsr(0xc0000084, UINT64_C(0x3f7fd5)); /* IA32_FMASK: clear architectural user flags. */
    /* Demote bootstrap huge pages to supervisor RX, RO/NX, or RW/NX. Leave page zero unmapped. */
    if (buf_op(kernel_pt, sizeof kernel_pt, pd_mmio, sizeof pd_mmio, &uctx, sizeof uctx, 0) != 0)
        os_panic("protect_kernel");
    for (unsigned i = 0; i < RAM_PAGES / 512; ++i) pd_low[i] = (uintptr_t)kernel_pt[i] | PRESENT | WRITE;
    cr3((uintptr_t)pml4);
    if (uctx.cr4_prot)
        __asm__ volatile("mov %%cr4,%0; or %1,%0; mov %0,%%cr4"
                         : "=&r"(cr) : "r"((uintptr_t)uctx.cr4_prot) : "memory");
    /* These integer-only processes cannot use or observe an unsaved vector/FPU context.
     * Set TS and MP (10), including FWAIT in the disabled x87 contract. */
    __asm__ volatile("mov %%cr0,%0; or $10,%0; mov %0,%%cr0" : "=&r"(cr) :: "memory");
}

/* Executable user frames have no writable supervisor alias while runnable; restore on release. */
static void release_pages(unsigned pid) {
    memset(table[pid][3], 0, PAGE);
    if (uctx.pcid) {
        cr3((uintptr_t)table[pid][0] | (pid + 1));
        cr3((uintptr_t)pml4);
    }
    uint64_t rbuf[65] = {(uintptr_t)pages, pid + 1u};
    int64_t cnt = buf_op(owners, sizeof owners, kernel_pt, sizeof kernel_pt, rbuf, sizeof rbuf, 8);
    for (int64_t i = 0; i < cnt; ++i) {
        unsigned idx = (unsigned)(rbuf[i] & 255u);
        if (rbuf[i] >> 8) invlpg((uintptr_t)pages[idx]);
        memset(pages[idx], 0, PAGE);
    }
}

static int load(unsigned pid, unsigned roles, uint64_t arg, unsigned im) {
    size_t elen = (uintptr_t)imgs[im].end - (uintptr_t)imgs[im].start;
    if (buf_op((void *)imgs[im].start, elen, pbuf, sizeof pbuf, pbuf, sizeof pbuf, 1) != 0)
        return 0;
    uint64_t meta[7] = {(uintptr_t)pages, pid + 1u, 0, 0, (uintptr_t)table[pid],
                        (uintptr_t)pd_low, (uintptr_t)pd_mmio};
    memcpy(pbuf + 960, meta, sizeof meta);
    int64_t icnt = -1;
    if (buf_op(table[pid], sizeof(table[0]), owners, sizeof owners, pbuf, sizeof pbuf, 2) >= 0 &&
        buf_op(pages, sizeof pages, (void *)imgs[im].start, elen, pbuf, sizeof pbuf, 3) == 0)
        icnt = buf_op(table[pid][3], sizeof(table[0][3]), kernel_pt, sizeof kernel_pt, pbuf, sizeof pbuf, 7);
    if (icnt < 0) {
        release_pages(pid);
        return 0;
    }
    for (int64_t i = 0; i < icnt; ++i) invlpg(((const uint64_t *)pbuf)[i]);
    uint64_t hdr[5] = {(uintptr_t)stacks[pid] + sizeof(stacks[0]), roles, arg, (uintptr_t)imgs[im].name, pid};
    memcpy(pbuf, hdr, sizeof hdr);
    (void)buf_op(proc, sizeof proc, pbuf, sizeof pbuf, pbuf, sizeof pbuf, 12);
    return 1;
}

/* Check a complete one-page user span before doing any I/O, then use its supervisor alias. */
static void *user_span(const struct process *p, uint64_t va, size_t n, uint64_t required) {
    if (va < USER_BASE || va >= USER_TOP || n > PAGE - (va & (PAGE - 1))) return NULL;
    uint64_t args[7] = {va, n, required, (uintptr_t)pages, id(p) + 1u, 0, 10};
    int64_t pa = ud5_buf_op((uint8_t *)table[id(p)][3], sizeof(table[0][3]), owners, sizeof owners,
                            (uint8_t *)args, sizeof args);
    return pa ? (void *)(uintptr_t)pa : NULL;
}

/* SYSRET faults in Ring 0 on some CPUs if RCX is noncanonical. The allowed RIP
 * and RSP windows are strictly canonical and require the matching PTE permissions. */
static int valid_return(const struct process *p, uint64_t rip, uint64_t rsp) {
    return user_span(p, rip, 1, 0) && !(*pte(p, rip) & (NX | WRITE)) && rsp > USER_STACK && rsp <= USER_TOP && user_span(p, rsp - 1, 1, WRITE);
}

int os_user_syscall(struct user_regs *r) {
    if (!os_supervisor_flags_ok()) {
        os_note_entry_flag_leak();
        os_panic("syscall entry flags");
    }
    struct process *p = running;
    if (!p) os_panic("syscall outside user dispatch");
    os_note_dirty_trap(r->flags);
    uint64_t op = r->rax;
    int64_t smeta = (int64_t)id(p) | ((int64_t)op << 8);
    int64_t bad = valid_return(p, r->rip, r->rsp) ? 0 : (1 << 24);
    r->flags = (r->flags & USER_FLAGS) | 2;
    int64_t act = ud5_syscall_step((uint8_t *)proc, sizeof proc, (uint8_t *)r, sizeof *r, smeta | bad);
    if (act == 11) os_print("elf fault: invalid syscall return state\n");
    if (act == 0 || act >= 10) return act != 0;
    if (act == 1) {
        const void *buf = user_span(p, r->rsi, r->rdx, 0);
        if (buf) os_write(buf, r->rdx);
        r->rax = buf ? r->rdx : (uint64_t)(int64_t)-14;
    } else if (act == 2) {
        uint64_t args[7] = {r->rsi, r->rdx, id(p), r->rax, (uintptr_t)pages, 0, 11};
        int64_t rc = ud5_buf_op((uint8_t *)table, sizeof table, owners, sizeof owners,
                                (uint8_t *)args, sizeof args);
        if (rc == -999) os_panic("move ownership");
        if (rc == 0) invlpg(r->rsi);
        r->rax = (uint64_t)rc;
    } else if (act == 3) {
        struct kv_request *u = user_span(p, r->rsi, sizeof *u, WRITE), kr;
        int64_t rc = u ? ud5_fs_copy((uint8_t *)u, sizeof *u, (uint8_t *)&kr, sizeof kr, (int64_t)op) : -14;
        if (rc == 0) rc = os_fs_ensure() < 0 ? -19 : 0;
        if (rc == 0) {
            kr.result = alienfs_exec_req((unsigned)op, &kr);
            rc = ud5_fs_copy((uint8_t *)u, sizeof *u, (uint8_t *)&kr, sizeof kr, (int64_t)op | 256);
        }
        r->rax = (uint64_t)rc;
    }
    return (int)ud5_syscall_step((uint8_t *)proc, sizeof proc, (uint8_t *)r, sizeof *r, smeta | 65536);
}

/* Only a confirmed user-origin trap may take the no-SWAPGS retirement path. */
int os_user_fault(uint64_t vector, uint64_t error, uintptr_t addr, uint64_t cs) {
    if ((cs & 3) != 3 || !running) return 0;
    uint64_t out[20] = {id(running), vector, error, (uint64_t)addr};
    int64_t n = buf_op(proc, sizeof proc, table, sizeof table, out, sizeof out, 6);
    if (n > 0) os_write((const char *)out, (size_t)n);
    return 1;
}

int os_user_debug_entry_fault(void) {
    /* Exact Ring-0 pre-SWAPGS RIP, verified by kernel_fault. There is no return to this user. */
    if (!running) os_panic("debug boundary outside user dispatch");
    return os_user_fault(1, 0, 0, 3);
}

static int ud_run(uint64_t phase, uint64_t op) {
    uint64_t *a = uctx.act;
    if (phase) {
        uctx.phase = phase;
        uctx.op = op;
    }
    for (;;) {
        int64_t act = ud5_cmd_step((uint8_t *)proc, sizeof proc, owners, sizeof owners,
                                   (uint8_t *)&uctx, sizeof uctx);
        if (act == UD_ACT_DONE) {
            if ((int64_t)a[1] > 0) os_write((const char *)uctx.out, (size_t)a[1]);
            return (int)a[2];
        } else if (act == UD_ACT_LOAD) {
            a[1] = a[6] ? 0u : (uint64_t)load((unsigned)a[2], (unsigned)a[3], a[4], (unsigned)a[5]);
        } else if (act == UD_ACT_ENTER) {
            unsigned i = (unsigned)a[2];
            running = &proc[i];
            os_rsp0(proc[i].entry.kernel_sp);
            wrmsr(0xc0000102, (uintptr_t)&proc[i].entry);
            /* No CR3 no-flush bit: even a recycled PCID or changed receiver PTE starts cold. */
            cr3((uintptr_t)table[i][0] | (uctx.pcid ? i + 1 : 0));
            os_enter_user(&proc[i].regs);
            cr3((uintptr_t)pml4);
            wrmsr(0xc0000102, 0);
            os_rsp0_reset();
            running = NULL;
            if (proc[i].state != READY && proc[i].state != WAITING) release_pages(i);
        } else if (act == UD_ACT_DROP) {
            if (a[3]) release_pages((unsigned)a[2]);
        } else if (act == UD_ACT_PT) {
            a[1] = (uint64_t)ud5_buf_op(a[3] == 4 ? (uint8_t *)table : (uint8_t *)table[a[2]][3],
                                        a[3] == 4 ? sizeof table : sizeof(table[0][3]),
                                        owners, sizeof owners, (uint8_t *)&uctx.req, 56);
            if (a[3] == 1 && (int64_t)a[1] >= 0) memset(pages[a[1]], 0, PAGE);
        } else if (act == UD_ACT_NEG_ELF) {
            unsigned im = a[2] ? 0u : 2u;
            pbuf[0] = (uint8_t)a[2];
            a[1] = (uint64_t)buf_op((void *)imgs[im].start, (uintptr_t)(imgs[im].end - imgs[im].start),
                                    elf_test_copy, sizeof elf_test_copy, pbuf, sizeof pbuf, 4);
        } else if (act == UD_ACT_RX_ALIAS) {
            a[1] = (uint64_t)buf_op(table[3][3], sizeof(table[0][3]), kernel_pt, sizeof kernel_pt, uctx.out, 8, 9);
        } else if (act == UD_ACT_VALID_RET) {
            a[1] = (uint64_t)valid_return(&proc[3], a[2] ? a[2] : proc[3].regs.rip, a[3]);
        } else if (act == UD_ACT_BOX) {
            void *box = user_span(&proc[a[3]], USER_PRIVATE, (size_t)a[4], a[5]);
            a[1] = box != NULL;
            if (box && a[2] == 0) memcpy(box, &uctx.req, sizeof(uctx.req));
            else if (box && a[2] == 1) memcpy(&uctx.rep, box, sizeof(uctx.rep));
        } else if (act == UD_ACT_ARCH) {
            uint16_t s[5];
            __asm__ volatile("mov %%ds,%0; mov %%es,%1; mov %%ss,%2; mov %%fs,%3; mov %%gs,%4; mov %%cr0,%5; mov %%cr4,%6"
                             : "=r"(s[0]), "=r"(s[1]), "=r"(s[2]), "=r"(s[3]), "=r"(s[4]),
                               "=r"(uctx.args[13]), "=r"(uctx.args[14]));
            for (int i = 0; i < 5; ++i) uctx.args[8 + i] = s[i];
            uctx.args[35] = uctx.args[35] ? (uint64_t)os_debug_gate_ok() : 1u;
            (void)hal_read_arch_msrs((uint8_t *)uctx.args, sizeof uctx.args, amd_syscall, sep);
            a[1] = (uint64_t)buf_op(kernel_pt, sizeof kernel_pt, uctx.args, sizeof uctx.args,
                                    uctx.out, sizeof uctx.out, 5);
        }
    }
}

int os_kv_start(void) { return ud_run(1, 0); }

/* Check a fixed-size snapshot before publishing any untrusted reply to the shell. */
int os_kv_call(unsigned op, struct kv_request *r) {
    uctx.req = *r;
    if (!ud_run(2, op)) return 0;
    *r = uctx.rep;
    return 1;
}

int os_user_command(const char *cmd, char *args) {
    uctx.v[0] = (uint64_t)proc[0].state;
    return ud5_cmd_init((const uint8_t *)cmd, os_strlen(cmd), (const uint8_t *)args, os_strlen(args),
                        (uint8_t *)&uctx, sizeof uctx) && ud_run(0, 0);
}
