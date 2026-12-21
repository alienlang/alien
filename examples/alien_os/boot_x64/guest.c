/* Thin freestanding x86-64 platform shell; UART/ACPI ISA HAL, capabilities, IPC, PTEs, frames,
 * VirtIO-Blk MMIO, traps, boot validation, and command dispatch run verified Typed Alien-S leaves. */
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

extern int64_t phys_alloc_frame(void *, size_t), phys_free_frame(void *, size_t, uint64_t);
extern int64_t cap_check(const void *, size_t, const void *, size_t, uint64_t, uint64_t);
extern int64_t boot_mint(void *, size_t, void *, size_t, uint64_t);
extern int64_t boot_revoke(void *, size_t, void *, size_t, uint64_t);
extern int64_t boot_ipc(void *, size_t, uint64_t, uint64_t, uint64_t);
extern int64_t boot_pte_map(void *, size_t, uintptr_t), boot_rdtsc(void);
extern int64_t boot_blk_init(void *, size_t, void *, size_t, uintptr_t);
extern int64_t boot_blk_request(void *, size_t, void *, size_t, uintptr_t, uint64_t);
extern uint64_t boot_blk_capacity(const void *, size_t);
extern int64_t hal_uart_init(void), hal_uart_write(const uint8_t *, uint64_t, int64_t);
extern int64_t hal_uart_readline(uint8_t *, uint64_t), hal_poweroff(int64_t);
extern int64_t guest4_sys_op(uint8_t *, uint64_t, uint8_t *, uint64_t, uint8_t *, uint64_t);
extern int64_t guest4_step(uint8_t *, uint64_t, uint8_t *, uint64_t, uint8_t *, uint64_t);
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
    uint64_t st[8];
};
struct kernel_ctrl {
    _Alignas(16) struct gate64 idt[256];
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
               offsetof(struct guest_state, probe_slot) == 40 &&
               offsetof(struct guest_state, probe_running) == 56 &&
               offsetof(struct guest_state, domains) == 72 && offsetof(struct guest_state, bitmap) == 328 &&
               sizeof(struct guest_cmd_buf) == 4800 && offsetof(struct guest_cmd_buf, req) == 64 &&
               offsetof(struct guest_cmd_buf, out) == 384 && offsetof(struct guest_cmd_buf, st) == 4736,
               "guest_state/guest_cmd_buf ABI layout must match guest4_* leaves");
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
static _Alignas(PAGE) uint8_t dma[DMA_PAYLOAD + 2 * PAGE];
static _Alignas(PAGE) uint8_t frames[SLOTS][PAGE] __attribute__((section(".bss.cold")));
static struct guest_cmd_buf cmd_ctx __attribute__((section(".bss.cold")));
_Static_assert(sizeof(dma) == DMA_PAYLOAD + 2 * PAGE, "DMA buffer holds the ring and two 4 KiB payloads");
static struct guest_state gst;
static void *blk;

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

