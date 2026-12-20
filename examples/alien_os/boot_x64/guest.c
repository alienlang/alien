/* Freestanding x86 platform and serial policy. Capabilities, IPC, PTEs, frames,
 * virtio MMIO/queue ops, and shell/parser/formatter logic execute verified Typed Alien-S leaves. */
#include <stddef.h>
#include <stdint.h>
#include "boot_bench_protocol.h"
#include "user_domain.h"

#define SLOTS 8u
#define PAGE 4096u
#define USER_VA 0x40000000u
#define COM1 0x3f8u
#define VIRTIO_REG_BYTES 512u
#define DMA_PAYLOAD 512u
/* boot_blk_desc8k: descs 0..95, avail 128..149, used 160..229, hdr0 240..255, st0 256, hdr1 272..287, st1 288. */
#define BLK_RING_BYTES 289u
#define BOOT_RAM_LIMIT 0x800000u
#define MB2_LOADER_MAGIC 0x36d76289u
#define PVH_START_MAGIC 0x336ec578u
#define BUF_ARGS(buf) (buf), sizeof(buf)

extern int64_t phys_alloc_frame(void *, size_t);
extern int64_t phys_free_frame(void *, size_t, uint64_t);
extern int64_t cap_check(const void *, size_t, const void *, size_t, uint64_t, uint64_t);
extern int64_t boot_mint(void *, size_t, void *, size_t, uint64_t);
extern int64_t boot_revoke(void *, size_t, void *, size_t, uint64_t);
extern int64_t boot_ipc(void *, size_t, uint64_t, uint64_t, uint64_t);
extern int64_t boot_pte_map(void *, size_t, uintptr_t);
extern int64_t boot_blk_init(void *, size_t, void *, size_t, uintptr_t);
extern int64_t boot_blk_request(void *, size_t, void *, size_t, uintptr_t, uint64_t);
extern int64_t boot_blk_read8k(void *, size_t, void *, size_t, uintptr_t, uint64_t);
extern int64_t boot_blk_ack_isr(void *, size_t);
extern uint64_t boot_blk_capacity(const void *, size_t);
extern int64_t boot_in8(int64_t port);
extern int64_t boot_out8(int64_t port, int64_t val);
extern int64_t boot_out16(int64_t port, int64_t val);
extern int64_t boot_out32(int64_t port, int64_t val);
extern int64_t boot_rdtsc(void);
extern int64_t guest_aln_parse_u32(const uint8_t *s, uint64_t n);
extern int64_t guest_aln_check_pvh_memmap(const uint8_t *mm, uint64_t mlen, uint8_t *out, uint64_t olen,
                                          int64_t n, int64_t img_end);
extern int64_t guest_aln_init_tss(uint8_t *tss, uint64_t tn, uint8_t *desc, uint64_t dn,
                                  const uint8_t *args, uint64_t an);
extern int64_t guest_aln_init_idt(uint8_t *idt, uint64_t in_len, const uint8_t *vecs, uint64_t vn,
                                  const uint8_t *ist_tab, uint64_t isn);
extern int64_t guest_aln_exception_gates_ok(const uint8_t *idt, uint64_t in_len,
                                            const uint8_t *vecs, uint64_t vn,
                                            const uint8_t *ist_tab, uint64_t isn);
extern int64_t guest_aln_user_fault_vec(int64_t vec);
extern int64_t guest_aln_ist_gates_ok(const uint8_t *idt, uint64_t in_len,
                                      const uint8_t *tss, uint64_t tn,
                                      const uint8_t *tops, uint64_t tpn);
extern int64_t guest_aln_fmt(uint8_t *out, uint64_t cap, const uint8_t *args, uint64_t an, int64_t op);
extern int64_t guest_aln_spawn_fmt(uint8_t *domains, uint64_t dn, const uint8_t *name, uint64_t nn,
                                   uint8_t *out, uint64_t cap);
extern int64_t guest_aln_fmt_ps_row(const uint8_t *domains, uint64_t dn, uint8_t *out, uint64_t cap,
                                    int64_t slot, int64_t cap_val);
extern int64_t guest_aln_next_word(uint8_t *line, uint64_t n, int64_t pos);
extern int64_t guest_aln_parse_slot(const uint8_t *domains, uint64_t dn, const uint8_t *tok, uint64_t tn);
extern int64_t guest_aln_check_probe_fault(const uint8_t *domains, uint64_t dn,
                                           const uint8_t *args, uint64_t an);
extern int64_t guest_aln_blk_prep_write(uint8_t *payload, uint64_t pn, const uint8_t *text, uint64_t tn,
                                        int64_t sector, int64_t blk_sectors);
extern int64_t guest_aln_blk_fmt_read(const uint8_t *payload, uint64_t pn, uint8_t *out, uint64_t cap);
extern int64_t guest_aln_parse_kv_cmd(const uint8_t *args, uint64_t an, uint8_t *req, uint64_t rn, int64_t op);
extern int64_t guest_aln_fmt_storage_out(uint8_t *out, uint64_t cap, const uint8_t *req, uint64_t rn,
                                         const uint8_t *cmd, uint64_t cn);
