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
extern int64_t boot_in8(int64_t);
extern int64_t boot_out8(int64_t, int64_t);
extern int64_t boot_out16(int64_t, int64_t);
extern int64_t boot_out32(int64_t, int64_t);
extern int64_t boot_rdtsc(void);
extern int64_t guest_aln_init_tss(uint8_t *, uint64_t, uint8_t *, uint64_t, const uint8_t *, uint64_t);
extern int64_t guest_aln_init_idt(uint8_t *, uint64_t, const uint8_t *, uint64_t, const uint8_t *, uint64_t);
extern int64_t guest_aln_ist_gates_ok(const uint8_t *, uint64_t, const uint8_t *, uint64_t,
                                      const uint8_t *, uint64_t);
extern int64_t guest_aln_exception_gates_ok(const uint8_t *, uint64_t, const uint8_t *, uint64_t,
                                            const uint8_t *, uint64_t);
extern int64_t guest_aln_fault_classify(const uint8_t *, uint64_t, uint8_t *, uint64_t);
extern int64_t guest_aln_fmt(uint8_t *, uint64_t, const uint8_t *, uint64_t, int64_t);
extern int64_t guest_aln_blk_prep_write(uint8_t *, uint64_t, const uint8_t *, uint64_t, int64_t, int64_t);
extern int64_t guest_aln_blk_finish(const uint8_t *, uint64_t, uint8_t *, uint64_t, int64_t, int64_t);
extern int64_t guest_aln_check_pvh_cmd(const uint8_t *, uint64_t);
extern int64_t guest_aln_check_boot_info(const uint8_t *, uint64_t, uint8_t *, uint64_t, const uint8_t *, uint64_t);
extern int64_t guest_aln_cmd(uint8_t *, uint64_t, uint8_t *, uint64_t, uint8_t *, uint64_t);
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
struct guest_state {
    uint64_t blk_sectors, boot_ram, flags, boot_memmap_entries, active_count;
    uint64_t probe_slot, probe_vector, probe_running;
    int64_t fs_status;
    struct domain domains[SLOTS];
    uint8_t bitmap[8];
};
struct guest_cmd_buf {
    uint64_t act[8];
    struct kv_request req;
    uint8_t out[4352];
};

_Static_assert(sizeof(struct tss64) == 104 && offsetof(struct tss64, rsp) == 4 &&
               offsetof(struct tss64, ist) == 36 && offsetof(struct tss64, iomap) == 102 &&
               sizeof(struct gate64) == 16 && offsetof(struct gate64, selector) == 2 &&
               offsetof(struct gate64, ist) == 4 && offsetof(struct gate64, type) == 5 &&
               offsetof(struct gate64, mid) == 6 && offsetof(struct gate64, hi) == 8 &&
               offsetof(struct gate64, reserved) == 12,
               "x86 TSS/IDT layout must match guest_aln_* leaves");
_Static_assert(sizeof(struct domain) == 32 && offsetof(struct domain, frame) == 4 &&
               offsetof(struct domain, name) == 8 && sizeof(struct guest_state) == 336 &&
               offsetof(struct guest_state, boot_ram) == 8 && offsetof(struct guest_state, flags) == 16 &&
               offsetof(struct guest_state, boot_memmap_entries) == 24 &&
               offsetof(struct guest_state, active_count) == 32 &&
               offsetof(struct guest_state, domains) == 72 && offsetof(struct guest_state, bitmap) == 328 &&
               sizeof(struct guest_cmd_buf) == 4736 && offsetof(struct guest_cmd_buf, req) == 64 &&
               offsetof(struct guest_cmd_buf, out) == 384,
               "guest_state/guest_cmd_buf ABI layout must match guest_aln_* leaves");
_Static_assert(sizeof(ALIENFS_DEFER_CMDLINE) == 14 && sizeof(ALIENOS_KVM_BENCH_CMDLINE) == 34 &&
               BLK_RING_BYTES <= DMA_PAYLOAD && sizeof(struct kv_request) == 320 &&
               offsetof(struct kv_request, key_len) == 0 && offsetof(struct kv_request, value_len) == 8 &&
               offsetof(struct kv_request, cursor) == 16 && offsetof(struct kv_request, result) == 24 &&
               offsetof(struct kv_request, key) == 32 && offsetof(struct kv_request, value) == 64 &&
               USER_KEY_BYTES == 32 && USER_VALUE_BYTES == 256 && ALIENFS_RECORDS == 127,
               "PVH cmdline, virtio DMA, and kv_request ABI layout must match guest_aln_* leaves");

