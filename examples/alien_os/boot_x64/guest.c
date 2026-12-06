/* Freestanding x86 platform and serial policy. Capabilities, IPC, PTEs, frames and
 * all virtio MMIO/queue operations execute the verified Typed Alien-S leaves. */
#include <stddef.h>
#include <stdint.h>

#define SLOTS 8u
#define PAGE 4096u
#define USER_VA 0x40000000u
#define COM1 0x3f8u
#define VIRTIO_REG_BYTES 512u
#define DMA_PAYLOAD 512u
/* boot_blk_desc: descriptors 0..127, avail 128..149, used 160..229, header 240..255, status 256. */
#define BLK_RING_BYTES 257u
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
extern void enter_probe(void), isr_ud(void), isr_gp(void), isr_pf(void), isr_df(void), isr_bad(void);
extern _Noreturn void kernel_stack_fault(uintptr_t sp);
extern uint8_t probe_pf[], probe_gp[], probe_ud[], probe_end[], exception_stack_top[];
extern uint8_t pf_ist_top[], df_ist_top[], __image_end[];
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

_Static_assert(sizeof(struct tss64) == 104, "x86 TSS layout");
_Static_assert(sizeof(struct gate64) == 16, "x86 IDT gate layout");
_Static_assert(sizeof(struct hvm_start_info) == 56, "PVH start_info layout");
_Static_assert(sizeof(struct hvm_memmap_entry) == 24, "PVH memmap layout");
_Static_assert(BLK_RING_BYTES <= DMA_PAYLOAD, "virtio ring overlaps the DMA payload");

static _Alignas(16) struct tss64 tss;
static _Alignas(16) struct gate64 idt[256];
static _Alignas(16) uint8_t caps[16 * 32], objs[8 * 16], ring[16 + 4 * 24];
static _Alignas(8) uint8_t bitmap[8];
static _Alignas(PAGE) uint8_t frames[SLOTS][PAGE], dma[DMA_PAYLOAD + PAGE];
_Static_assert(sizeof(dma) == DMA_PAYLOAD + PAGE, "DMA buffer holds the ring and a 4 KiB payload");
static struct domain domains[SLOTS];
static void *blk;
static const char *boot_proto;
static uint64_t boot_ram;
static unsigned boot_memmap_entries;
static unsigned active_count;
static volatile unsigned probe_slot, probe_vector;
static volatile unsigned probe_running;