extern int64_t guest_aln_check_pvh_hdr(const uint8_t *si, uint64_t sn, uint8_t *out, uint64_t on);
extern int64_t guest_aln_check_pvh_cmd(const uint8_t *cmd, uint64_t cn);
extern int64_t guest_aln_classify_cmd(const uint8_t *cmd, uint64_t n);
extern int64_t guest_aln_classify_sub(const uint8_t *arg, uint64_t n);
extern int alienfs_crc_selftest(void);
extern void enter_probe(void), isr_bad(void), os_syscall_entry(void);
extern void (*const boot_exception_vectors[32])(void);
static const uint8_t exception_ist[32] = {[14] = 1, [8] = 2, [1] = 3, [2] = 4, [18] = 5};
extern _Noreturn void kernel_stack_fault(uintptr_t sp);
extern uint8_t probe_pf[], probe_gp[], probe_ud[], probe_end[], exception_stack_top[];
extern uint8_t pf_ist_top[], df_ist_top[], db_ist_top[], nmi_ist_top[], mc_ist_top[], __image_end[];
extern uint64_t tss_descriptor[2], user_pt[512];
extern uint32_t boot_magic, boot_info;

struct __attribute__((packed)) tss64 {
    uint32_t reserved0;
    uint64_t rsp[3], reserved1, ist[7], reserved2;
    uint16_t reserved3, iomap;
};
struct __attribute__((packed)) gate64 {
    uint16_t lo, selector;
    uint8_t ist, type;
    uint16_t mid;
    uint32_t hi, reserved;
};
struct __attribute__((packed)) table_ptr { uint16_t limit; uintptr_t base; };
struct domain { uint32_t active, frame; char name[24]; };
/* Xen PVH start_info, version 1 (xen/include/public/arch-x86/hvm/start_info.h). */
struct hvm_start_info {
    uint32_t magic, version, flags, nr_modules;
    uint64_t modlist_paddr, cmdline_paddr, rsdp_paddr, memmap_paddr;
    uint32_t memmap_entries, reserved;
};
struct hvm_memmap_entry { uint64_t addr, size; uint32_t type, reserved; };

_Static_assert(sizeof(struct tss64) == 104 && offsetof(struct tss64, rsp) == 4 &&
               offsetof(struct tss64, ist) == 36 && offsetof(struct tss64, iomap) == 102,
               "x86 TSS layout must match guest_aln_init_tss");
_Static_assert(sizeof(struct gate64) == 16 && offsetof(struct gate64, selector) == 2 &&
               offsetof(struct gate64, ist) == 4 && offsetof(struct gate64, type) == 5 &&
               offsetof(struct gate64, mid) == 6 && offsetof(struct gate64, hi) == 8 &&
               offsetof(struct gate64, reserved) == 12,
               "x86 IDT gate layout must match guest_aln_* leaves");
_Static_assert(sizeof(struct domain) == 32 && offsetof(struct domain, frame) == 4 &&
               offsetof(struct domain, name) == 8,
               "struct domain layout must match guest_aln_* leaves");
_Static_assert(sizeof(struct hvm_start_info) == 56 &&
               offsetof(struct hvm_start_info, magic) == 0 &&
               offsetof(struct hvm_start_info, version) == 4 &&
               offsetof(struct hvm_start_info, cmdline_paddr) == 24 &&
               offsetof(struct hvm_start_info, memmap_paddr) == 40 &&
               offsetof(struct hvm_start_info, memmap_entries) == 48,
               "PVH start_info layout must match guest_aln_check_pvh_hdr");
_Static_assert(sizeof(struct hvm_memmap_entry) == 24 &&
               offsetof(struct hvm_memmap_entry, addr) == 0 &&
               offsetof(struct hvm_memmap_entry, size) == 8 &&
               offsetof(struct hvm_memmap_entry, type) == 16,
               "PVH memmap layout must match guest_aln_check_pvh_memmap");
_Static_assert(sizeof(ALIENFS_DEFER_CMDLINE) == 14 && sizeof(ALIENOS_KVM_BENCH_CMDLINE) == 34,
               "PVH cmdline lengths must match guest_aln_check_pvh_cmd");
_Static_assert(BLK_RING_BYTES <= DMA_PAYLOAD, "virtio ring overlaps the DMA payload");
_Static_assert(sizeof(struct kv_request) == 320 &&
               offsetof(struct kv_request, key_len) == 0 && offsetof(struct kv_request, value_len) == 8 &&
               offsetof(struct kv_request, cursor) == 16 && offsetof(struct kv_request, result) == 24 &&
               offsetof(struct kv_request, key) == 32 && offsetof(struct kv_request, value) == 64 &&
               USER_KEY_BYTES == 32 && USER_VALUE_BYTES == 256 && ALIENFS_RECORDS == 127,
               "kv_request ABI layout must match guest_aln_* leaves");

