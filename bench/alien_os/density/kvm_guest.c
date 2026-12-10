/* Freestanding K4 guest. Only the private ring-3 state and read-only code are
 * visible through a user mapping. The supervisor copies and checks messages. */
#include "kvm_abi.h"
#include <stddef.h>

#define USER_BASE  K4_USER_BASE
#define USER_STATE (USER_BASE + K4_PAGE)
#define USER_STACK (USER_STATE + K4_PAGE)
#define PRESENT    UINT64_C(1)
#define WRITE      UINT64_C(2)
#define USER       UINT64_C(4)
#define NX         (UINT64_C(1) << 63)
#define MASK20     ((1U << 20) - 1)
#define RPC_RIGHT  1
#define GOOD_CAP   17
#define BAD_CAP    18
#define DIRTY_AC_DF (UINT64_C(0x40400)) /* RFLAGS.AC (bit 18) | RFLAGS.DF (bit 10) */

enum {
    OP_READY = 1, OP_PING, OP_FAULT, OP_PROTECTION,
    OP_REQUEST, OP_WORK, OP_STORE, OP_RESPONSE,
    OP_DF_TRAP, OP_FLAG_SYSCALL, OP_FLAG_PF, OP_UMIP
};
enum { SUPERVISOR, CLIENT, ROUTER, WORKER, KV };

struct message {
    uint64_t op, src, dst, seq, cap, key;
    int64_t value;
};
struct obj_entry {
    uint64_t epoch;
    uint32_t owner;
    uint16_t kind, active;
};
struct cap_slot {
    uint64_t object, epoch;
    uint32_t rights, slot_epoch;
    uint16_t kind, flags;
};
struct user_state {
    uint64_t id, epoch, turns, observed_id, observed_epoch, ok;
    struct message msg;
    uint32_t kv[256];
    uint64_t auth_epoch;
    struct cap_slot auth[2];
};
enum { ROOT, PDPT, PD, PT, STATE, STACK, FRAME_COUNT };
struct frame_set { uint64_t page[FRAME_COUNT]; };
struct domain {
    struct frame_set frames;
    uint64_t id, epoch;
};
struct trap { uint64_t vector, rip; };
struct idt_gate {
    uint16_t low, selector;
    uint8_t ist, attr;
    uint16_t mid;
    uint32_t high, zero;
} __attribute__((packed));
struct tss64 {
    uint32_t reserved0;
    uint64_t rsp[3], reserved1, ist[7], reserved2;
    uint16_t reserved3, iomap;
} __attribute__((packed));
struct idtr { uint16_t limit; uint64_t base; } __attribute__((packed));

_Static_assert((USER_BASE >> 12) == K4_USER_BASE_PFN, "USER_BASE matches assembly PFN");
_Static_assert((USER_STACK >> 12) == K4_USER_STACK_PFN, "USER_STACK matches assembly PFN");
_Static_assert(sizeof(struct user_state) <= 3072, "user control/poison separation");
_Static_assert(sizeof(struct obj_entry) == 16 && sizeof(struct cap_slot) == 32, "Typed Alien-S table ABI");
_Static_assert(sizeof(struct idt_gate) == 16 && sizeof(struct tss64) == 104, "x86 descriptor ABI");
_Static_assert(FRAME_COUNT == K4_DOMAIN_PAGES, "host/guest per-domain page accounting");
_Static_assert(KV == K4_RPC_DOMAINS, "RPC domain count ABI");
_Static_assert(K4_FIRST_FREE + FRAME_COUNT * K4_PAGE * K4_NDOMAIN <= K4_RAM, "guest memory capacity");
_Static_assert(K4_NFAULT >= 2 && (K4_NDOMAIN - K4_NFAULT) % K4_NFAULT == 0, "storm batches divide evenly");

extern char k4_bss_start[], k4_bss_end[], k4_user_page[];
extern char k4_user_ud2[], k4_user_df_ud2[], k4_user_load[], k4_user_after_syscall[];
extern char k4_user_after_flag_syscall[], k4_user_flag_load[], k4_user_sgdt[];
extern uint64_t k4_pf_error, k4_trap_saved_rflags, k4_entry_rflags;
extern void k4_user_syscall(void), k4_unexpected_trap(void);
extern void (*const k4_exception_vectors[32])(void);
extern struct trap k4_enter_user(uint64_t root, uint64_t pc, uint64_t sp);
extern int64_t obj_init(void *, uint64_t, int64_t, int64_t, int64_t);
extern int64_t obj_revoke_all(void *, uint64_t, int64_t);
extern int64_t k4_obj_rebind(void *, uint64_t, int64_t, int64_t);
extern int64_t cap_mint(void *, uint64_t, const void *, uint64_t, uint64_t, int64_t);
extern int64_t cap_check(const void *, uint64_t, const void *, uint64_t, int64_t, int64_t);
extern int64_t cap_revoke_slot(void *, uint64_t, int64_t);
extern int64_t k4_alloc_page(void *, uint64_t, uint64_t);
extern int64_t k4_write_pte(void *, uint64_t, uint64_t, uint64_t, uint64_t);

static struct domain domains[K4_NDOMAIN];
static struct obj_entry objects[K4_NDOMAIN];
static struct cap_slot caps[K4_NDOMAIN];
static struct tss64 tss;
static struct idt_gate idt[256];
static uint64_t next_page = K4_FIRST_FREE;
static volatile struct k4_shared *const report = (void *)(uintptr_t)K4_SHARED;

static inline void out(uint8_t code) {
    __asm__ volatile("outb %0,%1" :: "a"(code), "Nd"(K4_PORT) : "memory");
}