static _Alignas(16) struct tss64 tss;
static _Alignas(16) struct gate64 idt[256];
static _Alignas(16) uint8_t caps[16 * 32], objs[8 * 16], ring[16 + 4 * 24];
static _Alignas(PAGE) uint8_t dma[DMA_PAYLOAD + 2 * PAGE];
static _Alignas(PAGE) uint8_t frames[SLOTS][PAGE] __attribute__((section(".bss.cold")));
static struct guest_cmd_buf cmd_ctx __attribute__((section(".bss.cold")));
_Static_assert(sizeof(dma) == DMA_PAYLOAD + 2 * PAGE, "DMA buffer holds the ring and two 4 KiB payloads");
static struct guest_state gst;
static void *blk;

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
        if (gst.flags & 2u) {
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
void os_number(uint64_t n) { fmt_emit(0, n, 0, 0, 0); }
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
    struct domain *d = &gst.domains[slot];
    int64_t epoch = boot_revoke(BUF_ARGS(caps), BUF_ARGS(objs), slot);
    if (epoch < 2) panic("capability epoch");
    *root = cap_check(BUF_ARGS(caps), BUF_ARGS(objs), slot, 1);
    *child = cap_check(BUF_ARGS(caps), BUF_ARGS(objs), slot + SLOTS, 1);
    memset(frames[d->frame], 0, PAGE);
    if (phys_free_frame(BUF_ARGS(gst.bitmap), d->frame) != 0) panic("frame free");
    d->active = 0;
    --gst.active_count;
    return epoch;
}

/* Reports a CPL0 trap. #PF and #DF arrive on IST stacks, so a bad kernel RSP still gets here. */
static _Noreturn void kernel_trap(uint64_t vector, uint64_t error, uintptr_t fault_addr) {
    if (vector > 255) panic("unexpected trap");
    fmt_emit(4, vector, error, fault_addr, 0);
    poweroff(1);
}

/* Verify the full exception table, not only the entries with dedicated ISTs. */
int os_debug_gate_ok(void) {
    const uint64_t tops[6] = {(uintptr_t)exception_stack_top, (uintptr_t)pf_ist_top, (uintptr_t)df_ist_top,
                              (uintptr_t)db_ist_top, (uintptr_t)nmi_ist_top, (uintptr_t)mc_ist_top};
    uint16_t tr;
    __asm__ volatile("str %0" : "=r"(tr));
    uint64_t fa[7] = {1, 0, 0x18, 0, (uintptr_t)os_syscall_entry, (uintptr_t)os_syscall_entry, 0};
    uint64_t fb[7] = {1, 0, 0x18, 0, (uintptr_t)os_syscall_entry + 1, (uintptr_t)os_syscall_entry, 0};
    uint64_t fc[7] = {14, 0, 0x18, 0, (uintptr_t)os_syscall_entry, (uintptr_t)os_syscall_entry, 0};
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
           guest_aln_fault_classify((const uint8_t *)&gst, sizeof gst, (uint8_t *)fa, sizeof fa) == 2 &&
           guest_aln_fault_classify((const uint8_t *)&gst, sizeof gst, (uint8_t *)fb, sizeof fb) == 1 &&
           guest_aln_fault_classify((const uint8_t *)&gst, sizeof gst, (uint8_t *)fc, sizeof fc) == 1;
}