static _Alignas(16) struct tss64 tss;
static _Alignas(16) struct gate64 idt[256];
static _Alignas(16) uint8_t caps[16 * 32], objs[8 * 16], ring[16 + 4 * 24];
static _Alignas(8) uint8_t bitmap[8];
static _Alignas(PAGE) uint8_t dma[DMA_PAYLOAD + 2 * PAGE];
static _Alignas(PAGE) uint8_t frames[SLOTS][PAGE] __attribute__((section(".bss.cold")));
_Static_assert(sizeof(dma) == DMA_PAYLOAD + 2 * PAGE, "DMA buffer holds the ring and two 4 KiB payloads");
static struct domain domains[SLOTS];
static void *blk;
static uint64_t blk_sectors, boot_ram;
static int fs_status, fs_attempted, fs_deferred, packed_com1, boot_is_pvh;
static unsigned boot_memmap_entries, active_count;
static volatile unsigned probe_slot, probe_vector, probe_running;

static inline void out8(uint16_t p, uint8_t b) { (void)boot_out8((int64_t)p, (int64_t)b); }
static inline void out16(uint16_t p, uint16_t w) { (void)boot_out16((int64_t)p, (int64_t)w); }
static inline void out32(uint16_t p, uint32_t w) { (void)boot_out32((int64_t)p, (int64_t)w); }
static inline uint8_t in8(uint16_t p) { return (uint8_t)boot_in8((int64_t)p); }

static size_t cstrlen(const char *s) {
    size_t n = 0;
    while (s[n]) ++n;
    return n;
}

static void uart_init(void) {
    out8(COM1 + 1, 0);
    out8(COM1 + 3, 0x80);
    out8(COM1, 1);
    out8(COM1 + 1, 0);
    out8(COM1 + 3, 3);
    out8(COM1 + 2, 7);
    out8(COM1 + 4, 3);
}

/* The opt-in KVM transport interprets OUTL/OUTW as four/two UART bytes. Nested
 * KVM may exit per byte even for REP OUTSB, so preserve bytes but reduce exits. */
static void uart_write_packed(const char *s, size_t n) {
    while (n >= 4u) {
        uint32_t w;
        __builtin_memcpy(&w, s, sizeof w);
        out32((uint16_t)COM1, w);
        s += 4;
        n -= 4u;
    }
    if (n >= 2u) {
        uint16_t w;
        __builtin_memcpy(&w, s, sizeof w);
        out16(COM1, w);
        s += 2;
        n -= 2u;
    }
    if (n) out8(COM1, (uint8_t)*s);
}

/* THRE guarantees the transmit FIFO is empty. Each string-I/O batch fits its 16 bytes. */
static void uart_write(const char *s, size_t n) {
    while (n != 0) {
        size_t count = n > 16 ? 16 : n;
        n -= count;
        while (!(in8(COM1 + 5) & 0x20)) __asm__ volatile("pause");
        if (packed_com1) {
            uart_write_packed(s, count);
            s += count;
        } else {
            __asm__ volatile("rep outsb" : "+S"(s), "+c"(count) : "d"((uint16_t)COM1) : "memory");
        }
    }
}

static void print(const char *s) { uart_write(s, cstrlen(s)); }
static void write_buf(const uint8_t *buf, int64_t n) { if (n > 0) uart_write((const char *)buf, (size_t)n); }

static void fmt_emit(int64_t op, uint64_t a0, uint64_t a1, uint64_t a2, uint64_t a3) {
    uint8_t out[128];
    uint64_t args[4] = {a0, a1, a2, a3};
    write_buf(out, guest_aln_fmt(out, sizeof out, (const uint8_t *)args, sizeof args, op));
}

static void number(uint64_t v) { fmt_emit(0, v, 0, 0, 0); }

/* Match simple serial clients without treating an overlong line as a partial command. */
static int readline(char *line, size_t cap) {
    size_t n = 0;
    int overflow = 0;
    for (;;) {
        while (!(in8(COM1 + 5) & 1)) __asm__ volatile("pause");
        uint8_t ch = in8(COM1);
        if (ch == '\n' || ch == '\r') break;
        if (ch == '\b' || ch == 127) {
            if (n) --n;
        } else if (ch >= ' ' && ch <= '~') {
            if (n + 1 < cap) line[n++] = (char)ch;
            else overflow = 1;
        }
    }
    line[n] = 0;
    return !overflow;
}

static _Noreturn void poweroff(int failure) {
    while (!(in8(COM1 + 5) & 0x40)) __asm__ volatile("pause");
    /* KVM handles ACPI-style poweroff; QEMU may use its ISA debug exit device instead. */
    if (!failure) out16(0x604, 0x2000);
    out8(0xf4, failure ? 1 : 0);
    for (;;) __asm__ volatile("cli; hlt");
}

static _Noreturn void panic(const char *detail) {
    print("kernel panic: ");
    print(detail);
    print("\n");
    poweroff(1);
}

/* The process module uses serial and the TSS without sharing platform state. */
void os_print(const char *s) { print(s); }
void os_write(const char *s, size_t n) { uart_write(s, n); }
void os_number(uint64_t n) { number(n); }
_Noreturn void os_panic(const char *s) { panic(s); }

void os_rsp0(uintptr_t sp) {
    if (!sp || (sp & 15u)) panic("invalid TSS stack");
    tss.rsp[0] = sp;
}

void os_rsp0_reset(void) { os_rsp0((uintptr_t)exception_stack_top); }