__attribute__((noreturn)) void k4_fatal(uint64_t error, uint64_t detail) {
    report->error = error;
    report->detail = detail;
    out(K4_FAIL);
    for (;;) __asm__ volatile("hlt");
}

static void require(int success, uint64_t error, uint64_t detail) {
    if (!success) k4_fatal(error, detail);
}

static inline void zero_page(uint64_t address) {
    void *dst = (void *)(uintptr_t)address;
    size_t count = K4_PAGE / sizeof(uint64_t);
    __asm__ volatile("cld; rep stosq" : "+D"(dst), "+c"(count) : "a"(UINT64_C(0)) : "memory");
}

/* Exhaustively validate that a freshly backed single-use page is all zeros
 * before first use without mutating it. The pointer barrier prevents the
 * compiler from eliding loads based on static/BSS zero assumptions. */
static void verify_zero_page(uint64_t address) {
    require((address & (K4_PAGE - 1)) == 0 && address < K4_RAM, 40, address);
    const uint64_t *p = (const void *)(uintptr_t)address;
    __asm__ volatile("" : "+r"(p) :: "memory");
    uint64_t acc = 0;
    for (size_t i = 0; i < K4_PAGE / sizeof(*p); i += 4)
        acc |= p[i] | p[i + 1] | p[i + 2] | p[i + 3];
    require(acc == 0, 41, address);
}

static void verify_zero_range(uint64_t base, uint64_t size) {
    require((base & (K4_PAGE - 1)) == 0 && (size & (K4_PAGE - 1)) == 0 &&
            base <= K4_RAM && size <= K4_RAM - base, 42, base);
    for (uint64_t off = 0; off < size; off += K4_PAGE)
        verify_zero_page(base + off);
}

/* Fresh monotonic frames come from a host-enforced single-use anonymous
 * private mapping. After batched host population in launch(), init_domain()
 * exhaustively verifies every fresh page is zero via verify_zero_page().
 * Recycled frames are always scrubbed by zero_page() in fault() and audited
 * by verify_retired_wiped() before reuse. */
static uint64_t allocate(void) {
    int64_t page = k4_alloc_page(&next_page, sizeof(next_page), K4_RAM);
    require(page >= K4_FIRST_FREE, 1, (uint64_t)page);
    return (uint64_t)page;
}

static uint64_t page_align_up(uint64_t value) {
    return (value + K4_PAGE - 1) & ~(uint64_t)(K4_PAGE - 1);
}

static void map_push(uint64_t gpa, uint64_t size) {
    uint64_t n = report->map_count;
    require(n < K4_MAX_MAP_RANGES, 39, n);
    require(size > 0 && (gpa & (K4_PAGE - 1)) == 0 && (size & (K4_PAGE - 1)) == 0 &&
            gpa <= K4_RAM && size <= K4_RAM - gpa, 44, gpa);
    if (n > 0) {
        uint64_t prev_end = report->map_ranges[n - 1].gpa + report->map_ranges[n - 1].size;
        require(gpa >= prev_end, 45, gpa);
    }
    report->map_ranges[n].gpa = gpa;
    report->map_ranges[n].size = size;
    report->map_count = n + 1;
}

static void map_flush(void) {
    if (report->map_count) {
        out(K4_MAP_RANGES);
        report->map_count = 0;
    }
}

static void pte(uint64_t table, unsigned index, uint64_t address, uint64_t flags) {
    require(k4_write_pte((void *)(uintptr_t)table, K4_PAGE, index, address, flags) == 0,
            31, table | index);
}

static void gate(unsigned i, void (*entry)(void), unsigned type) {
    uint64_t p = (uintptr_t)entry;
    idt[i] = (struct idt_gate){p, 8, 0, type, p >> 16, p >> 32, 0};
}

static inline void wrmsr(uint32_t msr, uint64_t value) {
    __asm__ volatile("wrmsr" :: "c"(msr), "a"((uint32_t)value), "d"((uint32_t)(value >> 32)) : "memory");
}

/* Verify every architectural exception vector 0..31 has a distinct Ring-0 interrupt gate. */
static int exception_gates_ok(void) {
    for (unsigned i = 0; i < 32; ++i) {
        const struct idt_gate *g = &idt[i];
        uintptr_t addr = (uintptr_t)g->low | ((uintptr_t)g->mid << 16) | ((uintptr_t)g->high << 32);
        if (addr != (uintptr_t)k4_exception_vectors[i] || g->selector != 8u ||
            g->ist != 0u || g->attr != 0x8eu || g->zero != 0u)
            return 0;
        for (unsigned j = 0; j < i; ++j)
            if (k4_exception_vectors[j] == k4_exception_vectors[i])
                return 0;
    }
    return 1;
}

/* Enable and attest CR4.SMEP, CR4.SMAP, and CR4.UMIP (when CPUID advertises UMIP). */
static void cr4_harden_setup(void) {
    uint32_t a, b, c, d;
    __asm__ volatile("cpuid" : "=a"(a), "=b"(b), "=c"(c), "=d"(d) : "a"(0u));
    const uint32_t max_basic = a;
    uint64_t want = 0;
    uint64_t feats = 0;
    if (max_basic >= 7u) {
        __asm__ volatile("cpuid" : "=a"(a), "=b"(b), "=c"(c), "=d"(d) : "a"(7u), "c"(0u));
        if (b & (1u << 7)) { want |= K4_CR4_SMEP; feats |= K4_FEAT_SMEP; }
        if (b & (1u << 20)) { want |= K4_CR4_SMAP; feats |= K4_FEAT_SMAP; }
        if (c & (1u << 2)) { want |= K4_CR4_UMIP; feats |= K4_FEAT_UMIP; }
    }
    /* SMAP is required because every IDT stub executes clac unconditionally. */
    require((feats & (K4_FEAT_SMEP | K4_FEAT_SMAP)) == (K4_FEAT_SMEP | K4_FEAT_SMAP), 49, feats);
    uint64_t cr4;
    __asm__ volatile("mov %%cr4, %0" : "=r"(cr4));
    cr4 |= want;
    __asm__ volatile("mov %0, %%cr4" :: "r"(cr4) : "memory");
    __asm__ volatile("mov %%cr4, %0" : "=r"(cr4));
    require((cr4 & want) == want, 50, cr4);
    report->cr4_features = feats;
}

