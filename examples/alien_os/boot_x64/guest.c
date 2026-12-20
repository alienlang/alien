/* Freestanding x86 platform and serial policy. Capabilities, IPC, PTEs, frames and
 * all virtio MMIO/queue operations execute the verified Typed Alien-S leaves. */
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
extern int64_t guest_aln_sanitize_ascii(const uint8_t *src, uint64_t sn, uint8_t *dst, uint64_t dn,
                                        int64_t n, int64_t allow_nl);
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
extern int alienfs_crc_selftest(void);
extern void enter_probe(void), isr_bad(void);
extern void (*const boot_exception_vectors[32])(void);
static const uint8_t exception_ist[32] = {[14] = 1, [8] = 2, [1] = 3, [2] = 4, [18] = 5};
extern _Noreturn void kernel_stack_fault(uintptr_t sp);
extern uint8_t probe_pf[], probe_gp[], probe_ud[], probe_end[], exception_stack_top[];
extern uint8_t pf_ist_top[], df_ist_top[], db_ist_top[], nmi_ist_top[], mc_ist_top[], __image_end[];
extern void os_syscall_entry(void);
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
struct domain { unsigned active, frame; char name[24]; };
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
_Static_assert(sizeof(struct hvm_start_info) == 56, "PVH start_info layout");
_Static_assert(sizeof(struct hvm_memmap_entry) == 24, "PVH memmap layout");
_Static_assert(BLK_RING_BYTES <= DMA_PAYLOAD, "virtio ring overlaps the DMA payload");

static _Alignas(16) struct tss64 tss;
static _Alignas(16) struct gate64 idt[256];
static _Alignas(16) uint8_t caps[16 * 32], objs[8 * 16], ring[16 + 4 * 24];
static _Alignas(8) uint8_t bitmap[8];
static _Alignas(PAGE) uint8_t dma[DMA_PAYLOAD + 2 * PAGE];
static _Alignas(PAGE) uint8_t frames[SLOTS][PAGE] __attribute__((section(".bss.cold")));
_Static_assert(sizeof(dma) == DMA_PAYLOAD + 2 * PAGE, "DMA buffer holds the ring and two 4 KiB payloads");
static struct domain domains[SLOTS];
static void *blk;
static uint64_t blk_sectors;
static int fs_status, fs_attempted, fs_deferred, packed_com1;
static const char *boot_proto;
static uint64_t boot_ram;
static unsigned boot_memmap_entries;
static unsigned active_count;
static volatile unsigned probe_slot, probe_vector;
static volatile unsigned probe_running;