/* Populate TSS64, GDT TSS descriptor, and 256-entry IDT via freestanding Typed Alien-S leaves. */
static void init_traps(void) {
    const struct table_ptr idtr = {sizeof(idt) - 1, (uintptr_t)idt};
    const uint16_t selector = 0x38;
    const uint64_t targs[7] = {(uintptr_t)&tss, (uintptr_t)exception_stack_top, (uintptr_t)pf_ist_top,
                               (uintptr_t)df_ist_top, (uintptr_t)db_ist_top, (uintptr_t)nmi_ist_top,
                               (uintptr_t)mc_ist_top};
    if (guest_aln_init_tss((uint8_t *)&tss, sizeof tss, (uint8_t *)tss_descriptor, sizeof tss_descriptor,
                           (const uint8_t *)targs, sizeof targs) != 0) panic("init TSS");
    uint64_t vecs[33];
    for (unsigned i = 0; i < 32; ++i) vecs[i] = (uintptr_t)boot_exception_vectors[i];
    vecs[32] = (uintptr_t)isr_bad;
    if (guest_aln_init_idt((uint8_t *)idt, sizeof idt, (const uint8_t *)vecs, sizeof vecs,
                           exception_ist, sizeof exception_ist) != 0) panic("init IDT");
    __asm__ volatile("ltr %0; lidt %1" :: "r"(selector), "m"(idtr) : "memory");
}

/* Freestanding C compilers may emit these even without libc or explicit calls. */
void *memset(void *dst, int byte, size_t len) {
    void *orig = dst;
    __asm__ volatile("rep stosb" : "+D"(dst), "+c"(len) : "a"((uint8_t)byte) : "memory");
    return orig;
}

void *memcpy(void *dst, const void *src, size_t len) {
    void *orig = dst;
    __asm__ volatile("rep movsb" : "+D"(dst), "+S"(src), "+c"(len) :: "memory");
    return orig;
}

/* Revokes a slot, then reads back its root and derived child capabilities for the caller. */
static int64_t retire(unsigned slot, int64_t *root, int64_t *child) {
    struct domain *d = &domains[slot];
    int64_t epoch = boot_revoke(BUF_ARGS(caps), BUF_ARGS(objs), slot);
    if (epoch < 2) panic("capability epoch");
    *root = cap_check(BUF_ARGS(caps), BUF_ARGS(objs), slot, 1);
    *child = cap_check(BUF_ARGS(caps), BUF_ARGS(objs), slot + SLOTS, 1);
    memset(frames[d->frame], 0, PAGE);
    if (phys_free_frame(BUF_ARGS(bitmap), d->frame) != 0) panic("frame free");
    d->active = 0;
    --active_count;
    return epoch;
}

/* Reports a CPL0 trap. #PF and #DF arrive on IST stacks, so a bad kernel RSP still gets here. */
static _Noreturn void kernel_trap(uint64_t vector, uint64_t error, uintptr_t fault_addr) {
    if (vector > 255) panic("unexpected trap");
    fmt_emit(4, vector, error, fault_addr, 0);
    poweroff(1);
}

/* A deferred user debug trap can arrive at the first SYSCALL instruction, when
 * CS is already privileged but GS has not yet been swapped and RSP is untrusted. */
static int debug_at_syscall_entry(uint64_t vector, uint64_t cs, uintptr_t rip) {
    return vector == 1 && (uint16_t)cs == 0x18 && rip == (uintptr_t)os_syscall_entry;
}

/* Verify the full exception table, not only the entries with dedicated ISTs. */
int os_debug_gate_ok(void) {
    const uint64_t tops[6] = {(uintptr_t)exception_stack_top, (uintptr_t)pf_ist_top, (uintptr_t)df_ist_top,
                              (uintptr_t)db_ist_top, (uintptr_t)nmi_ist_top, (uintptr_t)mc_ist_top};
    uintptr_t entry = (uintptr_t)os_syscall_entry;
    uint16_t tr;
    __asm__ volatile("str %0" : "=r"(tr));
    return guest_aln_ist_gates_ok((const uint8_t *)idt, sizeof idt, (const uint8_t *)&tss, sizeof tss,
                                  (const uint8_t *)tops, sizeof tops) == 1 &&
           guest_aln_exception_gates_ok((const uint8_t *)idt, sizeof idt,
                                        (const uint8_t *)boot_exception_vectors, sizeof boot_exception_vectors,
                                        exception_ist, sizeof exception_ist) == 1 &&
           tr == 0x38 && boot_pte_map(BUF_ARGS(user_pt), UINT64_C(1) << 52) == -1 &&
           boot_pte_map(BUF_ARGS(user_pt), 1) == -1 && alienfs_crc_selftest() &&
           guest_aln_check_pvh_cmd((const uint8_t *)ALIENFS_DEFER_CMDLINE,
                                   sizeof(ALIENFS_DEFER_CMDLINE)) == 1 &&
           guest_aln_check_pvh_cmd((const uint8_t *)ALIENOS_KVM_BENCH_CMDLINE,
                                   sizeof(ALIENOS_KVM_BENCH_CMDLINE)) == 3 &&
           debug_at_syscall_entry(1, 0x18, entry) && !debug_at_syscall_entry(1, 0x18, entry + 1) &&
           !debug_at_syscall_entry(14, 0x18, entry);
}