/* User traps use the TSS or a dedicated IST, never an untrusted or shell stack. */
int kernel_fault(uint64_t vector, uint64_t error, uint64_t cs, uintptr_t fault_addr, uintptr_t rip,
                 uint64_t saved_rflags) {
    if (!os_supervisor_flags_ok()) {
        os_note_entry_flag_leak();
        panic("trap entry flags");
    }
    if ((cs & 3) == 3) os_note_dirty_trap(saved_rflags);
    uint64_t fa[7] = {vector, error, cs, fault_addr, rip, (uintptr_t)os_syscall_entry, 0};
    int64_t fc = guest_aln_fault_classify((const uint8_t *)&gst, sizeof gst, (uint8_t *)fa, sizeof fa);
    if (fc == 0) panic("double fault"); /* #DF leaves the saved CS:RIP undefined. */
    if (fc == 1) kernel_trap(vector, error, fault_addr);
    if (fc == 2) return os_user_debug_entry_fault();
    if (os_user_fault(vector, error, fault_addr, cs)) return 1;
    if ((int64_t)fa[6] == 0) panic("unexpected trap");
    if ((int64_t)fa[6] != 1) panic("unexpected fault state");
    unsigned slot = (unsigned)gst.probe_slot, frame = gst.domains[slot].frame;
    int64_t root, child;
    if (boot_pte_map(BUF_ARGS(user_pt), 0) != 0) panic("unmap");
    __asm__ volatile("invlpg (%0)" :: "r"((uintptr_t)USER_VA) : "memory");
    retire(slot, &root, &child);
    if (root != 0 || child != 0) panic("capability survived fault revoke");
    gst.probe_running = 0;
    fmt_emit(5, vector, slot, frame, 0);
    return 0;
}

static void run_probe(unsigned slot, unsigned vector) {
    uint8_t *frame = frames[gst.domains[slot].frame];
    const uint8_t *begin = vector == 14 ? probe_pf : vector == 13 ? probe_gp : probe_ud;
    const uint8_t *end = vector == 14 ? probe_gp : vector == 13 ? probe_ud : probe_end;
    size_t len = (uintptr_t)end - (uintptr_t)begin;
    if (len == 0 || len > PAGE) panic("probe length");
    memset(frame, 0, PAGE);
    memcpy(frame, begin, len);
    if (boot_pte_map(BUF_ARGS(user_pt), (uintptr_t)frame) != 0) panic("map probe");
    __asm__ volatile("invlpg (%0)" :: "r"((uintptr_t)USER_VA) : "memory");
    gst.probe_slot = slot;
    gst.probe_vector = vector;
    gst.probe_running = 1;
    enter_probe();
    if (gst.probe_running) panic("probe returned without a trap");
}

static void err(const char *msg) {
    print("error: ");
    print(msg);
    print("\n");
}

/* Both the raw console and AlienFS go through the checked S2 transport. */
static int64_t disk_request(uint32_t sector, unsigned wr, unsigned big) {
    if (!blk) return -1;
    int64_t rc = boot_blk_request(blk, VIRTIO_REG_BYTES, BUF_ARGS(dma), (uintptr_t)dma,
                                  ((uint64_t)sector << 2) | (big << 1) | wr);
    if (rc == -2 || rc == -3) {
        blk = NULL;
        gst.flags &= ~UINT64_C(1);
    }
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
    if (!blk || gst.blk_sectors < 16u || (uint64_t)sector > gst.blk_sectors - 16u) return NULL;
    int64_t rc = boot_blk_read8k(blk, VIRTIO_REG_BYTES, BUF_ARGS(dma), (uintptr_t)dma, sector);
    if (rc == -2 || rc == -3) {
        blk = NULL;
        gst.flags &= ~UINT64_C(1);
    }
    return rc == 0 ? dma + DMA_PAYLOAD : NULL;
}

void os_block_ack_isr(void) {
    if (blk) (void)boot_blk_ack_isr(blk, VIRTIO_REG_BYTES);
}

/* A benchmark/quirk boot can exclude replay from startup, but not from any FS access. */
int os_fs_ensure(void) {
    if (!(gst.flags & 16u)) {
        gst.flags |= 16u;
        gst.fs_status = alienfs_mount(blk ? gst.blk_sectors : 0);
    }
    return (int)gst.fs_status;
}

static int64_t run_cmd_leaf(char *line, size_t ln, uint64_t op) {
    cmd_ctx.act[7] = op;
    return guest_aln_cmd((uint8_t *)&gst, sizeof gst, (uint8_t *)line, ln,
                         (uint8_t *)&cmd_ctx, sizeof cmd_ctx);
}