static void trap_setup(void) {
    /* Verify CPUID SMEP/SMAP and enable CR4 hardening BEFORE installing clac-prefixed IDT gates
     * so a non-SMAP vCPU reports diagnostic 49 cleanly instead of faulting on clac. */
    cr4_harden_setup();
    uint64_t *gdt = (void *)(uintptr_t)K4_GDT;
    uint64_t p = (uintptr_t)&tss;
    tss.rsp[0] = K4_IRQ_TOP;
    tss.iomap = sizeof(tss);
    gdt[5] = (sizeof(tss) - 1) | ((p & 0xffffff) << 16) | (UINT64_C(0x89) << 40) | (((p >> 24) & 255) << 56);
    gdt[6] = p >> 32;
    for (unsigned i = 0; i < 32; ++i) gate(i, k4_exception_vectors[i], 0x8e);
    for (unsigned i = 32; i < 256; ++i) gate(i, k4_unexpected_trap, 0x8e);
    require(exception_gates_ok(), 51, 32);
    struct idtr d = {sizeof(idt) - 1, (uintptr_t)&idt};
    __asm__ volatile("lidt %0; ltr %1" :: "m"(d), "r"((uint16_t)0x28) : "memory");
    /* Configure 64-bit SYSCALL/SYSRETQ (EFER.SCE enabled by host long-mode setup)
     * and disarm inherited compat/SYSENTER entry points. */
    wrmsr(K4_MSR_STAR, K4_STAR_VALUE);
    wrmsr(K4_MSR_LSTAR, (uintptr_t)k4_user_syscall);
    wrmsr(K4_MSR_CSTAR, 0);
    wrmsr(K4_MSR_FMASK, K4_FMASK_VALUE); /* clear TF|IF|DF|IOPL|NT|RF|AC */
    wrmsr(K4_MSR_SYSENTER_CS, 0);
    wrmsr(K4_MSR_SYSENTER_ESP, 0);
    wrmsr(K4_MSR_SYSENTER_EIP, 0);
    report->idt_vectors = 32;
}

static uint64_t tick(void) {
    uint32_t lo, hi;
    __asm__ volatile("lfence; rdtsc; lfence" : "=a"(lo), "=d"(hi) :: "memory");
    return ((uint64_t)hi << 32) | lo;
}

/* This whole section is remapped at USER_BASE. No references to supervisor
 * text, data, constant pools, or indirect jump tables are allowed. */