/* User traps use the TSS or a dedicated IST, never an untrusted or shell stack. */
int kernel_fault(uint64_t vector, uint64_t error, uint64_t cs, uintptr_t fault_addr, uintptr_t rip,
                 uint64_t saved_rflags) {
    if (!os_supervisor_flags_ok()) {
        os_note_entry_flag_leak();
        panic("trap entry flags");
    }
    if ((cs & 3) == 3) os_note_dirty_trap(saved_rflags);
    if (vector == 8) panic("double fault"); /* #DF leaves the saved CS:RIP undefined. */
    /* Only exceptions implemented by the process ABI can retire a user process. */
    if (guest_aln_user_fault_vec((int64_t)vector) != 1) kernel_trap(vector, error, fault_addr);
    /* Neither branch uses GS. Only the exact pre-SWAPGS boundary is a user #DB. */
    if (debug_at_syscall_entry(vector, cs, rip)) return os_user_debug_entry_fault();
    if ((cs & 3) != 3) kernel_trap(vector, error, fault_addr);
    if (os_user_fault(vector, error, fault_addr, cs)) return 1;
    uint64_t pf_args[7] = {probe_running, vector, probe_vector, probe_slot, rip, error, fault_addr};
    int64_t pfrc = guest_aln_check_probe_fault((const uint8_t *)domains, sizeof domains,
                                               (const uint8_t *)pf_args, sizeof pf_args);
    if (pfrc == 0) panic("unexpected trap");
    if (pfrc != 1) panic("unexpected fault state");
    unsigned slot = probe_slot, frame = domains[slot].frame;
    int64_t root, child;
    if (boot_pte_map(BUF_ARGS(user_pt), 0) != 0) panic("unmap");
    __asm__ volatile("invlpg (%0)" :: "r"((uintptr_t)USER_VA) : "memory");
    retire(slot, &root, &child);
    if (root != 0 || child != 0) panic("capability survived fault revoke");
    probe_running = 0;
    fmt_emit(5, vector, slot, frame, 0);
    return 0;
}

static void run_probe(unsigned slot, unsigned vector) {
    uint8_t *frame = frames[domains[slot].frame];
    const uint8_t *begin = vector == 14 ? probe_pf : vector == 13 ? probe_gp : probe_ud;
    const uint8_t *end = vector == 14 ? probe_gp : vector == 13 ? probe_ud : probe_end;
    size_t len = (uintptr_t)end - (uintptr_t)begin;
    if (len == 0 || len > PAGE) panic("probe length");
    memset(frame, 0, PAGE);
    memcpy(frame, begin, len);
    if (boot_pte_map(BUF_ARGS(user_pt), (uintptr_t)frame) != 0) panic("map probe");
    __asm__ volatile("invlpg (%0)" :: "r"((uintptr_t)USER_VA) : "memory");
    probe_slot = slot;
    probe_vector = vector;
    probe_running = 1;
    enter_probe();
    if (probe_running) panic("probe returned without a trap");
}

static char *word(char **rest) {
    char *s = *rest;
    int64_t r = guest_aln_next_word((uint8_t *)s, cstrlen(s) + 1, 0);
    *rest = s + ((r >> 32) & 0xFFFF);
    return s + (r & 0xFFFF);
}
static int slot_arg(char **rest, uint32_t *out) {
    char *tok = word(rest);
    int64_t s = guest_aln_parse_slot((const uint8_t *)domains, sizeof domains, (const uint8_t *)tok, cstrlen(tok) + 1);
    if (s < 0) return 0;
    *out = (uint32_t)s;
    return 1;
}
static void err(const char *msg) {
    print("error: ");
    print(msg);
    print("\n");
}

static void spawn(char *args) {
    char *name = word(&args);
    size_t n = cstrlen(name);
    if (n == 0 || n >= sizeof(domains[0].name) || *args) {
        err("usage: spawn <name>");
        return;
    }
    unsigned slot = 0;
    for (; slot < SLOTS; ++slot) {
        if (domains[slot].active) continue;
        int64_t rc = boot_mint(BUF_ARGS(caps), BUF_ARGS(objs), slot);
        if (rc == 0) break;
        if (rc == -2) panic("capability rollback");
    }
    if (slot == SLOTS) {
        err("no free domain slots");
        return;
    }
    int64_t frame = phys_alloc_frame(BUF_ARGS(bitmap));
    if (frame < 0 || frame >= SLOTS) panic("frame allocation");
    memset(frames[frame], 0, PAGE);
    uint8_t out[96];
    uint64_t sf = (uint64_t)slot | ((uint64_t)frame << 8);
    __builtin_memcpy(out, &sf, sizeof sf);
    int64_t len = guest_aln_spawn_fmt((uint8_t *)domains, sizeof domains, (const uint8_t *)name, n, out, sizeof out);
    ++active_count;
    write_buf(out, len);
}

static void ps(void) {
    /* The empty reply fits one UART FIFO batch. */
    if (!active_count) {
        print("ps active=0\n");
        return;
    }
    fmt_emit(9, active_count, 0, 0, 0);
    for (unsigned i = 0; i < SLOTS; ++i) {
        if (!domains[i].active) continue;
        uint64_t c = (uint64_t)cap_check(BUF_ARGS(caps), BUF_ARGS(objs), i, 1);
        uint8_t out[96];
        write_buf(out, guest_aln_fmt_ps_row((const uint8_t *)domains, sizeof domains,
                                            out, sizeof out, (int64_t)i, (int64_t)c));
    }
}