static void exec_storage(char *line, size_t ln, unsigned op, int svc) {
    if (!svc) (void)os_fs_ensure();
    struct kv_request *r = &cmd_ctx.req;
    if (op == SYS_FS_LIST) {
        for (unsigned page = 0; page < ALIENFS_RECORDS; ++page) {
            uint64_t cur = r->cursor;
            if (svc) {
                if (!os_kv_call(SYS_FS_LIST, r)) {
                    err("kv-svc is not ready");
                    return;
                }
            } else {
                r->result = alienfs_list_from(r->cursor, r->value, sizeof(r->value), &r->cursor);
            }
            cmd_ctx.act[0] = (uint64_t)SYS_FS_LIST | ((uint64_t)(page ? 3 : 2) << 8) | (cur << 16);
            int64_t n = run_cmd_leaf(line, ln, 4);
            write_buf(cmd_ctx.out, n < 0 ? -n : n);
            if (n < 0 || r->result < 0 || !r->cursor) return;
        }
        err("filesystem list did not terminate");
        return;
    }
    if (svc) {
        if (!os_kv_call(op, r)) {
            err("kv-svc is not ready");
            return;
        }
    } else if (op == SYS_FS_PUT) {
        r->result = alienfs_put(r->key, r->key_len, r->value, r->value_len);
    } else if (op == SYS_FS_GET) {
        r->result = alienfs_get(r->key, r->key_len, r->value, sizeof(r->value));
    } else {
        r->result = alienfs_del(r->key, r->key_len);
    }
    cmd_ctx.act[0] = (uint64_t)op | ((uint64_t)(op == SYS_FS_GET ? 1 : 0) << 8);
    int64_t n = run_cmd_leaf(line, ln, 4);
    write_buf(cmd_ctx.out, n < 0 ? -n : n);
}