__attribute__((section(".k4_user"), used, noreturn)) static void k4_user_main(void) {
    struct user_state *s = (void *)(uintptr_t)USER_STATE;
    struct message *m = &s->msg;
    const uint64_t id = s->id;
    /* Exercise the private stack's real Ring-3 translation even when the
     * compiler keeps this routine's values in registers. The visit counter
     * also rejects stale or aliased stack pages. */
    volatile uint64_t *stack_turns = (void *)(uintptr_t)USER_STACK;
    if (*stack_turns != s->turns) goto leave;
    ++*stack_turns;
    s->observed_id = id;
    s->observed_epoch = s->epoch;
    ++s->turns;
    if (m->dst == id) {
        if ((m->op == OP_READY || m->op == OP_PING) && m->src == SUPERVISOR) {
            m->src = id;
            m->dst = SUPERVISOR;
            m->value ^= (int64_t)(id << 16 | s->epoch);
            s->ok = 1;
        } else if (m->seq && m->seq <= K4_NRPC && m->key == ((m->seq - 1) & 255)) {
            if (id == CLIENT && m->op == OP_REQUEST && m->src == SUPERVISOR && (uint64_t)m->value == m->seq) {
                m->src = CLIENT;
                m->dst = ROUTER;
                s->ok = 1;
            } else if (id == ROUTER && m->op == OP_REQUEST && m->src == CLIENT && (uint64_t)m->value == m->seq) {
                m->src = ROUTER;
                const struct cap_slot *c = &s->auth[m->cap == BAD_CAP];
                if ((m->cap == GOOD_CAP || m->cap == BAD_CAP) && c->flags &&
                    c->object == ROUTER - 1 && c->epoch == s->auth_epoch && (c->rights & RPC_RIGHT)) {
                    m->op = OP_WORK;
                    m->dst = WORKER;
                } else {
                    m->op = OP_RESPONSE;
                    m->dst = CLIENT;
                    m->value = -1;
                }
                s->ok = 1;
            } else if (id == WORKER && m->op == OP_WORK && m->src == ROUTER && m->cap == GOOD_CAP && (uint64_t)m->value == m->seq) {
                uint32_t x = (uint32_t)m->value;
                for (unsigned i = 0; i < 8; ++i) x = (33 * x + 17) & MASK20;
                m->value = x;
                m->op = OP_STORE;
                m->src = WORKER;
                m->dst = KV;
                s->ok = 1;
            } else if (id == KV && m->op == OP_STORE && m->src == WORKER && m->cap == GOOD_CAP && (uint64_t)m->value <= MASK20) {
                uint32_t x = (uint32_t)m->value, previous = s->kv[m->key];
                s->kv[m->key] = x;
                m->value = x + ((uint64_t)previous << 20);
                m->op = OP_RESPONSE;
                m->src = KV;
                m->dst = CLIENT;
                s->ok = 1;
            } else if (id == CLIENT && m->op == OP_RESPONSE &&
                       ((m->src == KV && m->cap == GOOD_CAP && (uint64_t)m->value < (UINT64_C(1) << 40)) ||
                        (m->src == ROUTER && m->cap != GOOD_CAP && m->value == -1))) {
                s->ok = 1;
            }
        } else if (m->src == SUPERVISOR) {
            if (m->op == OP_FAULT) {
                *(volatile uint64_t *)(uintptr_t)(USER_STATE + 3072) = id;
                *(volatile uint64_t *)(uintptr_t)(USER_STACK + 64) = id;
                __asm__ volatile(".global k4_user_ud2\nk4_user_ud2: ud2" ::: "memory");
            } else if (m->op == OP_PROTECTION) {
                /* Must trap because the shared identity map is supervisor-only. */
                __asm__ volatile(".global k4_user_load\nk4_user_load: movq (%0), %%rax"
                                 :: "r"((uintptr_t)K4_GDT) : "rax", "memory");
            } else if (m->op == OP_DF_TRAP) {
                /* Adversarial Ring-3 AC=1 and DF=1 before #UD: IDT stub must clear both. */
                __asm__ volatile(
                    "pushfq\n"
                    "orq $0x40400, (%%rsp)\n"
                    "popfq\n"
                    ".global k4_user_df_ud2\nk4_user_df_ud2: ud2"
                    ::: "cc", "memory");
            } else if (m->op == OP_FLAG_PF) {
                /* Adversarial Ring-3 AC=1 and DF=1 before #PF on supervisor GDT page. */
                __asm__ volatile(
                    "pushfq\n"
                    "orq $0x40400, (%%rsp)\n"
                    "popfq\n"
                    ".global k4_user_flag_load\nk4_user_flag_load: movq (%0), %%rax"
                    :: "r"((uintptr_t)K4_GDT) : "rax", "cc", "memory");
            } else if (m->op == OP_FLAG_SYSCALL) {
                /* Observe incoming RFLAGS (SYSRETQ must scrub DF|AC), then set both before SYSCALL. */
                uint64_t in_flags = 0;
                __asm__ volatile("pushfq; popq %0" : "=r"(in_flags) :: "memory");
                m->value = (int64_t)(in_flags & DIRTY_AC_DF);
                s->ok = 1;
                __asm__ volatile(
                    "pushfq\n"
                    "orq $0x40400, (%%rsp)\n"
                    "popfq\n"
                    "syscall\n"
                    ".global k4_user_after_flag_syscall\nk4_user_after_flag_syscall: ud2"
                    ::: "rcx", "r11", "cc", "memory");
            } else if (m->op == OP_UMIP) {
                /* Must trap with #GP (vector 13) when CR4.UMIP is active; destination is mapped RW. */
                __asm__ volatile(".global k4_user_sgdt\nk4_user_sgdt: sgdt (%0)"
                                 :: "r"((uintptr_t)(USER_STACK + 128)) : "memory");
            }
        }
    }
leave:
    __asm__ volatile("syscall\n.global k4_user_after_syscall\nk4_user_after_syscall: ud2" ::: "rcx", "r11", "memory");
    __builtin_unreachable();
}

static uint64_t user_pc(const void *symbol) {
    return USER_BASE + (uintptr_t)symbol - (uintptr_t)k4_user_page;
}

static struct user_state *state(const struct domain *d) {
    return (void *)(uintptr_t)d->frames.page[STATE];
}

static void build_domain(struct domain *d) {
    const uint64_t *f = d->frames.page;
    pte(f[ROOT], 0, K4_PDPT, PRESENT | WRITE);
    pte(f[ROOT], 1, f[PDPT], PRESENT | WRITE | USER);
    pte(f[PDPT], 0, f[PD], PRESENT | WRITE | USER);
    pte(f[PD], 0, f[PT], PRESENT | WRITE | USER);
    pte(f[PT], 0, (uintptr_t)k4_user_page, PRESENT | USER);
    pte(f[PT], 1, f[STATE], PRESENT | WRITE | USER | NX);
    pte(f[PT], 2, f[STACK], PRESENT | WRITE | USER | NX);
    state(d)->id = d->id;
    state(d)->epoch = d->epoch;
}

static int allowed(const void *table, uint64_t bytes, unsigned slot) {
    return cap_check(table, bytes, objects, sizeof(objects), slot, RPC_RIGHT) == 1;
}

static void mint(unsigned slot, unsigned obj, unsigned rights) {
    require(cap_mint(caps, sizeof(caps), objects, sizeof(objects),
                     ((uint64_t)obj << 32) | slot, rights) == 0, 2, slot);
}

static void alloc_domain_frames(unsigned i) {
    struct domain *d = &domains[i];
    for (unsigned j = 0; j < FRAME_COUNT; ++j) d->frames.page[j] = allocate();
}

static void init_domain(unsigned i) {
    struct domain *d = &domains[i];
    for (unsigned j = 0; j < FRAME_COUNT; ++j)
        verify_zero_page(d->frames.page[j]);
    d->id = i + 1;
    d->epoch = 1;
    build_domain(d);
    require(obj_init(objects, sizeof(objects), i, d->id, 1) == 0, 3, i);
    mint(i, i, RPC_RIGHT);
}

