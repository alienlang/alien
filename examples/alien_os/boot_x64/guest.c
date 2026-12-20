/* Freestanding x86-64 platform shell; UART/ACPI ISA HAL, capabilities, IPC, PTEs, frames,
 * VirtIO-Blk MMIO, traps, boot validation, and command parsing run verified Typed Alien-S leaves. */
#include <stddef.h>
#include <stdint.h>
#include "boot_bench_protocol.h"
#include "user_domain.h"

#define SLOTS 8u
#define PAGE 4096u
#define USER_VA 0x40000000u
#define VIRTIO_REG_BYTES 512u
#define DMA_PAYLOAD 512u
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
extern uint64_t boot_blk_capacity(const void *, size_t);
extern int64_t boot_rdtsc(void);
extern int64_t hal_uart_init(void);
extern int64_t hal_uart_write(const uint8_t *, uint64_t, int64_t);
extern int64_t hal_uart_readline(uint8_t *, uint64_t);
extern int64_t hal_poweroff(int64_t);
extern int64_t guest_aln_init_tss(uint8_t *, uint64_t, uint8_t *, uint64_t, const uint8_t *, uint64_t);
extern int64_t guest_aln_init_idt_v2(uint8_t *, uint64_t, const uint8_t *, uint64_t, int64_t);
extern int64_t guest_aln_exc_gates_v2(const uint8_t *, uint64_t, const uint8_t *, uint64_t);
extern int64_t guest_aln_debug_gate_ok(const uint8_t *, uint64_t, const uint8_t *, uint64_t, uint8_t *, uint64_t);
extern int64_t guest_aln_check_boot_info(const uint8_t *, uint64_t, uint8_t *, uint64_t, const uint8_t *, uint64_t);
extern int64_t guest_aln_fault_classify(const uint8_t *, uint64_t, uint8_t *, uint64_t);
extern int64_t guest_aln_fmt(uint8_t *, uint64_t, const uint8_t *, uint64_t, int64_t);
extern int64_t guest_aln_io_op(uint8_t *, uint64_t, const uint8_t *, uint64_t, uint8_t *, uint64_t);
extern int64_t guest_aln_cmd(uint8_t *, uint64_t, uint8_t *, uint64_t, uint8_t *, uint64_t);
extern void enter_probe(void), isr_bad(void), os_syscall_entry(void);
extern void (*const boot_exception_vectors[32])(void);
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
struct kernel_ctrl {
    _Alignas(16) struct tss64 tss;
    _Alignas(16) uint8_t caps[16 * 32], objs[8 * 16], ring[16 + 4 * 24];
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
               WARM_GUEST_LOW_GPA == 0x7000u && WARM_GUEST_HIGH_GPA == 0x7fe000u &&
               WARM_GUEST_CANARY == UINT64_C(0x13579bdf2468ace0) &&
               BLK_RING_BYTES <= DMA_PAYLOAD && sizeof(struct kv_request) == 320 &&
               offsetof(struct kv_request, key_len) == 0 && offsetof(struct kv_request, value_len) == 8 &&
               offsetof(struct kv_request, cursor) == 16 && offsetof(struct kv_request, result) == 24 &&
               offsetof(struct kv_request, key) == 32 && offsetof(struct kv_request, value) == 64 &&
               USER_KEY_BYTES == 32 && USER_VALUE_BYTES == 256 && ALIENFS_RECORDS == 127,
               "PVH cmdline, warm canary GPAs, virtio DMA, and kv_request ABI must match guest_aln_* leaves");

static struct kernel_ctrl kc;
static _Alignas(16) struct gate64 idt[256];
static _Alignas(PAGE) uint8_t dma[DMA_PAYLOAD + 2 * PAGE];
static _Alignas(PAGE) uint8_t frames[SLOTS][PAGE] __attribute__((section(".bss.cold")));
static struct guest_cmd_buf cmd_ctx __attribute__((section(".bss.cold")));
_Static_assert(sizeof(dma) == DMA_PAYLOAD + 2 * PAGE, "DMA buffer holds the ring and two 4 KiB payloads");
static struct guest_state gst;
static void *blk;

static size_t cstrlen(const char *s) {
    size_t n = 0;
    while (s[n]) ++n;
    return n;
}