static void send(char *args) {
    uint32_t src, dst;
    if (!slot_arg(&args, &src) || !slot_arg(&args, &dst) || !*args) {
        err("usage: send <active-src> <active-dst> <message>");
        return;
    }
    if (cap_check(BUF_ARGS(caps), BUF_ARGS(objs), src, 1) != 1 ||
        cap_check(BUF_ARGS(caps), BUF_ARGS(objs), dst, 1) != 1) {
        err("capability denied");
        return;
    }
    size_t len = cstrlen(args);
    unsigned frame = domains[dst].frame;
    memcpy(frames[frame], args, len + 1);
    int64_t received = boot_ipc(BUF_ARGS(ring), frame, src | (dst << 8), len);
    if (received != frame) panic("IPC ring");
    fmt_emit(6, src | (dst << 8), 0, 0, 0);
    uart_write((const char *)frames[received], len);
    print("\n");
}

/* Both the raw console and AlienFS go through the checked S2 transport. */
static int64_t disk_request(uint32_t sector, unsigned wr, unsigned big) {
    if (!blk) return -1;
    int64_t rc = boot_blk_request(blk, VIRTIO_REG_BYTES, BUF_ARGS(dma), (uintptr_t)dma,
                                  ((uint64_t)sector << 2) | (big << 1) | wr);
    if (rc == -2 || rc == -3) blk = NULL; /* The leaf attempted device reset. */
    return rc;
}

int os_block_sector(uint32_t sector, int write, void *buf) {
    if (!blk) return -5;
    uint8_t *payload = dma + DMA_PAYLOAD;
    if (write) memcpy(payload, buf, 512);
    if (disk_request(sector, write != 0, 0)) return -5;
    if (!write) memcpy(buf, payload, 512);
    return 0;
}

/* Replay borrows the 8 KiB DMA window until the next request on this single polled queue. */
const uint8_t *os_block_read8k(uint32_t sector) {
    if (!blk || blk_sectors < 16u || (uint64_t)sector > blk_sectors - 16u) return NULL;
    int64_t rc = boot_blk_read8k(blk, VIRTIO_REG_BYTES, BUF_ARGS(dma), (uintptr_t)dma, sector);
    if (rc == -2 || rc == -3) blk = NULL;
    return rc == 0 ? dma + DMA_PAYLOAD : NULL;
}

void os_block_ack_isr(void) {
    if (blk) (void)boot_blk_ack_isr(blk, VIRTIO_REG_BYTES);
}

/* A benchmark/quirk boot can exclude replay from startup, but not from any FS access. */
int os_fs_ensure(void) {
    if (!fs_attempted) {
        fs_attempted = 1;
        fs_status = alienfs_mount(blk ? blk_sectors : 0);
    }
    return fs_status;
}

static void disk_command(char *args, unsigned wr, unsigned big) {
    char *tok = word(&args);
    int64_t sec = guest_aln_parse_u32((const uint8_t *)tok, cstrlen(tok) + 1);
    const size_t len = big ? PAGE : 512;
    uint8_t *payload = dma + DMA_PAYLOAD;
    if (sec < 0 || (wr ? !*args : *args != 0)) {
        err(wr ? "usage: blk-write <sector> <text>" : "usage: blk-read <sector>");
        return;
    }
    if (!blk) {
        err("no virtio-mmio block device");
        return;
    }
    if (wr && guest_aln_blk_prep_write(payload, len, (const uint8_t *)args, cstrlen(args),
                                       sec, (int64_t)blk_sectors) != 0) {
        err("reserved AlienFS sectors");
        return;
    }
    int64_t rc = disk_request((uint32_t)sec, wr, big);
    if (rc == -2 || rc == -3) {
        err(rc == -2 ? "virtio queue stopped" : "virtio queue stopped; reset failed");
        return;
    }
    if (rc != 0) {
        err("block I/O failed");
        return;
    }
    if (wr) {
        print("blk-write ok\n");
    } else {
        static uint8_t out[PAGE + 32];
        write_buf(out, guest_aln_blk_fmt_read(payload, len, out, sizeof out));
    }
}

static void revoke_or_fault(char *args, unsigned fault) {
    uint32_t slot;
    if (!slot_arg(&args, &slot)) {
        err("expected active slot");
        return;
    }
    if (fault) {
        int64_t v = guest_aln_classify_sub((const uint8_t *)args, cstrlen(args));
        if (v == 0) v = 14;
        if (v == 14 || v == 13 || v == 6) run_probe(slot, (unsigned)v);
        else err("usage: fault <slot> [pf|gp|ud]");
    } else if (*args) {
        err("usage: revoke <slot>");
    } else {
        int64_t root = 0, child = 0;
        uint64_t epoch = (uint64_t)retire(slot, &root, &child);
        fmt_emit(3, slot, epoch, (uint64_t)root, (uint64_t)child);
        if (root != 0 || child != 0) panic("capability survived revoke");
    }
}