static inline struct user_state *activate_ptr(struct domain *d, const struct message *msg, unsigned vec, uint64_t expected_rip) {
    struct user_state *s = state(d);
    s->msg = *msg;
    s->ok = s->observed_id = s->observed_epoch = 0;
    struct trap trap = k4_enter_user(d->frames.page[ROOT], user_pc(k4_user_main), USER_STACK + K4_PAGE - 8);
    require(trap.vector == vec, 4, (d->id << 32) | (vec << 16) | trap.vector);
    require(trap.rip == expected_rip, 5, trap.rip);
    require(s->observed_id == d->id && s->observed_epoch == d->epoch, 6, d->id);
    if (vec == 0x80) require(s->ok == 1, 7, (d->id << 32) | msg->op);
    return s;
}

static inline struct user_state *activate(struct domain *d, struct message msg, unsigned vec, uint64_t expected_rip) {
    return activate_ptr(d, &msg, vec, expected_rip);
}

static void service(unsigned slot, uint64_t op, uint64_t turns) {
    struct domain *d = &domains[slot];
    require(allowed(caps, sizeof(caps), slot) && caps[slot].object == slot &&
            objects[slot].owner == d->id && objects[slot].epoch == d->epoch &&
            objects[slot].active == 1, 8, slot);
    const int64_t challenge = (int64_t)(slot * 41 + op);
    const struct message req = {op, SUPERVISOR, d->id, turns, 0, 0, challenge};
    struct user_state *s = activate_ptr(d, &req, 0x80, user_pc(k4_user_after_syscall));
    require(s->turns == turns && s->msg.op == op && s->msg.seq == turns && s->msg.src == d->id &&
            s->msg.dst == SUPERVISOR && s->msg.value == (challenge ^ (int64_t)(d->id << 16 | d->epoch)), 9, d->id);
}

static void protection_probe(void) {
    struct domain *d = &domains[0];
    activate(d, (struct message){.op = OP_PROTECTION, .src = SUPERVISOR, .dst = d->id},
             14, user_pc(k4_user_load));
    uint64_t cr2;
    __asm__ volatile("mov %%cr2,%0" : "=r"(cr2));
    /* PFEC: present page, user access, read. This is a permissions fault,
     * not an accidental omission from the supervisor identity mapping. */
    require(cr2 == K4_GDT && k4_pf_error == 5 && state(d)->turns == 1, 10, k4_pf_error);
    state(d)->turns = 0;
    *(uint64_t *)(uintptr_t)d->frames.page[STACK] = 0;
}

static void launch(unsigned n) {
    const uint64_t heap_start = next_page;
    for (unsigned i = 0; i < n; ++i) alloc_domain_frames(i);
    if (next_page > heap_start) {
        map_push(heap_start, next_page - heap_start);
        map_flush();
    }
    for (unsigned i = 0; i < n; ++i) init_domain(i);
    protection_probe();
    for (unsigned i = 0; i < n; ++i) service(i, OP_READY, 1);
    report->allocated_kib = (next_page - K4_FIRST_FREE) / 1024;
}

static void ping_all(uint64_t turns) {
    for (unsigned i = 0; i < K4_NDOMAIN; ++i) service(i, OP_PING, turns);
}

static void density(void) {
    launch(K4_NDOMAIN);
    volatile uint64_t *roots = (void *)(uintptr_t)K4_DOMAIN_ROOTS;
    for (unsigned i = 0; i < K4_NDOMAIN; ++i) roots[i] = domains[i].frames.page[ROOT];
    out(K4_READY);
    ping_all(2);
    out(K4_WARM_DONE);
    ping_all(3);
}

struct recycled {
    struct frame_set frames;
    uint64_t old_id;
    struct cap_slot stale;
    int available;
};
static struct recycled retired[K4_NFAULT];

/* Audit all live frame ownership outside the timed interval. */
static void verify_live_frames(void) {
    uint8_t seen[K4_RAM / K4_PAGE] = {0};
    for (unsigned i = 0; i < K4_NDOMAIN; ++i) {
        for (unsigned j = 0; j < FRAME_COUNT; ++j) {
            uint64_t page = domains[i].frames.page[j];
            require(page >= K4_FIRST_FREE && page < next_page && !(page & (K4_PAGE - 1)), 32, page);
            unsigned pfn = (unsigned)(page / K4_PAGE);
            require(!seen[pfn], 33, page);
            seen[pfn] = 1;
        }
    }
}

static void fault(unsigned i) {
    struct domain *d = &domains[i];
    struct user_state *s = activate(d, (struct message){.op = OP_FAULT, .src = SUPERVISOR, .dst = d->id},
                                    6, user_pc(k4_user_ud2));
    uint64_t *f = d->frames.page;
    require(s->turns == 3 && *(uint64_t *)(uintptr_t)(f[STATE] + 3072) == d->id &&
            *(uint64_t *)(uintptr_t)(f[STACK] + 64) == d->id, 11, d->id);
    retired[i] = (struct recycled){d->frames, d->id, caps[i], 0};
    require(obj_revoke_all(objects, sizeof(objects), i) == 2, 12, i);
    require(!allowed(&retired[i].stale, sizeof(retired[i].stale), 0), 13, i);
    require(cap_revoke_slot(caps, sizeof(caps), i) == 0 && !allowed(caps, sizeof(caps), i), 14, i);

    /* The transition restored supervisor CR3; detach all links before any
     * of these six frames can become available for reuse. PCID is disabled. */
    uint64_t cr3;
    __asm__ volatile("mov %%cr3,%0" : "=r"(cr3));
    require(cr3 == K4_PML4, 34, cr3);
    pte(f[ROOT], 0, 0, 0);
    pte(f[ROOT], 1, 0, 0);
    pte(f[PDPT], 0, 0, 0);
    pte(f[PD], 0, 0, 0);
    for (unsigned j = 0; j < 3; ++j) pte(f[PT], j, 0, 0);
    for (unsigned j = 0; j < FRAME_COUNT; ++j) {
        zero_page(f[j]);
        f[j] = 0;
    }
    retired[i].available = 1;
}