static inline void out8(uint16_t port, uint8_t byte) {
    __asm__ volatile("outb %0,%1" :: "a"(byte), "Nd"(port));
}
static inline void out16(uint16_t port, uint16_t word) {
    __asm__ volatile("outw %0,%1" :: "a"(word), "Nd"(port));
}
static inline uint8_t in8(uint16_t port) {
    uint8_t v;
    __asm__ volatile("inb %1,%0" : "=a"(v) : "Nd"(port));
    return v;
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

/* THRE guarantees the transmit FIFO is empty. Each string-I/O batch fits its 16 bytes. */
static void uart_write(const char *s, size_t n) {
    while (n != 0) {
        size_t count = n > 16 ? 16 : n;
        n -= count;
        while (!(in8(COM1 + 5) & 0x20)) __asm__ volatile("pause");
        __asm__ volatile("rep outsb" : "+S"(s), "+c"(count) : "d"((uint16_t)COM1) : "memory");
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

/* A nonzero ist selects a TSS IST stack, which the CPU loads even for a CPL0 fault. */
static void set_gate(unsigned vector, void (*isr)(void), uint8_t ist) {
    uintptr_t addr = (uintptr_t)isr;
    idt[vector] = (struct gate64){(uint16_t)addr, 0x18, ist, 0x8e,
                                  (uint16_t)(addr >> 16), (uint32_t)(addr >> 32), 0};
}
static void init_traps(void) {
    const struct table_ptr idtr = {sizeof(idt) - 1, (uintptr_t)idt};
    const uint16_t selector = 0x30;
    const uintptr_t base = (uintptr_t)&tss;
    tss.rsp[0] = (uintptr_t)exception_stack_top;
    tss.ist[0] = (uintptr_t)pf_ist_top;
    tss.ist[1] = (uintptr_t)df_ist_top;
    tss.iomap = sizeof(tss);
    tss_descriptor[0] = (sizeof(tss) - 1) | ((base & 0xffffffu) << 16)
                        | UINT64_C(0x890000000000) | ((base & 0xff000000u) << 32);
    tss_descriptor[1] = base >> 32;
    for (unsigned i = 0; i < 256; ++i) set_gate(i, isr_bad, 0);
    set_gate(6, isr_ud, 0);
    set_gate(8, isr_df, 2);
    set_gate(13, isr_gp, 0);
    set_gate(14, isr_pf, 1);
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

/* Ring-3 faults run on the TSS rsp0 stack (#PF on IST1), never on the probe/shell stack. */
void kernel_fault(uint64_t vector, uint64_t error, uint64_t cs, uintptr_t fault_addr, uintptr_t rip) {
    if (vector == 8) panic("double fault"); /* #DF leaves the saved CS:RIP undefined. */
    if ((cs & 3) != 3) kernel_trap(vector, error, fault_addr);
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
    if (!*s) return 0;
    uint64_t n = 0;
    for (; *s; ++s) {
        if (*s < '0' || *s > '9') return 0;
        n = n * 10 + (unsigned)(*s - '0');
        if (n > UINT32_MAX) return 0;
    }
    *out = (uint32_t)n;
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

static void disk_command(char *args, unsigned wr, unsigned big) {
    uint32_t sector;
    const size_t len = big ? PAGE : 512;
    uint8_t *payload = dma + DMA_PAYLOAD;
    if (!decimal(word(&args), &sector) || (wr ? !*args : *args != 0)) {
        err(wr ? "usage: blk-write <sector> <text>" : "usage: blk-read <sector>"); return;
    }
    if (!blk) { err("no virtio-mmio block device"); return; }
    if (wr) {
        zero(payload, len);
        for (size_t i = 0; args[i]; ++i) payload[i] = (uint8_t)args[i];
    }
    const uint64_t req = ((uint64_t)sector << 2) | (big << 1) | wr;
    int64_t rc = boot_blk_request(blk, VIRTIO_REG_BYTES, BUF_ARGS(dma), (uintptr_t)dma, req);
    /* -2: the leaf reset the device after a timeout or bad completion; -3: reset failed too. */
    if (rc == -2 || rc == -3) {
        blk = NULL;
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

static void dispatch(char *args) {
    const char *cmd = word(&args);
    if (!*cmd) return;
    if (eq(cmd, "spawn")) spawn(args);
    else if (eq(cmd, "send")) send(args);
    else if (eq(cmd, "revoke")) revoke_or_fault(args, 0);
    else if (eq(cmd, "fault")) revoke_or_fault(args, 1);
    else if (eq(cmd, "kfault")) kfault(args);
    else if (eq(cmd, "blk-write")) disk_command(args, 1, 0);
    else if (eq(cmd, "blk-read")) disk_command(args, 0, 0);
    else if (eq(cmd, "blk-write4k")) disk_command(args, 1, 1);
    else if (eq(cmd, "blk-read4k")) disk_command(args, 0, 1);
    else if (*args) err("unexpected arguments");
    else if (eq(cmd, "ps")) ps();
    else if (eq(cmd, "mem")) memory();
    else if (eq(cmd, "uname")) print("AlienOS x86-64\n");
    else if (eq(cmd, "bootinfo")) bootinfo();
    else if (eq(cmd, "help"))
        print("help uname bootinfo ps spawn send revoke fault kfault blk-write blk-read blk-write4k "
              "blk-read4k mem halt\n");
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

/* Accepts Multiboot2, or a PVH start_info whose RAM map covers the loaded kernel image. */
static void check_boot_info(void) {
    if (boot_magic == MB2_LOADER_MAGIC) { boot_proto = "multiboot2"; return; }
    const struct hvm_start_info *si = (const void *)(uintptr_t)boot_info;
    if (boot_magic != PVH_START_MAGIC || boot_info == 0 ||
        boot_info > BOOT_RAM_LIMIT - sizeof(*si) || si->magic != PVH_START_MAGIC)
        panic("PVH start_info");
    const uint64_t n = si->memmap_entries, map = si->memmap_paddr;
    if (si->version < 1 || n == 0 || n > 64 || map >= BOOT_RAM_LIMIT ||
        n * sizeof(struct hvm_memmap_entry) > BOOT_RAM_LIMIT - map) panic("PVH memmap");
    const struct hvm_memmap_entry *e = (const void *)(uintptr_t)map;
    uint64_t ram = 0;
    int covers = 0;
    for (uint64_t i = 0; i < n; ++i) {
        if (e[i].type != 1) continue;
        if (e[i].size > UINT64_MAX - e[i].addr || e[i].size > UINT64_MAX - ram) panic("PVH memmap");
        ram += e[i].size;
        if (e[i].addr <= 0x100000 && e[i].addr + e[i].size >= (uintptr_t)__image_end) covers = 1;
    }
    if (!covers) panic("PVH memmap does not cover the kernel");
    boot_proto = "pvh";
    boot_ram = ram;
    boot_memmap_entries = (unsigned)n;
}

_Noreturn void kernel_main(void) {
    char line[256];
    uart_init();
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
    /* Exactly eight real frames backed by the kernel's reserved physical pool. */
    for (size_t i = 1; i < sizeof(bitmap); ++i) bitmap[i] = 255;
    if (boot_ipc(BUF_ARGS(ring), 0, 0, 0) != 0) panic("boot IPC");
    /* Custom KVM and QEMU microvm use 512 B strides; Firecracker uses 4 KiB strides. */
    blk = probe_window(0xfeb00000, 0x200);
    if (!blk) blk = probe_window(0xd0000000, 0x1000);
    print(blk ? "AlienOS x86-64 blk=ok\n" : "AlienOS x86-64 blk=none\n");
    for (;;) {
        print("os> ");
        if (readline(line, sizeof(line))) dispatch(line);
        else err("line too long");
    }
}