static void uart_write(const char *s, size_t n) {
    if (!n) return;
    if (gst.flags & 2u) {
        (void)hal_uart_write((const uint8_t *)s, n, 1);
        return;
    }
    while (n) {
        size_t count = n > 16 ? 16 : n;
        n -= count;
        (void)hal_uart_write((const uint8_t *)s, 0, 0);
        __asm__ volatile("rep outsb" : "+S"(s), "+c"(count) : "d"((uint16_t)0x3f8u) : "memory");
    }
}

static void print(const char *s) { uart_write(s, cstrlen(s)); }
static void write_buf(const uint8_t *buf, int64_t n) { if (n > 0) uart_write((const char *)buf, (size_t)n); }

static void err(const char *msg) {
    print("error: ");
    print(msg);
    print("\n");
}

static int64_t io_leaf(void *b1, size_t n1, const void *b2, size_t n2, uint64_t op) {
    cmd_ctx.act[7] = op;
    return guest_aln_io_op(b1, n1, b2, n2, (uint8_t *)&cmd_ctx, sizeof cmd_ctx);
}

static int64_t cmd_leaf(char *line, size_t ln, uint64_t op) {
    cmd_ctx.act[7] = op;
    return guest_aln_cmd((uint8_t *)&gst, sizeof gst, (uint8_t *)line, ln,
                         (uint8_t *)&cmd_ctx, sizeof cmd_ctx);
}

/* Stack-local formatter safe to call from reentrant trap paths without touching cmd_ctx. */
static void fmt_emit(int64_t op, uint64_t a0, uint64_t a1, uint64_t a2, uint64_t a3) {
    uint8_t out[128];
    uint64_t args[4] = {a0, a1, a2, a3};
    write_buf(out, guest_aln_fmt(out, sizeof out, (const uint8_t *)args, sizeof args, op));
}

static _Noreturn void poweroff(int failure) {
    (void)hal_poweroff(failure ? 1 : 0);
    for (;;) __asm__ volatile("cli; hlt");
}

static _Noreturn void panic(const char *detail) {
    print("kernel panic: ");
    print(detail);
    print("\n");
    poweroff(1);
}

/* Platform adapters shared with user_domain.c and alienfs.c. */
void os_print(const char *s) { print(s); }
void os_write(const char *s, size_t n) { uart_write(s, n); }
_Noreturn void os_panic(const char *s) { panic(s); }
void *os_blk_mmio(uint8_t **dma_out) { *dma_out = dma; return blk; }
void os_blk_disable(void) { blk = NULL; gst.flags &= ~UINT64_C(1); }

void os_rsp0(uintptr_t sp) {
    if (!sp || (sp & 15u)) panic("invalid TSS stack");
    kc.tss.rsp[0] = sp;
}

void os_rsp0_reset(void) { os_rsp0((uintptr_t)exception_stack_top); }

/* Populate TSS64, GDT TSS descriptor, and 256-entry IDT via freestanding Typed Alien-S leaves. */
static void init_traps(void) {
    const struct table_ptr idtr = {sizeof(idt) - 1, (uintptr_t)idt};
    const uint16_t selector = 0x38;
    const uint64_t targs[7] = {(uintptr_t)&kc.tss, (uintptr_t)exception_stack_top, (uintptr_t)pf_ist_top,
                               (uintptr_t)df_ist_top, (uintptr_t)db_ist_top, (uintptr_t)nmi_ist_top,
                               (uintptr_t)mc_ist_top};
    if (guest_aln_init_tss((uint8_t *)&kc.tss, sizeof kc.tss, (uint8_t *)tss_descriptor, sizeof tss_descriptor,
                           (const uint8_t *)targs, sizeof targs) != 0)
        panic("init TSS");
    if (guest_aln_init_idt_v2((uint8_t *)idt, sizeof idt, (const uint8_t *)boot_exception_vectors,
                              sizeof boot_exception_vectors, (int64_t)(uintptr_t)isr_bad) != 0)
        panic("init IDT");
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
    int64_t epoch = boot_revoke(BUF_ARGS(kc.caps), BUF_ARGS(kc.objs), slot);
    if (epoch < 2) panic("capability epoch");
    *root = cap_check(BUF_ARGS(kc.caps), BUF_ARGS(kc.objs), slot, 1);
    *child = cap_check(BUF_ARGS(kc.caps), BUF_ARGS(kc.objs), slot + SLOTS, 1);
    memset(frames[d->frame], 0, PAGE);
    if (phys_free_frame(BUF_ARGS(gst.bitmap), d->frame) != 0) panic("frame free");
    d->active = 0;
    --gst.active_count;
    return epoch;
}