static inline void out8(uint16_t port, uint8_t byte) { (void)boot_out8((int64_t)port, (int64_t)byte); }
static inline void out16(uint16_t port, uint16_t word) { (void)boot_out16((int64_t)port, (int64_t)word); }
static inline void out32(uint16_t port, uint32_t word) { (void)boot_out32((int64_t)port, (int64_t)word); }
static inline uint8_t in8(uint16_t port) { return (uint8_t)boot_in8((int64_t)port); }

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
        uint32_t word;
        __builtin_memcpy(&word, s, sizeof word);
        out32((uint16_t)COM1, word);
        s += 4; n -= 4u;
    }
    if (n >= 2u) {
        uint16_t word;
        __builtin_memcpy(&word, s, sizeof word);
        out16(COM1, word);
        s += 2; n -= 2u;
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

static void print(const char *s) {
    size_t n = 0;
    while (s[n]) ++n;
    uart_write(s, n);
}
static void number(uint64_t value) {
    char digits[20];
    size_t start = sizeof(digits);
    do {
        digits[--start] = (char)('0' + value % 10);
        value /= 10;
    } while (value);
    uart_write(digits + start, sizeof(digits) - start);
}
static void signed_number(int64_t value) {
    if (value < 0) { print("-"); number(UINT64_C(0) - (uint64_t)value); }
    else number((uint64_t)value);
}

static uint8_t uart_get(void) {
    while (!(in8(COM1 + 5) & 1)) __asm__ volatile("pause");
    return in8(COM1);
}

/* Match simple serial clients without treating an overlong line as a partial command. */
static int readline(char *line, size_t cap) {
    size_t n = 0;
    int overflow = 0;
    for (;;) {
        uint8_t ch = uart_get();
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
    print("kernel panic: "); print(detail); print("\n");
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
    const uint64_t targs[7] = {
        (uintptr_t)&tss, (uintptr_t)exception_stack_top,
        (uintptr_t)pf_ist_top, (uintptr_t)df_ist_top, (uintptr_t)db_ist_top,
        (uintptr_t)nmi_ist_top, (uintptr_t)mc_ist_top
    };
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
    void *original = dst;
    __asm__ volatile("rep stosb" : "+D"(dst), "+c"(len) : "a"((uint8_t)byte) : "memory");
    return original;
}
void *memcpy(void *dst, const void *src, size_t len) {
    void *original = dst;
    __asm__ volatile("rep movsb" : "+D"(dst), "+S"(src), "+c"(len) :: "memory");
    return original;
}
static void zero(void *p, size_t len) { memset(p, 0, len); }
static void unmap_probe(void) {
    if (boot_pte_map(BUF_ARGS(user_pt), 0) != 0) panic("unmap");
    __asm__ volatile("invlpg (%0)" :: "r"((uintptr_t)USER_VA) : "memory");
}
/* Revokes a slot, then reads back its root and derived child capabilities for the caller. */
static int64_t retire(unsigned slot, int64_t *root, int64_t *child) {
    struct domain *d = &domains[slot];
    int64_t epoch = boot_revoke(BUF_ARGS(caps), BUF_ARGS(objs), slot);
    if (epoch < 2) panic("capability epoch");
    *root = cap_check(BUF_ARGS(caps), BUF_ARGS(objs), slot, 1);
    *child = cap_check(BUF_ARGS(caps), BUF_ARGS(objs), slot + SLOTS, 1);
    zero(frames[d->frame], PAGE);
    if (phys_free_frame(BUF_ARGS(bitmap), d->frame) != 0) panic("frame free");
    d->active = 0;
    --active_count;
    return epoch;
}

/* Reports a CPL0 trap. #PF and #DF arrive on IST stacks, so a bad kernel RSP still gets here. */
static _Noreturn void kernel_trap(uint64_t vector, uint64_t error, uintptr_t fault_addr) {
    if (vector > 255) panic("unexpected trap");
    print("kernel panic: kernel trap vector="); number(vector); print(" error="); number(error);
    if (vector == 14) { print(" addr="); number(fault_addr); }
    print("\n");
    poweroff(1);
}

/* A deferred user debug trap can arrive at the first SYSCALL instruction, when
 * CS is already privileged but GS has not yet been swapped and RSP is untrusted. */
static int debug_at_syscall_entry(uint64_t vector, uint64_t cs, uintptr_t rip) {
    return vector == 1 && (uint16_t)cs == 0x18 && rip == (uintptr_t)os_syscall_entry;
}
/* Verify the full exception table, not only the entries with dedicated ISTs. */
static int exception_gates_ok(void) {
    return guest_aln_exception_gates_ok((const uint8_t *)idt, sizeof idt,
                                        (const uint8_t *)boot_exception_vectors, sizeof boot_exception_vectors,
                                        exception_ist, sizeof exception_ist) == 1;
}
int os_debug_gate_ok(void) {
    const uint64_t tops[6] = {(uintptr_t)exception_stack_top, (uintptr_t)pf_ist_top, (uintptr_t)df_ist_top,
                              (uintptr_t)db_ist_top, (uintptr_t)nmi_ist_top, (uintptr_t)mc_ist_top};
    uintptr_t entry = (uintptr_t)os_syscall_entry;
    uint16_t tr;
    __asm__ volatile("str %0" : "=r"(tr));
    return guest_aln_ist_gates_ok((const uint8_t *)idt, sizeof idt, (const uint8_t *)&tss, sizeof tss,
                                  (const uint8_t *)tops, sizeof tops) == 1 &&
           exception_gates_ok() && tr == 0x38 &&
           boot_pte_map(BUF_ARGS(user_pt), UINT64_C(1) << 52) == -1 &&
           boot_pte_map(BUF_ARGS(user_pt), 1) == -1 &&
           alienfs_crc_selftest() &&
           debug_at_syscall_entry(1, 0x18, entry) && !debug_at_syscall_entry(1, 0x18, entry + 1) &&
           !debug_at_syscall_entry(14, 0x18, entry);
}

/* Only exceptions implemented by the process ABI can retire a user process. */
static int user_fault_vector(uint64_t vector) {
    return guest_aln_user_fault_vec((int64_t)vector) == 1;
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
    if (!user_fault_vector(vector)) kernel_trap(vector, error, fault_addr);
    /* Neither branch uses GS. Only the exact pre-SWAPGS boundary is a user #DB. */
    if (debug_at_syscall_entry(vector, cs, rip)) return os_user_debug_entry_fault();
    if ((cs & 3) != 3) kernel_trap(vector, error, fault_addr);
    if (os_user_fault(vector, error, fault_addr, cs)) return 1;
    if (!probe_running || vector != probe_vector || probe_slot >= SLOTS ||
        !domains[probe_slot].active || rip != USER_VA) panic("unexpected trap");
    if (vector == 14 ? (error != 5 || fault_addr != 0x100000) : error != 0)
        panic("unexpected fault state");
    unsigned slot = probe_slot, frame = domains[slot].frame;
    int64_t root, child;
    unmap_probe();
    retire(slot, &root, &child);
    if (root != 0 || child != 0) panic("capability survived fault revoke");
    probe_running = 0;
    print(vector == 14 ? "fault #PF" : vector == 13 ? "fault #GP" : "fault #UD");
    print(" slot="); number(slot); print(" reclaimed frame="); number(frame); print("\n");
    return 0;
}

static void run_probe(unsigned slot, unsigned vector) {
    uint8_t *frame = frames[domains[slot].frame];
    const uint8_t *begin = vector == 14 ? probe_pf : vector == 13 ? probe_gp : probe_ud;
    const uint8_t *end = vector == 14 ? probe_gp : vector == 13 ? probe_ud : probe_end;
    size_t len = (uintptr_t)end - (uintptr_t)begin;
    if (len == 0 || len > PAGE) panic("probe length");
    zero(frame, PAGE);
    memcpy(frame, begin, len);
    if (boot_pte_map(BUF_ARGS(user_pt), (uintptr_t)frame) != 0) panic("map probe");
    __asm__ volatile("invlpg (%0)" :: "r"((uintptr_t)USER_VA) : "memory");
    probe_slot = slot;
    probe_vector = vector;
    probe_running = 1;
    enter_probe();
    if (probe_running) panic("probe returned without a trap");
}

static int eq(const char *a, const char *b) {
    while (*a && *a == *b) { ++a; ++b; }
    return *a == *b;
}
static char *word(char **rest) {
    char *start = *rest;
    while (*start == ' ') ++start;
    char *end = start;
    while (*end && *end != ' ') ++end;
    if (*end) *end++ = 0;
    while (*end == ' ') ++end;
    *rest = end;
    return start;
}
static int decimal(const char *s, uint32_t *out) {
    size_t n = 0;
    while (s[n]) ++n;
    int64_t v = guest_aln_parse_u32((const uint8_t *)s, n + 1);
    if (v < 0) return 0;
    *out = (uint32_t)v;
    return 1;
}
static int slot_arg(char **rest, uint32_t *out) {
    return decimal(word(rest), out) && *out < SLOTS && domains[*out].active;
}
static void err(const char *msg) { print("error: "); print(msg); print("\n"); }

static void spawn(char *args) {
    char *name = word(&args);
    size_t n = 0;
    while (name[n]) ++n;
    if (n == 0 || n >= sizeof(domains[0].name) || *args) { err("usage: spawn <name>"); return; }
    unsigned slot = 0;
    while (slot < SLOTS) {
        if (!domains[slot].active) {
            int64_t rc = boot_mint(BUF_ARGS(caps), BUF_ARGS(objs), slot);
            if (rc == 0) break;
            if (rc == -2) panic("capability rollback");
        }
        ++slot;
    }
    if (slot == SLOTS) { err("no free domain slots"); return; }
    int64_t frame = phys_alloc_frame(BUF_ARGS(bitmap));
    if (frame < 0 || frame >= SLOTS) panic("frame allocation");
    zero(frames[frame], PAGE);
    domains[slot].frame = (unsigned)frame;
    domains[slot].active = 1;
    memcpy(domains[slot].name, name, n + 1);
    ++active_count;
    print("spawn slot="); number(slot); print(" frame="); number((unsigned)frame);
    print(" name="); print(name); print("\n");
}

static void ps(void) {
    /* The empty reply fits one UART FIFO batch. */
    if (!active_count) { print("ps active=0\n"); return; }
    print("ps active="); number(active_count); print("\n");
    for (unsigned i = 0; i < SLOTS; ++i) {
        const struct domain *d = &domains[i];
        if (!d->active) continue;
        print("slot="); number(i); print(" frame="); number(d->frame);
        print(" cap="); number((uint64_t)cap_check(BUF_ARGS(caps), BUF_ARGS(objs), i, 1));
        print(" name="); print(d->name); print("\n");
    }
}

static void send(char *args) {
    uint32_t src, dst;
    if (!slot_arg(&args, &src) || !slot_arg(&args, &dst) || !*args) {
        err("usage: send <active-src> <active-dst> <message>"); return;
    }
    if (cap_check(BUF_ARGS(caps), BUF_ARGS(objs), src, 1) != 1 ||
        cap_check(BUF_ARGS(caps), BUF_ARGS(objs), dst, 1) != 1) { err("capability denied"); return; }
    size_t len = 0;
    while (args[len]) ++len;
    unsigned frame = domains[dst].frame;
    memcpy(frames[frame], args, len + 1);
    int64_t received = boot_ipc(BUF_ARGS(ring), frame, src | (dst << 8), len);
    if (received != frame) panic("IPC ring");
    print("ipc "); number(src); print(" -> "); number(dst); print(": ");
    uart_write((const char *)frames[received], len); print("\n");
}

static void memory(void) {
    unsigned used = 0;
    for (unsigned i = 0; i < SLOTS; ++i) used += (bitmap[0] >> i) & 1u;
    print("mem used="); number(used); print(" free="); number(SLOTS - used); print("\n");
}

/* Both the raw console and AlienFS go through the checked S2 transport. */
static int64_t disk_request(uint32_t sector, unsigned wr, unsigned big) {
    if (!blk) return -1;
    uint64_t req = ((uint64_t)sector << 2) | (big << 1) | wr;
    int64_t rc = boot_blk_request(blk, VIRTIO_REG_BYTES, BUF_ARGS(dma), (uintptr_t)dma, req);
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
    uint32_t sector;
    const size_t len = big ? PAGE : 512;
    uint8_t *payload = dma + DMA_PAYLOAD;
    if (!decimal(word(&args), &sector) || (wr ? !*args : *args != 0)) {
        err(wr ? "usage: blk-write <sector> <text>" : "usage: blk-read <sector>"); return;
    }
    if (!blk) { err("no virtio-mmio block device"); return; }
    if (wr) {
        if (blk_sectors >= 256 && sector < 256 && (uint64_t)sector + (big ? 8 : 1) > 128) {
            err("reserved AlienFS sectors"); return;
        }
        zero(payload, len);
        for (size_t i = 0; i < len && args[i]; ++i) payload[i] = (uint8_t)args[i];
    }
    int64_t rc = disk_request(sector, wr, big);
    if (rc == -2 || rc == -3) {
        err(rc == -2 ? "virtio queue stopped" : "virtio queue stopped; reset failed");
        return;
    }
    if (rc != 0) { err("block I/O failed"); return; }
    if (wr) print("blk-write ok\n");
    else {
        print("blk-read: ");
        size_t n = 0;
        while (n < len && payload[n]) {
            if (payload[n] < ' ' || payload[n] > '~') payload[n] = '?';
            ++n;
        }
        uart_write((const char *)payload, n);
        print("\n");
    }
}

static void revoke_or_fault(char *args, unsigned fault) {
    uint32_t slot;
    if (!slot_arg(&args, &slot)) { err("expected active slot"); return; }
    if (fault) {
        if (!*args || eq(args, "pf")) run_probe(slot, 14);
        else if (eq(args, "gp")) run_probe(slot, 13);
        else if (eq(args, "ud")) run_probe(slot, 6);
        else err("usage: fault <slot> [pf|gp|ud]");
    } else if (*args) err("usage: revoke <slot>");
    else {
        int64_t root, child;
        uint64_t epoch = (uint64_t)retire(slot, &root, &child);
        print("revoke slot="); number(slot); print(" epoch="); number(epoch);
        print(" root="); signed_number(root); print(" child="); signed_number(child); print("\n");
        if (root != 0 || child != 0) panic("capability survived revoke");
    }
}

/* Deliberately faults on the CPL0 stack: pf reaches IST1 directly; df raises #SS twice. */
static void kfault(char *args) {
    if (eq(args, "pf")) kernel_stack_fault(USER_VA + 2 * PAGE);
    else if (eq(args, "df")) kernel_stack_fault(UINT64_C(0x8000000000001000));
    err("usage: kfault <pf|df>");
}

static void bootinfo(void) {
    print("bootinfo proto="); print(boot_proto);
    if (boot_memmap_entries) {
        print(" memmap="); number(boot_memmap_entries); print(" ram="); number(boot_ram);
    }
    print("\n");
}

static void storage_error(int64_t status) {
    if (status == -2) err("key not found");
    else { print("error: filesystem status="); signed_number(status); print("\n"); }
}

static int storage_payload_ok(const struct kv_request *r) {
    return r->result >= 0 && r->result <= USER_VALUE_BYTES &&
           r->key_len <= USER_KEY_BYTES && r->value_len <= USER_VALUE_BYTES;
}

static void storage_bytes(const struct kv_request *r, int list) {
    if (!storage_payload_ok(r)) { err("invalid filesystem reply"); return; }
    char safe[USER_VALUE_BYTES];
    size_t n = (size_t)r->result;
    if (guest_aln_sanitize_ascii((const uint8_t *)r->value, sizeof r->value,
                                 (uint8_t *)safe, sizeof safe, (int64_t)n, list != 0) != (int64_t)n) {
        err("invalid filesystem reply");
        return;
    }
    uart_write(safe, n);
}

static void storage_list(const char *cmd, int svc) {
    struct kv_request r = {0};
    for (unsigned page = 0; page < ALIENFS_RECORDS; ++page) {
        uint64_t cursor = r.cursor;
        if (svc) {
            if (!os_kv_call(SYS_FS_LIST, &r)) { err("kv-svc is not ready"); return; }
        } else r.result = alienfs_list_from(r.cursor, r.value, sizeof(r.value), &r.cursor);
        if (r.result < 0) { storage_error(r.result); return; }
        if (!storage_payload_ok(&r) || (r.cursor && (!r.result || r.cursor <= cursor || r.cursor >= ALIENFS_RECORDS))) {
            err("invalid filesystem reply"); return;
        }
        if (!page) { print(cmd); print(":\n"); }
        storage_bytes(&r, 1);
        if (!r.cursor) return;
    }
    err("filesystem list did not terminate");
}

/* Console adapters share a request format; kv-* dispatches through the live user ELF. */
static int storage_command(const char *cmd, char *args) {
    int svc = cmd[0] == 'k' && cmd[1] == 'v' && cmd[2] == '-';
    if (!svc && !(cmd[0] == 'f' && cmd[1] == 's' && cmd[2] == '-')) return 0;
    const char *sub = cmd + 3;
    if (!svc && eq(sub, "status") && !*args) {
        if (os_fs_ensure() < 0) print("fs unavailable\n");
        else if (alienfs_write_failed()) print("fs write-failed\n");
        else if (!blk) print("fs cached: device unavailable\n");
        else if (alienfs_recovered() == ALIENFS_RECOVERED_FORMAT) print("fs ready: recovered torn superblock\n");
        else print(alienfs_recovered() == ALIENFS_RECOVERED_TAIL ? "fs ready: recovered torn tail\n" : "fs ready\n");
        return 1;
    }
    unsigned op = eq(sub, "put") ? SYS_FS_PUT : eq(sub, "get") ? SYS_FS_GET :
                  eq(sub, "ls") ? SYS_FS_LIST : eq(sub, "del") ? SYS_FS_DEL : 0;
    if (!op) return 0;
    if (!svc) (void)os_fs_ensure();
    if (op == SYS_FS_LIST) {
        if (*args) err("invalid filesystem arguments");
        else storage_list(cmd, svc);
        return 1;
    }
    struct kv_request r = {0};
    char *key = word(&args);
    size_t key_len = 0, value_len = 0;
    while (key_len <= sizeof(r.key) && key[key_len]) ++key_len;
    while (value_len <= sizeof(r.value) && args[value_len]) ++value_len;
    if (!key_len || key_len > sizeof(r.key) || value_len > sizeof(r.value) ||
        (op == SYS_FS_PUT ? !value_len : value_len != 0)) {
        err("invalid filesystem arguments"); return 1;
    }
    r.key_len = key_len;
    r.value_len = value_len;
    memcpy(r.key, key, key_len);
    memcpy(r.value, args, value_len);
    if (svc) {
        if (!os_kv_call(op, &r)) { err("kv-svc is not ready"); return 1; }
    } else if (op == SYS_FS_PUT) r.result = alienfs_put(r.key, r.key_len, r.value, r.value_len);
    else if (op == SYS_FS_GET) r.result = alienfs_get(r.key, r.key_len, r.value, sizeof(r.value));
    else r.result = alienfs_del(r.key, r.key_len);
    if (r.result < 0) storage_error(r.result);
    else if (!storage_payload_ok(&r) || (op != SYS_FS_GET && r.result)) err("invalid filesystem reply");
    else if (op != SYS_FS_GET) { print(cmd); print(" ok\n"); }
    else {
        print(cmd); print(":\n");
        storage_bytes(&r, 0);
        print("\n");
    }
    return 1;
}

static void dispatch(char *args) {
    const char *cmd = word(&args);
    if (!*cmd) return;
    if (packed_com1 && eq(cmd, "warm-dirty-probe") && !*args) {
        /* Real supervisor writes in each KVM-logged slot, on pages the host never marks. */
        *(volatile uint64_t *)(uintptr_t)WARM_GUEST_LOW_GPA = WARM_GUEST_CANARY;
        *(volatile uint64_t *)(uintptr_t)WARM_GUEST_HIGH_GPA = ~WARM_GUEST_CANARY;
        print("warm-dirty-probe ok\n");
    } else if (eq(cmd, "spawn")) spawn(args);
    else if (eq(cmd, "send")) send(args);
    else if (eq(cmd, "revoke")) revoke_or_fault(args, 0);
    else if (eq(cmd, "fault")) revoke_or_fault(args, 1);
    else if (eq(cmd, "kfault")) kfault(args);
    else if (eq(cmd, "blk-write")) disk_command(args, 1, 0);
    else if (eq(cmd, "blk-read")) disk_command(args, 0, 0);
    else if (eq(cmd, "blk-write4k")) disk_command(args, 1, 1);
    else if (eq(cmd, "blk-read4k")) disk_command(args, 0, 1);
    else if (storage_command(cmd, args) || os_user_command(cmd, args)) return;
    else if (*args) err("unexpected arguments");
    else if (eq(cmd, "ps")) ps();
    else if (eq(cmd, "mem")) memory();
    else if (eq(cmd, "uname")) print("AlienOS x86-64\n");
    else if (eq(cmd, "bootinfo")) bootinfo();
    else if (eq(cmd, "help"))
        print("help uname bootinfo ps spawn send revoke fault kfault blk-write blk-read blk-write4k "
              "blk-read4k mem elf-start elf-ps elf-pcid elf-wx elf-invalid elf-arch elf-kv-bounds elf-pointer-check "
              "elf-move elf-move-write elf-rogue elf-bench-sys elf-bench-move "
              "fs-status fs-put fs-get fs-ls fs-del kv-put kv-get kv-ls kv-del halt\n");
    else if (eq(cmd, "halt")) { print("halt\n"); poweroff(0); }
    else err("unknown command");
}

/* boot_blk_init reads MagicValue, Version and DeviceID before any write to a probed window. */
static void *probe_window(uintptr_t base, uintptr_t step) {
    for (unsigned i = 0; i < 8; ++i) {
        void *regs = (void *)(base + i * step);
        if (boot_blk_init(regs, VIRTIO_REG_BYTES, BUF_ARGS(dma), (uintptr_t)dma) == 0) return regs;
    }
    return NULL;
}

static int pvh_cmdline_is(uint64_t ptr, const char *option, size_t size) {
    if (!ptr || ptr > BOOT_RAM_LIMIT - size) return 0;
    const char *s = (const void *)(uintptr_t)ptr;
    for (size_t i = 0; i < size; ++i) if (s[i] != option[i]) return 0;
    return 1;
}

/* Accepts Multiboot2, or a PVH start_info whose RAM map covers the loaded kernel image. */
static void check_boot_info(void) {
    if (boot_magic == MB2_LOADER_MAGIC) { boot_proto = "multiboot2"; return; }
    const struct hvm_start_info *si = (const void *)(uintptr_t)boot_info;
    if (boot_magic != PVH_START_MAGIC || boot_info == 0 ||
        boot_info > BOOT_RAM_LIMIT - sizeof(*si) || si->magic != PVH_START_MAGIC)
        panic("PVH start_info");
    const uint64_t n = si->memmap_entries, map = si->memmap_paddr;
    if (si->version < 1 || n == 0 || n > 64 || map == 0 || map >= BOOT_RAM_LIMIT ||
        n * sizeof(struct hvm_memmap_entry) > BOOT_RAM_LIMIT - map) panic("PVH memmap");
    uint64_t ram = 0;
    int64_t mrc = guest_aln_check_pvh_memmap((const uint8_t *)(uintptr_t)map,
                                             n * sizeof(struct hvm_memmap_entry),
                                             (uint8_t *)&ram, sizeof ram,
                                             (int64_t)n, (int64_t)(uintptr_t)__image_end);
    if (mrc < 0) panic("PVH memmap");
    if (mrc == 0) panic("PVH memmap does not cover the kernel");
    boot_proto = "pvh";
    boot_ram = ram;
    boot_memmap_entries = (unsigned)n;
    packed_com1 = pvh_cmdline_is(si->cmdline_paddr, ALIENOS_KVM_BENCH_CMDLINE, sizeof ALIENOS_KVM_BENCH_CMDLINE);
    fs_deferred = packed_com1 || pvh_cmdline_is(si->cmdline_paddr, ALIENFS_DEFER_CMDLINE, sizeof ALIENFS_DEFER_CMDLINE);
}

_Noreturn void kernel_main(void) {
    char line[256];
    uart_init();
    (void)boot_rdtsc();
    if (!os_bootstrap_flags_ok()) panic("bootstrap entry flags");
    check_boot_info();
    /* Reset persistent kernel control pages, but not idle frames or the DMA payload. */
    zero(&tss, sizeof(tss));
    zero(caps, sizeof(caps));
    zero(objs, sizeof(objs));
    zero(ring, sizeof(ring));
    zero(bitmap, sizeof(bitmap));
    zero(domains, sizeof(domains));
    zero(dma, DMA_PAYLOAD);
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