static int emit_storage_out(const char *cmd, const struct kv_request *r, unsigned op,
                            unsigned mode, uint64_t prev_cur) {
    uint8_t out[USER_VALUE_BYTES + 48];
    uint64_t hdr = (uint64_t)op | ((uint64_t)mode << 8) | (prev_cur << 16);
    __builtin_memcpy(out, &hdr, sizeof hdr);
    int64_t n = guest_aln_fmt_storage_out(out, sizeof out, (const uint8_t *)r, sizeof *r,
                                          (const uint8_t *)cmd, cstrlen(cmd));
    if (n < 0) {
        err("invalid filesystem reply");
        return 0;
    }
    write_buf(out, n);
    return 1;
}

static void storage_list(const char *cmd, int svc) {
    struct kv_request r = {0};
    for (unsigned page = 0; page < ALIENFS_RECORDS; ++page) {
        uint64_t cursor = r.cursor;
        if (svc) {
            if (!os_kv_call(SYS_FS_LIST, &r)) {
                err("kv-svc is not ready");
                return;
            }
        } else {
            r.result = alienfs_list_from(r.cursor, r.value, sizeof(r.value), &r.cursor);
        }
        if (r.result < 0) {
            fmt_emit(7, (uint64_t)r.result, 0, 0, 0);
            return;
        }
        if (!emit_storage_out(cmd, &r, SYS_FS_LIST, page ? 3 : 2, cursor)) return;
        if (!r.cursor) return;
    }
    err("filesystem list did not terminate");
}

/* Console adapters share a request format; kv-* dispatches through the live user ELF. */
static void storage_op(const char *cmd, char *args, unsigned op, int svc) {
    if (!svc) (void)os_fs_ensure();
    if (op == SYS_FS_LIST) {
        if (*args) err("invalid filesystem arguments");
        else storage_list(cmd, svc);
        return;
    }
    struct kv_request r;
    if (guest_aln_parse_kv_cmd((const uint8_t *)args, cstrlen(args), (uint8_t *)&r, sizeof r, op) != 0) {
        err("invalid filesystem arguments");
        return;
    }
    if (svc) {
        if (!os_kv_call(op, &r)) {
            err("kv-svc is not ready");
            return;
        }
    } else if (op == SYS_FS_PUT) {
        r.result = alienfs_put(r.key, r.key_len, r.value, r.value_len);
    } else if (op == SYS_FS_GET) {
        r.result = alienfs_get(r.key, r.key_len, r.value, sizeof(r.value));
    } else {
        r.result = alienfs_del(r.key, r.key_len);
    }
    if (r.result < 0) fmt_emit(7, (uint64_t)r.result, 0, 0, 0);
    else (void)emit_storage_out(cmd, &r, op, op == SYS_FS_GET ? 1 : 0, 0);
}

static void dispatch(char *args) {
    const char *cmd = word(&args);
    if (!*cmd) return;
    int64_t id = guest_aln_classify_cmd((const uint8_t *)cmd, cstrlen(cmd));
    if (id == 0) {
        if (!os_user_command(cmd, args))
            err(*args ? "unexpected arguments" : "unknown command");
        return;
    }
    if (id == 1 && (!packed_com1 || *args)) {
        err(*args ? "unexpected arguments" : "unknown command");
        return;
    }
    if ((id == 11 || id >= 20) && *args) {
        err("unexpected arguments");
        return;
    }
    switch (id) {
    case 1:
        /* Real supervisor writes in each KVM-logged slot, on pages the host never marks. */
        *(volatile uint64_t *)(uintptr_t)WARM_GUEST_LOW_GPA = WARM_GUEST_CANARY;
        *(volatile uint64_t *)(uintptr_t)WARM_GUEST_HIGH_GPA = ~WARM_GUEST_CANARY;
        print("warm-dirty-probe ok\n");
        return;
    case 2:
        spawn(args);
        return;
    case 3:
        send(args);
        return;
    case 4:
        revoke_or_fault(args, 0);
        return;
    case 5:
        revoke_or_fault(args, 1);
        return;
    case 6: {
        /* Deliberately faults on the CPL0 stack: pf reaches IST1 directly; df raises #SS twice. */
        int64_t v = guest_aln_classify_sub((const uint8_t *)args, cstrlen(args));
        if (v == 14) kernel_stack_fault(USER_VA + 2 * PAGE);
        else if (v == 8) kernel_stack_fault(UINT64_C(0x8000000000001000));
        err("usage: kfault <pf|df>");
        return;
    }
    case 7:
        disk_command(args, 1, 0);
        return;
    case 8:
        disk_command(args, 0, 0);
        return;
    case 9:
        disk_command(args, 1, 1);
        return;
    case 10:
        disk_command(args, 0, 1);
        return;
    case 11: {
        uint64_t st = os_fs_ensure() < 0 ? 0 : alienfs_write_failed() ? 1 : !blk ? 2 :
                      alienfs_recovered() == ALIENFS_RECOVERED_FORMAT ? 3 :
                      alienfs_recovered() == ALIENFS_RECOVERED_TAIL ? 4 : 5;
        fmt_emit(8, st, 0, 0, 0);
        return;
    }
    case 12:
    case 16:
        storage_op(cmd, args, SYS_FS_PUT, id == 16);
        return;
    case 13:
    case 17:
        storage_op(cmd, args, SYS_FS_GET, id == 17);
        return;
    case 14:
    case 18:
        storage_op(cmd, args, SYS_FS_LIST, id == 18);
        return;
    case 15:
    case 19:
        storage_op(cmd, args, SYS_FS_DEL, id == 19);
        return;
    case 20:
        ps();
        return;
    case 21:
        fmt_emit(1, bitmap[0], 0, 0, 0);
        return;
    case 22:
        print("AlienOS x86-64\n");
        return;
    case 23:
        fmt_emit(2, (uint64_t)boot_is_pvh, boot_memmap_entries, boot_ram, 0);
        return;
    case 24:
        print("help uname bootinfo ps spawn send revoke fault kfault blk-write blk-read blk-write4k "
              "blk-read4k mem elf-start elf-ps elf-pcid elf-wx elf-invalid elf-arch elf-kv-bounds elf-pointer-check "
              "elf-move elf-move-write elf-rogue elf-bench-sys elf-bench-move "
              "fs-status fs-put fs-get fs-ls fs-del kv-put kv-get kv-ls kv-del halt\n");
        return;
    case 25:
        print("halt\n");
        poweroff(0);
    }
}