/* Platform adapters shared with user_domain.c and alienfs.c. */
void os_write(const char *s, size_t n) {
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

size_t os_strlen(const char *s) {
    size_t n = 0;
    while (s[n]) ++n;
    return n;
}

void os_print(const char *s) { os_write(s, os_strlen(s)); }

static int64_t sys_op(void *b1, size_t n1, void *b2, size_t n2, void *b3, size_t n3, uint64_t op) {
    if (op == 6) cmd_ctx.act[7] = n3;
    else ((uint64_t *)b3)[8] = op;
    return guest4_sys_op(b1, n1, b2, n2, op == 6 ? (uint8_t *)&cmd_ctx : (uint8_t *)b3,
                         op == 6 ? sizeof cmd_ctx : n3);
}

static _Noreturn void poweroff(int failure) {
    (void)hal_poweroff(failure ? 1 : 0);
    for (;;) __asm__ volatile("cli; hlt");
}

_Noreturn void os_panic(const char *detail) {
    os_print("kernel panic: ");
    os_print(detail);
    os_print("\n");
    poweroff(1);
}

void *os_blk_mmio(uint8_t **dma_out) { *dma_out = dma; return blk; }
void os_blk_disable(void) { blk = NULL; gst.flags &= ~UINT64_C(1); }

void os_rsp0(uintptr_t sp) {
    if (!sp || (sp & 15u)) os_panic("invalid TSS stack");
    kc.tss.rsp[0] = sp;
}

void os_rsp0_reset(void) { os_rsp0((uintptr_t)exception_stack_top); }

/* Revokes a slot, then reads back its root and derived child capabilities for the caller. */
static int64_t retire_slot(unsigned slot, int64_t *root, int64_t *child) {
    int64_t epoch = boot_revoke(BUF_ARGS(kc.caps), BUF_ARGS(kc.objs), slot);
    if (epoch < 2) os_panic("capability epoch");
    *root = cap_check(BUF_ARGS(kc.caps), BUF_ARGS(kc.objs), slot, 1);
    *child = cap_check(BUF_ARGS(kc.caps), BUF_ARGS(kc.objs), slot + SLOTS, 1);
    uint32_t fr = gst.domains[slot].frame;
    memset(frames[fr], 0, PAGE);
    if (phys_free_frame(BUF_ARGS(gst.bitmap), fr) != 0) os_panic("frame free");
    gst.domains[slot].active = 0;
    --gst.active_count;
    return epoch;
}

/* Verify the full exception table, IST stacks, TR, PTE guards, CRC KAT, and fault classifier. */
int os_debug_gate_ok(void) {
    uint16_t tr;
    __asm__ volatile("str %0" : "=r"(tr));
    uint64_t a[10] = {(uintptr_t)exception_stack_top, (uintptr_t)pf_ist_top, (uintptr_t)df_ist_top,
                      (uintptr_t)db_ist_top, (uintptr_t)nmi_ist_top, (uintptr_t)mc_ist_top,
                      (uintptr_t)os_syscall_entry, tr, 0, 0};
    return sys_op(kc.idt, sizeof kc.idt, &kc.tss, sizeof kc.tss, a, sizeof a, 2) == 1 &&
           sys_op(kc.idt, sizeof kc.idt, (void *)boot_exception_vectors, sizeof boot_exception_vectors, a, sizeof a, 3) == 1 &&
           boot_pte_map(BUF_ARGS(user_pt), UINT64_C(1) << 52) == -1 &&
           boot_pte_map(BUF_ARGS(user_pt), 1) == -1 && alienfs_crc_selftest();
}

/* User traps use the TSS or a dedicated IST, never an untrusted or shell stack. */
int kernel_fault(uint64_t vector, uint64_t error, uint64_t cs, uintptr_t fault_addr, uintptr_t rip,
                 uint64_t saved_rflags) {
    if (!os_supervisor_flags_ok()) {
        os_note_entry_flag_leak();
        os_panic("trap entry flags");
    }
    if ((cs & 3) == 3) os_note_dirty_trap(saved_rflags);
    uint64_t fa[7] = {vector, error, cs, fault_addr, rip, (uintptr_t)os_syscall_entry, 0};
    uint64_t out[16] = {[8] = 5};
    int64_t fc = guest4_sys_op((uint8_t *)&gst, sizeof gst, (uint8_t *)fa, sizeof fa, (uint8_t *)out, sizeof out);
    if (fc == 0) os_panic((const char *)out); /* #DF leaves the saved CS:RIP undefined. */
    if (fc == 1) {
        if ((int64_t)fa[6] > 0) os_write((const char *)out, (size_t)fa[6]);
        poweroff(1);
    }
    if (fc == 2) return os_user_debug_entry_fault();
    if (os_user_fault(vector, error, fault_addr, cs)) return 1;
    if ((int64_t)fa[6] != 1) os_panic((const char *)out);
    int64_t root = 0, child = 0;
    if (boot_pte_map(BUF_ARGS(user_pt), 0) != 0) os_panic("unmap");
    __asm__ volatile("invlpg (%0)" :: "r"((uintptr_t)USER_VA) : "memory");
    (void)retire_slot((unsigned)gst.probe_slot, &root, &child);
    if (root != 0 || child != 0) os_panic("capability survived fault revoke");
    gst.probe_running = 0;
    if ((int64_t)out[15] > 0) os_write((const char *)out, (size_t)out[15]);
    return 0;
}

/* A benchmark/quirk boot can exclude replay from startup, but not from any FS access. */
int os_fs_ensure(void) {
    if (!(gst.flags & 16u)) {
        gst.flags |= 16u;
        gst.fs_status = alienfs_mount(blk ? gst.blk_sectors : 0);
    }
    return (int)gst.fs_status;
}

static void guest_run(char *line, uint64_t phase, uint64_t init_rc) {
    uint64_t *a = cmd_ctx.act;
    cmd_ctx.st[0] = phase;
    a[1] = init_rc;
    for (;;) {
        int64_t act = guest4_step((uint8_t *)&gst, sizeof gst, (uint8_t *)line, 256,
                                  (uint8_t *)&cmd_ctx, sizeof cmd_ctx);
        if (act == 0 || act == 1 || act == 21) {
            if ((int64_t)a[1] > 0) os_write((const char *)cmd_ctx.out, (size_t)a[1]);
            if (act == 1) poweroff(0);
            if (act == 0) return;
        } else if (act == 2) a[1] = (uint64_t)os_user_command(line + a[2], line + a[3]);
        else if (act == 3 || act == 8 || act == 15) {
            if (act == 3) a[1] = (uint64_t)sys_op((void *)(uintptr_t)PAGE, BOOT_RAM_LIMIT - PAGE, &gst, sizeof gst, NULL, 11, 6);
            else if (act == 8) {
                memcpy(frames[a[3]], line + a[4], (size_t)a[5] + 1);
                if (boot_ipc(BUF_ARGS(kc.ring), a[3], a[2], a[5]) != (int64_t)a[3]) os_panic("IPC ring");
                a[1] = (uint64_t)sys_op(frames[a[3]], PAGE, &gst, sizeof gst, NULL, 12, 6);
            } else {
                uint8_t *pay = dma + DMA_PAYLOAD;
                if (a[3] && sys_op(pay, (size_t)a[4], line + a[5], a[6], NULL, 5, 6) != 0) continue;
                int64_t rc = blk ? boot_blk_request(blk, VIRTIO_REG_BYTES, BUF_ARGS(dma), (uintptr_t)dma, cmd_ctx.st[2]) : -1;
                if (rc == -2 || rc == -3) os_blk_disable();
                a[5] = (uint64_t)rc;
                (void)sys_op(pay, (size_t)a[4], &gst, sizeof gst, NULL, 6, 6);
            }
            if ((int64_t)a[1] > 0) os_write((const char *)cmd_ctx.out, (size_t)a[1]);
            return;
        } else if (act == 4) kernel_stack_fault((uintptr_t)a[2]);
        else if (act == 5) a[1] = (uint64_t)boot_mint(BUF_ARGS(kc.caps), BUF_ARGS(kc.objs), a[2]);
        else if (act == 6) {
            a[1] = (uint64_t)phys_alloc_frame(BUF_ARGS(gst.bitmap));
            if ((int64_t)a[1] >= 0 && a[1] < SLOTS) memset(frames[a[1]], 0, PAGE);
        } else if (act == 7) a[1] = (uint64_t)cap_check(BUF_ARGS(kc.caps), BUF_ARGS(kc.objs), a[2], 1);
        else if (act == 10) a[1] = (uint64_t)retire_slot((unsigned)a[2], (int64_t *)&a[3], (int64_t *)&a[4]); else if (act == 12) {
            a[5] = ((uint64_t)(probe_gp - probe_pf)) | ((uint64_t)(probe_ud - probe_pf) << 16) | (a[3] << 32);
            if (sys_op(frames[a[2]], PAGE, probe_pf, (uintptr_t)(probe_end - probe_pf), NULL, 7, 6) != 0)
                os_panic("probe length");
            if (boot_pte_map(BUF_ARGS(user_pt), (uintptr_t)frames[a[2]]) != 0) os_panic("map probe");
            __asm__ volatile("invlpg (%0)" :: "r"((uintptr_t)USER_VA) : "memory");
            enter_probe();
        } else if (act == 18) {
            a[1] = (uint64_t)os_fs_ensure();
            a[2] = alienfs_status_word();
        } else if (act == 19) a[1] = (uint64_t)os_kv_call((unsigned)a[2], &cmd_ctx.req);
        else if (act == 20) cmd_ctx.req.result = alienfs_exec_req((unsigned)a[2], &cmd_ctx.req);
        else if (act == 22) os_panic((const char *)cmd_ctx.out);
        /* boot_blk_init reads MagicValue, Version and DeviceID before any write to a probed window.
         * Custom KVM and QEMU microvm use 512 B strides; Firecracker uses 4 KiB strides. */
        else if (act == 23) {
            a[1] = (uint64_t)boot_blk_init((void *)(uintptr_t)a[2], VIRTIO_REG_BYTES, BUF_ARGS(dma), (uintptr_t)dma);
            if (a[1] == 0) blk = (void *)(uintptr_t)a[2];
        } else if (act == 24) a[1] = boot_blk_capacity(blk, VIRTIO_REG_BYTES);
    }
}

_Noreturn void kernel_main(void) {
    const struct table_ptr idtr = {sizeof(kc.idt) - 1, (uintptr_t)kc.idt};
    char line[256];
    (void)hal_uart_init();
    (void)boot_rdtsc();
    if (!os_bootstrap_flags_ok()) os_panic("bootstrap entry flags");
    memset(&gst, 0, sizeof gst);
    uint64_t a[10] = {boot_magic, boot_info, (uintptr_t)__image_end};
    int64_t brc = sys_op((void *)(uintptr_t)1, BOOT_RAM_LIMIT - 1, &gst, sizeof gst, a, sizeof a, 4);
    if (brc < 0 && brc >= -3) os_panic((const char *)a);
    /* Reset persistent kernel control pages, but not idle frames or the DMA payload. */
    memset(&kc, 0, sizeof kc);
    memset(dma, 0, DMA_PAYLOAD);
    /* Populate TSS64, GDT TSS descriptor, and 256-entry IDT via freestanding Typed Alien-S leaves. */
    uint64_t ta[10] = {(uintptr_t)&kc.tss, (uintptr_t)exception_stack_top, (uintptr_t)pf_ist_top,
                       (uintptr_t)df_ist_top, (uintptr_t)db_ist_top, (uintptr_t)nmi_ist_top,
                       (uintptr_t)mc_ist_top};
    a[0] = (uintptr_t)isr_bad;
    if (sys_op(&kc.tss, sizeof kc.tss, tss_descriptor, sizeof tss_descriptor, ta, sizeof ta, 0) != 0 ||
        sys_op(kc.idt, sizeof kc.idt, (void *)boot_exception_vectors, sizeof boot_exception_vectors, a, sizeof a, 1) != 0)
        os_panic("init traps");
    __asm__ volatile("ltr %0; lidt %1" :: "r"((uint16_t)0x38), "m"(idtr) : "memory");
    os_user_init();
    if (boot_ipc(BUF_ARGS(kc.ring), 0, 0, 0) != 0) os_panic("boot IPC");
    /* Probe VirtIO-MMIO windows, mount AlienFS unless deferred, and share banner batch with prompt. */
    guest_run(line, 200, 0);
    for (;;) {
        guest_run(line, 205, (uint64_t)hal_uart_readline((uint8_t *)line, sizeof line));
        os_print("os> ");
    }
}