/* Full redundant wipe scan between the two measured phases. Nothing is
 * reconstructed before this audit; the actual detaches, scrubs and releases
 * remain in the measured teardown phase. */
static void verify_retired_wiped(void) {
    for (unsigned i = 0; i < K4_NFAULT; ++i) {
        require(retired[i].available, 35, i);
        for (unsigned j = 0; j < FRAME_COUNT; ++j) {
            require(!domains[i].frames.page[j], 36, i);
            uint64_t page = retired[i].frames.page[j];
            volatile const uint64_t *p = (void *)(uintptr_t)page;
            for (size_t k = 0; k < K4_PAGE / sizeof(*p); ++k) require(p[k] == 0, 15, page);
        }
    }
}

static void recover(unsigned i) {
    struct domain *d = &domains[i];
    struct recycled *slot = &retired[(i + 1) % K4_NFAULT];
    require(slot->available, 37, i);
    slot->available = 0;
    d->frames = slot->frames;
    for (unsigned j = 0; j < FRAME_COUNT; ++j) {
        for (unsigned k = 0; k < FRAME_COUNT; ++k)
            require(d->frames.page[j] != retired[i].frames.page[k], 16, i);
    }
    d->id = K4_NDOMAIN + i + 1;
    d->epoch = 2;
    require(d->id > K4_NDOMAIN && d->id != retired[i].old_id &&
            (!i || domains[i - 1].id < d->id), 17, d->id);
    build_domain(d);
    require(k4_obj_rebind(objects, sizeof(objects), i, d->id) == 0, 18, i);
    mint(i, i, RPC_RIGHT);
    require(caps[i].epoch == d->epoch && !allowed(&retired[i].stale, sizeof(retired[i].stale), 0), 19, i);
    service(i, OP_READY, 1);
    service(i, OP_PING, 2);
}

static void storm(void) {
    launch(K4_NDOMAIN);
    ping_all(2);
    verify_live_frames();
    const unsigned share = (K4_NDOMAIN - K4_NFAULT) / K4_NFAULT;
    uint64_t begin = tick();
    /* Batch all 100 real exceptions before any replacement. */
    for (unsigned i = 0; i < K4_NFAULT; ++i) fault(i);
    uint64_t teardown_cycles = tick() - begin;
    verify_retired_wiped();
    begin = tick();
    for (unsigned i = 0; i < K4_NFAULT; ++i) {
        for (unsigned j = 0; j < share; ++j) {
            service(K4_NFAULT + i * share + j, OP_PING, 3);
            ++report->healthy;
        }
        recover(i);
        ++report->recovered;
    }
    report->elapsed_cycles = teardown_cycles + (tick() - begin);
    for (unsigned i = 0; i < K4_NFAULT; ++i) require(!retired[i].available, 38, i);
    verify_live_frames();
}

static inline void rpc_step(struct message *m, unsigned id) {
    const uint64_t seq = m->seq, cap = m->cap, key = m->key;
    require(m->dst == id, 20, id);
    struct user_state *s = activate_ptr(&domains[id - 1], m, 0x80, user_pc(k4_user_after_syscall));
    *m = s->msg;
    require(m->seq == seq && m->cap == cap && m->key == key, 21, id);
}

static int64_t rpc(uint64_t i, unsigned cap) {
    struct message m = {OP_REQUEST, SUPERVISOR, CLIENT, i, cap, (i - 1) & 255, i};
    rpc_step(&m, CLIENT);
    require(m.op == OP_REQUEST && m.src == CLIENT && m.dst == ROUTER && (uint64_t)m.value == i, 22, i);
    rpc_step(&m, ROUTER);
    if (!allowed(caps, sizeof(caps), cap)) {
        require(m.op == OP_RESPONSE && m.src == ROUTER && m.dst == CLIENT && m.value == -1, 23, i);
    } else {
        require(caps[cap].object == ROUTER - 1 && m.op == OP_WORK && m.src == ROUTER && m.dst == WORKER && (uint64_t)m.value == i, 24, i);
        rpc_step(&m, WORKER);
        require(m.op == OP_STORE && m.src == WORKER && m.dst == KV && (uint64_t)m.value <= MASK20, 25, i);
        rpc_step(&m, KV);
        require(m.op == OP_RESPONSE && m.src == KV && m.dst == CLIENT && (uint64_t)m.value < (UINT64_C(1) << 40), 26, i);
    }
    const uint64_t prev_src = m.src, prev_op = m.op, prev_dst = m.dst;
    const int64_t prev_val = m.value;
    rpc_step(&m, CLIENT);
    require(m.src == prev_src && m.op == prev_op && m.dst == prev_dst && m.value == prev_val, 27, i);
    return m.value;
}