static void dispatch(char *line) {
    size_t ln = cstrlen(line) + 1;
    (void)run_cmd_leaf(line, ln, 0);
    uint64_t *a = cmd_ctx.act;
    switch (a[0]) {
    case 0:
        write_buf(cmd_ctx.out, (int64_t)a[1]);
        return;
    case 1:
        write_buf(cmd_ctx.out, (int64_t)a[1]);
        poweroff(0);
    case 2:
        if (!os_user_command(line + a[2], line + a[3]))
            err(line[a[3]] ? "unexpected arguments" : "unknown command");
        return;
    case 3:
        /* Real supervisor writes in each KVM-logged slot, on pages the host never marks. */
        *(volatile uint64_t *)(uintptr_t)WARM_GUEST_LOW_GPA = WARM_GUEST_CANARY;
        *(volatile uint64_t *)(uintptr_t)WARM_GUEST_HIGH_GPA = ~WARM_GUEST_CANARY;
        print("warm-dirty-probe ok\n");
        return;
    case 4:
        kernel_stack_fault((uintptr_t)a[2]);
    case 5: {
        unsigned slot = 0;
        for (; slot < SLOTS; ++slot) {
            if (gst.domains[slot].active) continue;
            int64_t rc = boot_mint(BUF_ARGS(caps), BUF_ARGS(objs), slot);
            if (rc == 0) break;
            if (rc == -2) panic("capability rollback");
        }
        if (slot == SLOTS) {
            err("no free domain slots");
            return;
        }
        int64_t frame = phys_alloc_frame(BUF_ARGS(gst.bitmap));
        if (frame < 0 || frame >= SLOTS) panic("frame allocation");
        memset(frames[frame], 0, PAGE);
        a[5] = slot;
        a[6] = (uint64_t)frame;
        write_buf(cmd_ctx.out, run_cmd_leaf(line, ln, 1));
        return;
    }
    case 6: {
        int64_t cv[SLOTS];
        for (unsigned i = 0; i < SLOTS; ++i)
            cv[i] = gst.domains[i].active ? cap_check(BUF_ARGS(caps), BUF_ARGS(objs), i, 1) : 0;
        memcpy(&cmd_ctx.req, cv, sizeof cv);
        write_buf(cmd_ctx.out, run_cmd_leaf(line, ln, 2));
        return;
    }
    case 7: {
        unsigned src = (unsigned)a[2], dst = (unsigned)a[3];
        if (cap_check(BUF_ARGS(caps), BUF_ARGS(objs), src, 1) != 1 ||
            cap_check(BUF_ARGS(caps), BUF_ARGS(objs), dst, 1) != 1) {
            err("capability denied");
            return;
        }
        unsigned frame = gst.domains[dst].frame;
        memcpy(frames[frame], line + a[4], (size_t)a[5] + 1);
        int64_t received = boot_ipc(BUF_ARGS(ring), frame, src | (dst << 8), a[5]);
        if (received != frame) panic("IPC ring");
        fmt_emit(6, src | (dst << 8), 0, 0, 0);
        uart_write((const char *)frames[received], (size_t)a[5]);
        print("\n");
        return;
    }
    case 8: {
        int64_t root = 0, child = 0;
        uint64_t epoch = (uint64_t)retire((unsigned)a[2], &root, &child);
        fmt_emit(3, a[2], epoch, (uint64_t)root, (uint64_t)child);
        if (root != 0 || child != 0) panic("capability survived revoke");
        return;
    }
    case 9:
        run_probe((unsigned)a[2], (unsigned)a[3]);
        return;
    case 10: {
        size_t len = a[4] ? PAGE : 512;
        uint8_t *payload = dma + DMA_PAYLOAD;
        if (a[3] && guest_aln_blk_prep_write(payload, len, (const uint8_t *)(line + a[5]), a[6],
                                             (int64_t)a[2], (int64_t)gst.blk_sectors) != 0) {
            err("reserved AlienFS sectors");
            return;
        }
        int64_t rc = disk_request((uint32_t)a[2], (unsigned)a[3], (unsigned)a[4]);
        guest_aln_blk_finish(payload, len, (uint8_t *)&cmd_ctx, sizeof cmd_ctx, rc, (int64_t)a[3]);
        write_buf(cmd_ctx.out, (int64_t)a[1]);
        return;
    }
    case 11:
        a[0] = (uint64_t)os_fs_ensure();
        a[1] = (uint64_t)(alienfs_write_failed() != 0) | ((uint64_t)alienfs_recovered() << 8);
        write_buf(cmd_ctx.out, run_cmd_leaf(line, ln, 3));
        return;
    case 12:
        exec_storage(line, ln, (unsigned)a[2], (int)a[3]);
        return;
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

_Noreturn void kernel_main(void) {
    char line[256];
    uart_init();
    (void)boot_rdtsc();
    if (!os_bootstrap_flags_ok()) panic("bootstrap entry flags");
    memset(&gst, 0, sizeof gst);
    const uint64_t bargs[3] = {boot_magic, boot_info, (uintptr_t)__image_end};
    int64_t brc = guest_aln_check_boot_info((const uint8_t *)(uintptr_t)1, BOOT_RAM_LIMIT - 1,
                                            (uint8_t *)&gst, sizeof gst, (const uint8_t *)bargs, sizeof bargs);
    if (brc == -1) panic("PVH start_info");
    if (brc == -2) panic("PVH memmap");
    if (brc == -3) panic("PVH memmap does not cover the kernel");
    /* Reset persistent kernel control pages, but not idle frames or the DMA payload. */
    memset(&tss, 0, sizeof tss);
    memset(caps, 0, sizeof caps);
    memset(objs, 0, sizeof objs);
    memset(ring, 0, sizeof ring);
    memset(dma, 0, DMA_PAYLOAD);
    init_traps();
    os_user_init();
    /* Exactly eight real frames backed by the kernel's reserved physical pool. */
    for (size_t i = 1; i < sizeof(gst.bitmap); ++i) gst.bitmap[i] = 255;
    if (boot_ipc(BUF_ARGS(ring), 0, 0, 0) != 0) panic("boot IPC");
    /* Custom KVM and QEMU microvm use 512 B strides; Firecracker uses 4 KiB strides. */
    blk = probe_window(0xfeb00000, 0x200);
    if (!blk) blk = probe_window(0xd0000000, 0x1000);
    if (blk) gst.flags |= 1u;
    gst.blk_sectors = blk ? boot_blk_capacity(blk, VIRTIO_REG_BYTES) : 0;
    if (!(gst.flags & 8u)) (void)os_fs_ensure();
    /* Share the final banner FIFO batch with the first prompt. */
    print(blk ? "AlienOS x86-64 blk=ok\nos> " : "AlienOS x86-64 blk=none\nos> ");
    for (;;) {
        if (readline(line, sizeof(line))) dispatch(line);
        else err("line too long");
        print("os> ");
    }
}