/* Verify the full exception table, IST stacks, TR, PTE guards, CRC KAT, and fault classifier. */
int os_debug_gate_ok(void) {
    uint16_t tr;
    __asm__ volatile("str %0" : "=r"(tr));
    uint64_t tmp[8] = {(uintptr_t)exception_stack_top, (uintptr_t)pf_ist_top, (uintptr_t)df_ist_top,
                       (uintptr_t)db_ist_top, (uintptr_t)nmi_ist_top, (uintptr_t)mc_ist_top,
                       (uintptr_t)os_syscall_entry, tr};
    return guest_aln_debug_gate_ok((const uint8_t *)idt, sizeof idt, (const uint8_t *)&kc.tss, sizeof kc.tss,
                                   (uint8_t *)tmp, sizeof tmp) == 1 &&
           guest_aln_exc_gates_v2((const uint8_t *)idt, sizeof idt,
                                  (const uint8_t *)boot_exception_vectors, sizeof boot_exception_vectors) == 1 &&
           boot_pte_map(BUF_ARGS(user_pt), UINT64_C(1) << 52) == -1 &&
           boot_pte_map(BUF_ARGS(user_pt), 1) == -1 && alienfs_crc_selftest();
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
    if (fc == 1) {
        if (vector > 255) panic("unexpected trap");
        fmt_emit(4, vector, error, fault_addr, 0);
        poweroff(1);
    }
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
    cmd_ctx.act[5] = ((uint64_t)(probe_gp - probe_pf)) |
                     ((uint64_t)(probe_ud - probe_pf) << 16) | ((uint64_t)vector << 32);
    if (io_leaf(frame, PAGE, probe_pf, (uintptr_t)(probe_end - probe_pf), 7) != 0) panic("probe length");
    if (boot_pte_map(BUF_ARGS(user_pt), (uintptr_t)frame) != 0) panic("map probe");
    __asm__ volatile("invlpg (%0)" :: "r"((uintptr_t)USER_VA) : "memory");
    gst.probe_slot = slot;
    gst.probe_vector = vector;
    gst.probe_running = 1;
    enter_probe();
    if (gst.probe_running) panic("probe returned without a trap");
}

/* A benchmark/quirk boot can exclude replay from startup, but not from any FS access. */
int os_fs_ensure(void) {
    if (!(gst.flags & 16u)) {
        gst.flags |= 16u;
        gst.fs_status = alienfs_mount(blk ? gst.blk_sectors : 0);
    }
    return (int)gst.fs_status;
}

static void exec_storage(char *line, size_t ln, unsigned op, int svc) {
    struct kv_request *r = &cmd_ctx.req;
    unsigned max_pages = (op == SYS_FS_LIST) ? ALIENFS_RECORDS : 1u;
    for (unsigned page = 0; page < max_pages; ++page) {
        uint64_t cur = r->cursor;
        if (svc) {
            if (!os_kv_call(op, r)) {
                err("kv-svc is not ready");
                return;
            }
        } else {
            (void)os_fs_ensure();
            r->result = alienfs_exec_req(op, r);
        }
        uint64_t mode = (op == SYS_FS_LIST) ? (page ? 3u : 2u) : (op == SYS_FS_GET ? 1u : 0u);
        cmd_ctx.act[0] = (uint64_t)op | (mode << 8) | (cur << 16);
        int64_t n = cmd_leaf(line, ln, 4);
        write_buf(cmd_ctx.out, n < 0 ? -n : n);
        if (op != SYS_FS_LIST || n < 0 || r->result < 0 || !r->cursor) return;
    }
    err("filesystem list did not terminate");
}