static void pipeline(void) {
    launch(KV);
    mint(GOOD_CAP, ROUTER - 1, RPC_RIGHT);
    mint(BAD_CAP, ROUTER - 1, 2);
    /* CapAuth checks its local issuance snapshot in Ring 3. The supervisor
     * authenticates each transition against the authoritative Typed table. */
    struct user_state *router = state(&domains[ROUTER - 1]);
    router->auth_epoch = objects[ROUTER - 1].epoch;
    router->auth[0] = caps[GOOD_CAP];
    router->auth[1] = caps[BAD_CAP];
    require(rpc(1, BAD_CAP) == -1 && state(&domains[WORKER - 1])->turns == 1 &&
            state(&domains[KV - 1])->turns == 1, 28, BAD_CAP);
    uint64_t *samples = (void *)(uintptr_t)K4_SAMPLES;
    uint64_t *responses = (void *)(uintptr_t)K4_RESPONSES;
    for (unsigned i = 0; i < K4_NRPC; ++i) {
        /* Back the timing/response buffers before timing, not on first use. */
        ((volatile uint64_t *)samples)[i] = 0;
        ((volatile uint64_t *)responses)[i] = 0;
    }
    uint64_t begin = tick();
    for (uint64_t i = 1; i <= K4_NRPC; ++i) {
        uint64_t start = tick();
        uint64_t value = rpc(i, GOOD_CAP);
        samples[i - 1] = tick() - start;
        responses[i - 1] = value;
    }
    report->elapsed_cycles = tick() - begin;
    uint64_t sum = 0;
    /* Independent affine closed form, modulo 2^20. Logical prior values
     * come from the sequence, not from the KV's private state. */
    uint32_t multiplier = 1, increment = 0;
    for (unsigned j = 0; j < 8; ++j) {
        multiplier *= 33;
        increment = increment * 33 + 17;
    }
    for (uint32_t i = 1; i <= K4_NRPC; ++i) {
        uint32_t x = (multiplier * i + increment) & MASK20;
        uint32_t prev = i <= 256 ? 0 : (multiplier * (i - 256) + increment) & MASK20;
        uint64_t expected = x + ((uint64_t)prev << 20);
        require(responses[i - 1] == expected, 29, i);
        sum += responses[i - 1];
    }
    report->checksum = sum;
}

static inline uint64_t read_rflags(void) {
    uint64_t rflags = 0;
    __asm__ volatile("pushfq; popq %0" : "=r"(rflags) :: "memory");
    return rflags;
}

/* Untimed hardening witness executed in PROBE and WITNESS modes:
 * 1) Live Ring-3 AC|DF flag-leak witness across SYSCALL, #UD (vector 6), and #PF (vector 14),
 *    confirming dirty_traps == 3, flag_leaks == 0, and guard-page preservation across zero_page.
 * 2) Live Ring-3 UMIP witness executing sgdt and requiring #GP (vector 13) when CR4.UMIP is active. */
static void probe_hardening(void) {
    alloc_domain_frames(0);
    init_domain(0);
    service(0, OP_READY, 1);

    const uint64_t guard = allocate();
    const uint64_t target = allocate();
    require(target == guard + K4_PAGE, 46, target);
    const uint64_t sentinel = UINT64_C(0xdeadbeefcafebabe);
    uint64_t *gp = (void *)(uintptr_t)guard;
    uint64_t *tp = (void *)(uintptr_t)target;
    for (size_t i = 0; i < K4_PAGE / sizeof(*gp); ++i) {
        gp[i] = sentinel;
        tp[i] = UINT64_C(0x1122334455667788);
    }

    uint64_t dirty_traps = 0;
    uint64_t flag_leaks = 0;

    /* Witness 1: Ring-3 AC|DF set across SYSCALL (cleared atomically by IA32_FMASK).
     * Pre-poison k4_entry_rflags so witness 1 proves raw SYSCALL entry RFLAGS had AC|DF clear
     * before any cld/clac runs in the stub epilogue. */
    k4_trap_saved_rflags = 0;
    k4_entry_rflags = DIRTY_AC_DF;
    struct user_state *s1 = activate(&domains[0],
        (struct message){.op = OP_FLAG_SYSCALL, .src = SUPERVISOR, .dst = domains[0].id},
        0x80, user_pc(k4_user_after_flag_syscall));
    const uint64_t rflags_sys = read_rflags();
    require(s1->msg.value == 0, 52, (uint64_t)s1->msg.value);
    if ((k4_trap_saved_rflags & DIRTY_AC_DF) == DIRTY_AC_DF) ++dirty_traps;
    if (((k4_entry_rflags | rflags_sys) & DIRTY_AC_DF) != 0u) ++flag_leaks;

    /* Witness 2: Ring-3 AC|DF set before #UD (vector 6; cleared by stub cld; clac). */
    k4_trap_saved_rflags = 0;
    k4_entry_rflags = DIRTY_AC_DF;
    activate(&domains[0],
        (struct message){.op = OP_DF_TRAP, .src = SUPERVISOR, .dst = domains[0].id},
        6, user_pc(k4_user_df_ud2));
    const uint64_t rflags_ud = read_rflags();
    if ((k4_trap_saved_rflags & DIRTY_AC_DF) == DIRTY_AC_DF) ++dirty_traps;
    if (((k4_entry_rflags | rflags_ud) & DIRTY_AC_DF) != 0u) ++flag_leaks;

    /* Confirm zero_page walks forward and never corrupts the adjacent lower guard page. */
    require((rflags_ud & DIRTY_AC_DF) == 0u, 47, rflags_ud);
    zero_page(target);
    verify_zero_page(target);
    for (size_t i = 0; i < K4_PAGE / sizeof(*gp); ++i)
        require(gp[i] == sentinel, 48, i);

    /* Witness 3: Ring-3 AC|DF set before #PF (vector 14; cleared by stub cld; clac). */
    k4_trap_saved_rflags = 0;
    k4_entry_rflags = DIRTY_AC_DF;
    activate(&domains[0],
        (struct message){.op = OP_FLAG_PF, .src = SUPERVISOR, .dst = domains[0].id},
        14, user_pc(k4_user_flag_load));
    const uint64_t rflags_pf = read_rflags();
    uint64_t cr2 = 0;
    __asm__ volatile("mov %%cr2, %0" : "=r"(cr2));
    require(cr2 == K4_GDT && k4_pf_error == 5, 53, k4_pf_error);
    if ((k4_trap_saved_rflags & DIRTY_AC_DF) == DIRTY_AC_DF) ++dirty_traps;
    if (((k4_entry_rflags | rflags_pf) & DIRTY_AC_DF) != 0u) ++flag_leaks;

    require(dirty_traps == 3u && flag_leaks == 0u, 54, (dirty_traps << 32) | flag_leaks);
    report->dirty_traps = dirty_traps;
    report->flag_leaks = flag_leaks;

    /* Witness 4: Live Ring-3 UMIP witness (sgdt -> #GP vector 13 when CR4.UMIP is active). */
    report->umip_gp = 0;
    report->umip_vec = 0;
    if ((report->cr4_features & K4_FEAT_UMIP) != 0u) {
        k4_entry_rflags = DIRTY_AC_DF;
        k4_pf_error = ~UINT64_C(0);
        struct domain *d0 = &domains[0];
        struct user_state *su = state(d0);
        su->msg = (struct message){.op = OP_UMIP, .src = SUPERVISOR, .dst = d0->id};
        su->ok = su->observed_id = su->observed_epoch = 0;
        struct trap ut = k4_enter_user(d0->frames.page[ROOT], user_pc(k4_user_main), USER_STACK + K4_PAGE - 8);
        require(ut.vector == 13u && ut.rip == user_pc(k4_user_sgdt) &&
                su->observed_id == d0->id && su->observed_epoch == d0->epoch &&
                k4_pf_error == 0u && (k4_entry_rflags & DIRTY_AC_DF) == 0u,
                55, (ut.vector << 32) | k4_pf_error);
        report->umip_gp = 1;
        report->umip_vec = ut.vector;
    }
}