/* boot_blk_init reads MagicValue, Version and DeviceID before any write to a probed window. */
static void *probe_window(uintptr_t base, uintptr_t step) {
    for (unsigned i = 0; i < 8; ++i) {
        void *regs = (void *)(base + i * step);
        if (boot_blk_init(regs, VIRTIO_REG_BYTES, BUF_ARGS(dma), (uintptr_t)dma) == 0) return regs;
    }
    return NULL;
}

/* Accepts Multiboot2, or a PVH start_info whose RAM map covers the loaded kernel image. */
static void check_boot_info(void) {
    if (boot_magic == MB2_LOADER_MAGIC) {
        boot_is_pvh = 0;
        return;
    }
    uint64_t hdr[3];
    if (boot_magic != PVH_START_MAGIC || boot_info == 0 ||
        boot_info > BOOT_RAM_LIMIT - sizeof(struct hvm_start_info))
        panic("PVH start_info");
    int64_t hrc = guest_aln_check_pvh_hdr((const uint8_t *)(uintptr_t)boot_info, sizeof(struct hvm_start_info),
                                          (uint8_t *)hdr, sizeof hdr);
    if (hrc == -1) panic("PVH start_info");
    if (hrc < 0) panic("PVH memmap");
    uint64_t ram = 0;
    int64_t mrc = guest_aln_check_pvh_memmap((const uint8_t *)(uintptr_t)hdr[1],
                                             hdr[0] * sizeof(struct hvm_memmap_entry),
                                             (uint8_t *)&ram, sizeof ram,
                                             (int64_t)hdr[0], (int64_t)(uintptr_t)__image_end);
    if (mrc < 0) panic("PVH memmap");
    if (mrc == 0) panic("PVH memmap does not cover the kernel");
    boot_is_pvh = 1;
    boot_ram = ram;
    boot_memmap_entries = (unsigned)hdr[0];
    if (hdr[2] != 0 && hdr[2] < BOOT_RAM_LIMIT) {
        int64_t cf = guest_aln_check_pvh_cmd((const uint8_t *)(uintptr_t)hdr[2], BOOT_RAM_LIMIT - hdr[2]);
        packed_com1 = (cf & 2) != 0;
        fs_deferred = (cf & 1) != 0;
    }
}

_Noreturn void kernel_main(void) {
    char line[256];
    uart_init();
    (void)boot_rdtsc();
    if (!os_bootstrap_flags_ok()) panic("bootstrap entry flags");
    check_boot_info();
    /* Reset persistent kernel control pages, but not idle frames or the DMA payload. */
    memset(&tss, 0, sizeof tss);
    memset(caps, 0, sizeof caps);
    memset(objs, 0, sizeof objs);
    memset(ring, 0, sizeof ring);
    memset(bitmap, 0, sizeof bitmap);
    memset(domains, 0, sizeof domains);
    memset(dma, 0, DMA_PAYLOAD);
    active_count = probe_running = 0;
    init_traps();
    os_user_init();
    /* Exactly eight real frames backed by the kernel's reserved physical pool. */
    for (size_t i = 1; i < sizeof(bitmap); ++i) bitmap[i] = 255;
    if (boot_ipc(BUF_ARGS(ring), 0, 0, 0) != 0) panic("boot IPC");
    /* Custom KVM and QEMU microvm use 512 B strides; Firecracker uses 4 KiB strides. */
    blk = probe_window(0xfeb00000, 0x200);
    if (!blk) blk = probe_window(0xd0000000, 0x1000);
    blk_sectors = blk ? boot_blk_capacity(blk, VIRTIO_REG_BYTES) : 0;
    if (!fs_deferred) (void)os_fs_ensure();
    /* Share the final banner FIFO batch with the first prompt. */
    print(blk ? "AlienOS x86-64 blk=ok\nos> " : "AlienOS x86-64 blk=none\nos> ");
    for (;;) {
        if (readline(line, sizeof(line))) dispatch(line);
        else err("line too long");
        print("os> ");
    }
}