static void dispatch(char *line) {
    size_t ln = cstrlen(line) + 1;
    (void)cmd_leaf(line, ln, 0);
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
        write_buf(cmd_ctx.out, io_leaf((uint8_t *)(uintptr_t)PAGE, BOOT_RAM_LIMIT - PAGE, &gst, sizeof gst, 11));
        return;
    case 4:
        kernel_stack_fault((uintptr_t)a[2]);
    case 5: {
        unsigned slot = 0;
        for (; slot < SLOTS; ++slot) {
            if (gst.domains[slot].active) continue;
            int64_t rc = boot_mint(BUF_ARGS(kc.caps), BUF_ARGS(kc.objs), slot);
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
        write_buf(cmd_ctx.out, cmd_leaf(line, ln, 1));
        return;
    }
    case 6: {
        int64_t cv[SLOTS];
        for (unsigned i = 0; i < SLOTS; ++i)
            cv[i] = gst.domains[i].active ? cap_check(BUF_ARGS(kc.caps), BUF_ARGS(kc.objs), i, 1) : 0;
        memcpy(&cmd_ctx.req, cv, sizeof cv);
        write_buf(cmd_ctx.out, cmd_leaf(line, ln, 2));
        return;
    }
    case 7: {
        unsigned src = (unsigned)a[2], dst = (unsigned)a[3];
        if (cap_check(BUF_ARGS(kc.caps), BUF_ARGS(kc.objs), src, 1) != 1 ||
            cap_check(BUF_ARGS(kc.caps), BUF_ARGS(kc.objs), dst, 1) != 1) {
            err("capability denied");
            return;
        }
        unsigned frame = gst.domains[dst].frame;
        memcpy(frames[frame], line + a[4], (size_t)a[5] + 1);
        int64_t received = boot_ipc(BUF_ARGS(kc.ring), frame, src | (dst << 8), a[5]);
        if (received != frame) panic("IPC ring");
        a[0] = src | (dst << 8);
        write_buf(cmd_ctx.out, io_leaf(frames[received], PAGE, &gst, sizeof gst, 12));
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
        a[0] = gst.blk_sectors;
        if (a[3] && io_leaf(payload, len, line + a[5], a[6], 5) != 0) {
            err("reserved AlienFS sectors");
            return;
        }
        int64_t rc = blk ? boot_blk_request(blk, VIRTIO_REG_BYTES, BUF_ARGS(dma), (uintptr_t)dma,
                                            (a[2] << 2) | (a[4] << 1) | a[3]) : -1;
        if (rc == -2 || rc == -3) os_blk_disable();
        a[5] = (uint64_t)rc;
        io_leaf(payload, len, &gst, sizeof gst, 6);
        write_buf(cmd_ctx.out, (int64_t)a[1]);
        return;
    }
    case 11:
        a[0] = (uint64_t)os_fs_ensure();
        a[1] = alienfs_status_word();
        write_buf(cmd_ctx.out, cmd_leaf(line, ln, 3));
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
    static const char *const berr[3] = {"PVH start_info", "PVH memmap", "PVH memmap does not cover the kernel"};
    char line[256];
    (void)hal_uart_init();
    (void)boot_rdtsc();
    if (!os_bootstrap_flags_ok()) panic("bootstrap entry flags");
    memset(&gst, 0, sizeof gst);
    const uint64_t bargs[3] = {boot_magic, boot_info, (uintptr_t)__image_end};
    int64_t brc = guest_aln_check_boot_info((const uint8_t *)(uintptr_t)1, BOOT_RAM_LIMIT - 1,
                                            (uint8_t *)&gst, sizeof gst, (const uint8_t *)bargs, sizeof bargs);
    if (brc < 0 && brc >= -3) panic(berr[-brc - 1]);
    /* Reset persistent kernel control pages, but not idle frames or the DMA payload. */
    memset(&kc, 0, sizeof kc);
    memset(dma, 0, DMA_PAYLOAD);
    init_traps();
    os_user_init();
    if (boot_ipc(BUF_ARGS(kc.ring), 0, 0, 0) != 0) panic("boot IPC");
    /* Custom KVM and QEMU microvm use 512 B strides; Firecracker uses 4 KiB strides. */
    blk = probe_window(0xfeb00000, 0x200);
    if (!blk) blk = probe_window(0xd0000000, 0x1000);
    if (blk) gst.flags |= 1u;
    gst.blk_sectors = blk ? boot_blk_capacity(blk, VIRTIO_REG_BYTES) : 0;
    if (!(gst.flags & 8u)) (void)os_fs_ensure();
    /* Share the final banner FIFO batch with the first prompt. */
    print(blk ? "AlienOS x86-64 blk=ok\nos> " : "AlienOS x86-64 blk=none\nos> ");
    for (;;) {
        if (hal_uart_readline((uint8_t *)line, sizeof line)) dispatch(line);
        else err("line too long");
        print("os> ");
    }
}