/* Negative live KVM_EXIT_IO port policy trigger; the host must abort the VM without resuming. */
static void run_io_policy_case(uint64_t which) {
    if (which == 0u) {
        /* Unmodeled port 0x80. */
        __asm__ volatile("outb %0, %1" :: "a"((uint8_t)0x42), "Nd"((uint16_t)0x80) : "memory");
    } else if (which == 1u) {
        /* 2-byte OUT to K4_PORT (0xe9). */
        __asm__ volatile("outw %0, %1" :: "a"((uint16_t)K4_DONE), "Nd"((uint16_t)K4_PORT) : "memory");
    } else if (which == 2u) {
        /* 1-byte IN from K4_PORT (0xe9). */
        uint8_t v = 0;
        __asm__ volatile("inb %1, %0" : "=a"(v) : "Nd"((uint16_t)K4_PORT) : "memory");
        (void)v;
    } else if (which == 3u) {
        /* 4-byte OUT to K4_PORT (0xe9). */
        __asm__ volatile("outl %0, %1" :: "a"((uint32_t)K4_DONE), "Nd"((uint16_t)K4_PORT) : "memory");
    }
    k4_fatal(99, which);
}

void k4_main(void) {
    /* Pre-populate only the static ranges used by the active mode in strict
     * ascending GPA order, then exhaustively verify the fresh-zero invariant
     * before initializing trap tables or mode state. */
    const uint64_t mode = report->mode;
    const uint64_t bss_base = (uintptr_t)k4_bss_start;
    const uint64_t bss_end = (uintptr_t)k4_bss_end;
    require((bss_base & (K4_PAGE - 1)) == 0 &&
            bss_base >= K4_USER_CODE_PAGE + K4_PAGE &&
            bss_end > bss_base && bss_end <= K4_SAMPLES, 43, bss_base);
    const uint64_t bss_size = page_align_up(bss_end - bss_base);
    require(bss_size > 0 && bss_size <= K4_SAMPLES - bss_base, 43, bss_size);
    if (mode == K4_DENSITY || mode == K4_STORM || mode == K4_RPC) {
        if (mode == K4_DENSITY)
            map_push(K4_DOMAIN_ROOTS, K4_DOMAIN_ROOTS_BYTES);
        map_push(bss_base, bss_size);
        if (mode == K4_RPC) {
            map_push(K4_SAMPLES, K4_RPC_BUF_BYTES);
            map_push(K4_RESPONSES, K4_RPC_BUF_BYTES);
        }
        map_push(K4_IRQ_TOP - K4_PAGE, K4_PAGE);
        map_flush();

        if (mode == K4_DENSITY)
            verify_zero_range(K4_DOMAIN_ROOTS, K4_DOMAIN_ROOTS_BYTES);
        verify_zero_range(bss_base, bss_size);
        if (mode == K4_RPC) {
            verify_zero_range(K4_SAMPLES, K4_RPC_BUF_BYTES);
            verify_zero_range(K4_RESPONSES, K4_RPC_BUF_BYTES);
        }
        verify_zero_page(K4_IRQ_TOP - K4_PAGE);
    } else {
        require(mode == K4_PROBE || mode == K4_WITNESS || mode == K4_IO_TEST, 30, mode);
        verify_zero_range(bss_base, bss_size);
        verify_zero_page(K4_IRQ_TOP - K4_PAGE);
        verify_zero_range(K4_FIRST_FREE, (uint64_t)(K4_DOMAIN_PAGES + 2) * K4_PAGE);
    }
    trap_setup();
    if (mode == K4_IO_TEST) run_io_policy_case(report->io_case);
    else if (mode == K4_PROBE || mode == K4_WITNESS) probe_hardening();
    else if (mode == K4_DENSITY) density();
    else if (mode == K4_STORM) storm();
    else if (mode == K4_RPC) pipeline();
    out(K4_DONE);
    for (;;) __asm__ volatile("hlt");
}
