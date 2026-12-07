/* AlienOS multi-domain /dev/kvm hardware-MMU microkernel benchmark (Linux + a C11 compiler only).
 *
 * One KVM VM with the in-kernel irqchip (LAPIC) and two vCPUs pinned to two host cores. The guest is a
 * small microkernel: per-vCPU GDT/IDT/TSS, two isolated Ring-3 domains A and B with private 4-level page
 * tables (distinct CR3, PCID 1 and 2, or no PCID), shared global supervisor kernel pages, SYSCALL/SYSRET
 * entry, real IDT #PF/#GP/#UD handling, xAPIC IPIs between the vCPUs and a virtio-mmio block device
 * emulated by this VMM (KVM_EXIT_MMIO). The Ring-0 stubs (kvm_md_stubs.S) are identical for every arm;
 * the kernel handlers are either Typed Alien-S machine code (kvm_md_kernels.aln) or the bare-metal C
 * -O3 twin (kvm_md_c_kernel.h). The same handlers also run directly on the host in one address space
 * (the software-isolated "sip" arms), and host Linux processes run the analogous workloads
 * (kvm_md_linux.c). Every arm of a workload must produce the same checksum.
 *
 * Usage: kvm_md_bench AOS_ELF AOS_OFFSETS ROUNDS ITERS CPU0 CPU1 [--no-kvm]
 * Output: META/SKIP/SAMPLE lines (parsed by bench/alien_os/run_kvm_md_bench.aln). */
#define _GNU_SOURCE
#include <elf.h>
#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
#include <linux/kvm.h>
#include <pthread.h>
#include <sched.h>
#include <signal.h>
#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <sys/utsname.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

#include "kvm_md.h"
#pragma GCC push_options
#pragma GCC target("general-regs-only")
#include "kvm_md_c_kernel.h"
#pragma GCC pop_options
#include "kvm_md_host.h"

#if defined(__SANITIZE_ADDRESS__) || defined(__SANITIZE_UNDEFINED__)
#define KMD_SANITIZED 1
#elif defined(__has_feature)
#if __has_feature(address_sanitizer) || __has_feature(undefined_behavior_sanitizer)
#define KMD_SANITIZED 1
#endif
#endif
#ifndef KMD_SANITIZED
#define KMD_SANITIZED 0
#endif

/* Static pool frames (bitmap bits 0..7 reserved at boot). */
#define F_CODE0 0
#define F_CODE1 1
#define F_ASTACK 2
#define F_A2STACK 3
#define F_ADATA 4
#define F_SHOOT_A 5
#define F_SHOOT_B 6
#define F_QUIT 7
#define FRAME(f) (G_POOL + (uint64_t)(f) * 4096)
#define VAL_A UINT64_C(0x1111111111111111)
#define VAL_B UINT64_C(0x2222222222222222)
#define TCB_A_ENTRY_RSP (U_STACK + 0x1000)
#define TCB_A2_RSP (U_STACK + 0x3000)

extern const char kmd_kstart0[], kmd_kstart1[], kmd_sc0[], kmd_sc1[], kmd_exc0[], kmd_exc1[];
extern const char kmd_irq40_1[], kmd_irq41_1[], kmd_irq42_1[], kmd_spurious0[], kmd_spurious1[];
extern const char kmd_pollsrv1[], kmd_h_zero[], kmd_h_mmio_floor[];
extern const char kmd_h_ipi_floor[], kmd_h_ipi_floor_ack[], kmd_h_shoot_floor[], kmd_h_shoot_floor_ack[];
extern const char kmd_h_probe_pte[], kmd_h_poll_floor_srv[];
extern const char kmd_h_bad_frame[], kmd_h_bad_respawn[], kmd_h_vio_evil[];
extern int64_t kmd_publish_fault_page(uint8_t *ram, uint8_t *pte, uint64_t pa);
extern int64_t kmd_publish_respawn(uint8_t *ram, uint8_t *pt);
extern const char __start_guest_user[], __stop_guest_user[];
extern const char ku_ipc[], ku_b_entry[], ku_pf[], ku_bp[], ku_crash[], ku_blk[], ku_mmio_floor[], ku_shoot[];
extern const char ku_smp[], ku_spin[], ku_probe_secret[], ku_probe_kernel[], ku_probe_cr3[], ku_probe_caps[];
extern const char ku_probe_tlb[], ku_probe_sse[], ku_probe_x87[];
extern const char ku_probe_pf_zero[], ku_probe_ep_wrap[], ku_probe_smp[], ku_probe_respawn[], ku_probe_vio[];
#define UVA(sym) (U_CODE + (uint64_t)((sym) - __start_guest_user))

/* ---- Kernel implementations: handler addresses ---- */
enum { H_SEND, H_RECV, H_PF, H_UNMAP, H_RESPAWN, H_BLK, H_BLK_INIT, H_SHOOT, H_TLB_ACK, H_SMP_CALL, H_SMP_SERVE,
       H_POLL, H_PROBE_U32, H_COUNT };
static const char *const aos_names[H_COUNT] = {
    "sys_ep_send", "sys_ep_recv", "pf_demand", "sys_unmap", "dom_respawn", "sys_blk",
    "sys_blk_init", "sys_tlb_shootdown", "ipi_tlb_ack", "sys_smp_call", "ipi_smp_serve", "smp_poll_serve",
    "kmd_probe_u32"};
static const void *const c_fns[H_COUNT] = {
    (const void *)c_sys_ep_send, (const void *)c_sys_ep_recv,     (const void *)c_pf_demand,
    (const void *)c_sys_unmap,   (const void *)c_dom_respawn,     (const void *)c_sys_blk,
    (const void *)c_sys_blk_init, (const void *)c_sys_tlb_shootdown, (const void *)c_ipi_tlb_ack,
    (const void *)c_sys_smp_call, (const void *)c_ipi_smp_serve,  (const void *)c_smp_poll_serve,
    (const void *)c_kmd_probe_u32};
enum { I_FLOOR, I_AOS, I_C };
static const char *const impl_names[] = {"floor", "aos", "c"};

typedef int64_t (*hfn)(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t);
typedef struct {
    uint8_t *bytes;
    size_t size;
    uint64_t off[H_COUNT];
} AosImage;
static AosImage aos;

/* Handler address of `impl` for the guest (identity-mapped) or the host (direct call). */
static uint64_t hand(int impl, int h, int guest) {
    if (impl == I_AOS) return (guest ? G_AOS : (uint64_t)(uintptr_t)aos.bytes) + aos.off[h];
    if (impl == I_FLOOR) {
        if (h == H_SEND || h == H_RECV) return (uint64_t)(uintptr_t)kmd_h_zero;
        if (h == H_SMP_CALL) return (uint64_t)(uintptr_t)kmd_h_ipi_floor;
        if (h == H_SMP_SERVE) return (uint64_t)(uintptr_t)kmd_h_ipi_floor_ack;
        if (h == H_SHOOT) return (uint64_t)(uintptr_t)kmd_h_shoot_floor;
        if (h == H_TLB_ACK) return (uint64_t)(uintptr_t)kmd_h_shoot_floor_ack;
        if (h == H_POLL) return (uint64_t)(uintptr_t)kmd_h_poll_floor_srv;
    }
    return (uint64_t)(uintptr_t)c_fns[h];
}

static int64_t hcall(int impl, int h, int64_t a, int64_t b, int64_t c, int64_t d, int64_t e, int64_t f) {
    return ((hfn)(uintptr_t)hand(impl, h, 0))(a, b, c, d, e, f);
}

/* Loads only trusted output of kvm_md_kernels.aln: one R+X PT_LOAD at file offset 0. */
static void load_aos(const char *elf, const char *offsets) {
    int fd = open(elf, O_RDONLY | O_CLOEXEC);
    struct stat st;
    if (fd < 0 || fstat(fd, &st) || st.st_size < (off_t)sizeof(Elf64_Ehdr)) die("open Alien-S image");
    Elf64_Ehdr eh;
    Elf64_Phdr ph;
    if (pread(fd, &eh, sizeof eh, 0) != (ssize_t)sizeof eh || memcmp(eh.e_ident, ELFMAG, SELFMAG) ||
        eh.e_ident[EI_CLASS] != ELFCLASS64 || eh.e_machine != EM_X86_64 || eh.e_phnum == 0 ||
        eh.e_phentsize != sizeof(Elf64_Phdr) || eh.e_phoff != sizeof eh ||
        pread(fd, &ph, sizeof ph, (off_t)eh.e_phoff) != (ssize_t)sizeof ph || ph.p_type != PT_LOAD ||
        ph.p_offset != 0 || ph.p_filesz == 0 || ph.p_filesz > (uint64_t)st.st_size ||
        ph.p_filesz > G_AOS_HI - G_AOS) {
        fprintf(stderr, "kvm_md_bench: bad Alien-S image %s\n", elf);
        exit(1);
    }
    aos.size = ph.p_filesz;
    aos.bytes = mmap(NULL, aos.size, PROT_READ | PROT_EXEC, MAP_PRIVATE, fd, 0);
    close(fd);
    if (aos.bytes == MAP_FAILED) die("mmap Alien-S image");
    FILE *f = fopen(offsets, "r");
    if (!f) die("open offsets");
    char name[128];
    unsigned long long off;
    int found = 0;
    while (fscanf(f, "%127s %llu", name, &off) == 2)
        for (int h = 0; h < H_COUNT; ++h)
            if (!strcmp(name, aos_names[h])) {
                if (off >= aos.size) {
                    fprintf(stderr, "kvm_md_bench: offset of %s out of range\n", name);
                    exit(1);
                }
                aos.off[h] = off;
                found |= 1 << h;
            }
    fclose(f);
    if (found != (1 << H_COUNT) - 1) {
        fprintf(stderr, "kvm_md_bench: offsets file lacks kernel handlers\n");
        exit(1);
    }
}

/* ---- Kernel state shared by the guest and the single-address-space (sip) arms ---- */
static void p64(uint8_t *m, uint64_t off, uint64_t v) { memcpy(m + off, &v, 8); }
static void p32(uint8_t *m, uint64_t off, uint32_t v) { memcpy(m + off, &v, 4); }
static void p16(uint8_t *m, uint64_t off, uint16_t v) { memcpy(m + off, &v, 2); }
static uint64_t g64(const uint8_t *m, uint64_t off) {
    uint64_t v;
    memcpy(&v, m + off, 8);
    return v;
}

static void cap_put(uint8_t *m, uint64_t caps, int slot, uint64_t obj, uint64_t epoch, uint32_t rights) {
    uint64_t o = caps + 32 * (uint64_t)slot;
    p64(m, o, obj);
    p64(m, o + 8, epoch);
    p32(m, o + 16, rights);
    p32(m, o + 20, 1);
    p16(m, o + 24, 1);
    p16(m, o + 26, 1);
}

static void ep_init(uint8_t *m, uint64_t ep, uint64_t epoch, uint32_t obj, uint32_t recv_dom) {
    p32(m, ep + 8, 7); /* 8-slot IpcRing */
    p64(m, ep + 208, epoch);
    p32(m, ep + 216, obj);
    p32(m, ep + 220, recv_dom);
}

/* Domain paging: PML4[0] -> PDPT; PDPT[0] = shared kernel PD, [1] = user PD, [3] = shared MMIO PD. */
static void dom_paging(uint8_t *m, uint64_t d) {
    memset(m + d, 0, 0x4000);
    p64(m, d, (d + 0x1000) | 7);
    p64(m, d + 0x1000, G_KPD | 3);
    p64(m, d + 0x1000 + 8, (d + 0x2000) | 7);
    p64(m, d + 0x1000 + 24, G_HIPD | 3);
    p64(m, d + 0x2000, (d + 0x3000) | 7);
}

#define PT_A (G_DOM_A + 0x3000)
#define PT_B (G_DOM_B + 0x3000)
#define UPTE(f) (FRAME(f) | 0x67 | PTE_NX)
#define CODE_PTE(f) (FRAME(f) | 0x25)
static uint64_t pt_slot(uint64_t va) { return ((va >> 12) & 511) * 8; }

/* Builds the boot kernel state; domain B is built by running the implementation's respawn handler on
 * the host, so its initial page table, frames and capability come from the arm's own kernel. */
static void ks_init(uint8_t *m, int impl) {
    memset(m + G_KSTATE, 0, KS_SIZE);
    memset(m + G_DOM_B + 0x4000, 0, 0x1000);
    uint64_t ks = G_KSTATE;
    m[ks + KS_BM] = 0xff;
    cap_put(m, ks + KS_CAPS_A, 0, 1, 5, CAP_SEND);
    cap_put(m, ks + KS_CAPS_A, 1, 1, 5, CAP_RECV);
    cap_put(m, ks + KS_CAPS_A, 2, 1, 4, CAP_SEND); /* stale epoch */
    ep_init(m, ks + KS_EP_AB, 5, 1, 2);
    ep_init(m, ks + KS_EP_BA, 6, 2, 1); /* first domain build advances it to 7 */
    p64(m, ks + KS_MBOX + 8, UPTE(F_SHOOT_A));
    p64(m, ks + KS_MBOX + 16, UPTE(F_SHOOT_B));
    p64(m, ks + KS_MBOX + 24, 200000000);
    p64(m, ks + KS_MBOX + 32, 0x4000 | IPI_TLB);
    dom_paging(m, G_DOM_A);
    p64(m, PT_A + 0, CODE_PTE(F_CODE0));
    p64(m, PT_A + 8, CODE_PTE(F_CODE1));
    p64(m, PT_A + pt_slot(U_STACK), UPTE(F_ASTACK));
    p64(m, PT_A + pt_slot(U_STACK + 0x2000), UPTE(F_A2STACK));
    p64(m, PT_A + pt_slot(U_DATA), UPTE(F_ADATA));
    p64(m, PT_A + pt_slot(U_SHOOT), UPTE(F_SHOOT_A));
    p64(m, PT_A + pt_slot(U_QUIT), FRAME(F_QUIT) | 0x25 | PTE_NX);
    dom_paging(m, G_DOM_B);
    uint64_t meta = G_META_B;
    p64(m, meta + 8, CODE_PTE(F_CODE0));
    p64(m, meta + 16, CODE_PTE(F_CODE1));
    int64_t g = hcall(impl == I_FLOOR ? I_C : impl, H_RESPAWN, (int64_t)(uintptr_t)(m + ks + KS_CAPS_B), LEN_B_RESP_CTX,
                      (int64_t)(uintptr_t)(m + ks + KS_BM), LEN_BM, (int64_t)(uintptr_t)(m + PT_B), 8192);
    if (g != 1) {
        fprintf(stderr, "kvm_md_bench: initial domain B build failed (%" PRId64 ")\n", g);
        exit(1);
    }
    if (kmd_publish_respawn(m, m + PT_B)) {
        fprintf(stderr, "kvm_md_bench: initial domain B publication refused\n");
        exit(1);
    }
}

/* FNV-1a over the kernel objects, both domains' page tables and B's image record (and the virtqueue). */
static uint64_t fold_state(uint64_t sum, const uint8_t *m, int with_vq) {
    static const uint64_t span[][2] = {
        {G_KSTATE, KS_SIZE}, {PT_A, 0x1000}, {PT_B, 0x2000}, {G_VQ, LEN_VQ}};
    uint64_t h = sum ^ UINT64_C(14695981039346656037);
    for (int s = 0; s < 3 + with_vq; ++s)
        for (uint64_t i = 0; i < span[s][1]; ++i) h = (h ^ m[span[s][0] + i]) * UINT64_C(1099511628211);
    return h;
}

/* ---- /dev/kvm VM ---- */
typedef struct {
    int kvm, vm, vcpu[2];
    uint8_t *mem;
    struct kvm_run *run[2];
    size_t run_size;
    uint64_t tsc_khz;
    int pcid, invpcid, smep;
} VM;
static VM vmg = {-1, -1, {-1, -1}, NULL, {NULL, NULL}, 0, 0, 0, 0, 0};
static const char *kvm_skip_reason;

static void guest_close(VM *g) {
    for (int c = 0; c < 2; ++c) {
        if (g->run[c] && g->run[c] != MAP_FAILED) munmap(g->run[c], g->run_size);
        if (g->vcpu[c] >= 0) close(g->vcpu[c]);
        g->run[c] = NULL;
        g->vcpu[c] = -1;
    }
    if (g->vm >= 0) close(g->vm), g->vm = -1;
    if (g->mem && g->mem != MAP_FAILED) munmap(g->mem, G_MEM_SIZE), g->mem = NULL;
    if (g->kvm >= 0) close(g->kvm), g->kvm = -1;
    g->run_size = 0;
}

static struct kvm_cpuid2 *get_supported_cpuid(int kvm_fd) {
    for (uint32_t n = 128; n <= 4096; n *= 2) {
        struct kvm_cpuid2 *cpuid = calloc(1, sizeof *cpuid + n * sizeof(struct kvm_cpuid_entry2));
        if (!cpuid) die("calloc");
        cpuid->nent = n;
        if (ioctl(kvm_fd, KVM_GET_SUPPORTED_CPUID, cpuid) == 0) return cpuid;
        if (errno != E2BIG) die("KVM_GET_SUPPORTED_CPUID");
        free(cpuid);
    }
    fprintf(stderr, "kvm_md_bench: KVM_GET_SUPPORTED_CPUID exceeds 4096 entries\n");
    exit(1);
}

static void set_gate(uint8_t *idt, int v, uint64_t h) {
    uint64_t lo = (h & 0xffff) | (UINT64_C(0x08) << 16) | (UINT64_C(0x8e) << 40) | (((h >> 16) & 0xffff) << 48);
    p64(idt, 16 * (uint64_t)v, lo);
    p64(idt, 16 * (uint64_t)v + 8, h >> 32);
}

/* Static boot structures: kernel identity PD (global supervisor 2 MiB pages), the UC MMIO PD, per-vCPU
 * GDT + TSS + IDT, and the boot address space. */
static void guest_static(uint8_t *m) {
    for (uint64_t i = 0; i < G_MEM_SIZE >> 21; ++i) p64(m, G_KPD + 8 * i, (i << 21) | 0x183);
    p64(m, G_HIPD + 8 * ((G_VIRTIO >> 21) & 511), G_VIRTIO | 0x19b);
    p64(m, G_HIPD + 8 * ((G_LAPIC >> 21) & 511), G_LAPIC | 0x19b);
    p64(m, G_PML4_BOOT, G_PDPT_BOOT | 3);
    p64(m, G_PDPT_BOOT, G_KPD | 3);
    p64(m, G_PDPT_BOOT + 24, G_HIPD | 3);
    for (int c = 0; c < 2; ++c) {
        uint64_t gdt = c ? G_GDT1 : G_GDT0, tss = c ? G_TSS1 : G_TSS0, lim = 103;
        p64(m, gdt + 8, UINT64_C(0x00af9b000000ffff));  /* 0x08 kernel code64 */
        p64(m, gdt + 16, UINT64_C(0x00cf93000000ffff)); /* 0x10 kernel data */
        p64(m, gdt + 24, UINT64_C(0x00cffb000000ffff)); /* 0x18 user code32 (SYSRET base) */
        p64(m, gdt + 32, UINT64_C(0x00cff3000000ffff)); /* 0x20 user data */
        p64(m, gdt + 40, UINT64_C(0x00affb000000ffff)); /* 0x28 user code64 */
        p64(m, gdt + 48, (lim & 0xffff) | ((tss & 0xffffff) << 16) | (UINT64_C(0x89) << 40) |
                             (((tss >> 24) & 0xff) << 56));
        p64(m, gdt + 56, tss >> 32);
        p64(m, tss + 4, c ? G_KSTACK1 : G_KSTACK0);
        p16(m, tss + 102, 104);
        uint8_t *idt = m + (c ? G_IDT1 : G_IDT0);
        uint64_t exc = (uint64_t)(uintptr_t)(c ? kmd_exc1 : kmd_exc0);
        uint64_t spur = (uint64_t)(uintptr_t)(c ? kmd_spurious1 : kmd_spurious0);
        for (int v = 0; v < 256; ++v) set_gate(idt, v, v < 32 ? exc + 16 * (uint64_t)v : spur);
        idt[16 * 3 + 5] = 0xee; /* #BP: DPL 3 so Ring-3 int3 reaches the handler (the exception floor) */
        if (c) {
            set_gate(idt, IPI_TLB, (uint64_t)(uintptr_t)kmd_irq40_1);
            set_gate(idt, IPI_SMP, (uint64_t)(uintptr_t)kmd_irq41_1);
            set_gate(idt, IPI_TLB_NOINV, (uint64_t)(uintptr_t)kmd_irq42_1);
        }
    }
}

extern const Elf64_Ehdr __ehdr_start;
static int guest_image(uint8_t *m) {
    const Elf64_Ehdr *eh = &__ehdr_start;
    const Elf64_Phdr *ph = (const Elf64_Phdr *)((const char *)eh + eh->e_phoff);
    for (int i = 0; i < eh->e_phnum; ++i) {
        if (ph[i].p_type != PT_LOAD) continue;
        if (ph[i].p_vaddr < G_IMG_LO || ph[i].p_vaddr + ph[i].p_memsz > G_IMG_HI) return -1;
        memcpy(m + ph[i].p_vaddr, (const void *)(uintptr_t)ph[i].p_vaddr, ph[i].p_memsz);
    }
    return 0;
}

static void set_seg(struct kvm_segment *s, uint16_t sel, uint8_t type, uint8_t l) {
    memset(s, 0, sizeof *s);
    s->limit = 0xffffffff;
    s->selector = sel;
    s->type = type;
    s->present = 1;
    s->s = 1;
    s->l = l;
    s->db = !l;
    s->g = 1;
}

static int set_msr(int vcpu, uint32_t idx, uint64_t val) {
    struct { struct kvm_msrs h; struct kvm_msr_entry e; } msrs;
    memset(&msrs, 0, sizeof msrs);
    msrs.h.nmsrs = 1;
    msrs.e.index = idx;
    msrs.e.data = val;
    return ioctl(vcpu, KVM_SET_MSRS, &msrs) == 1 ? 0 : -1;
}

/* Long-mode Ring-0 register state of vCPU c; `pcid` selects CR4.PCIDE. */
static void vcpu_sregs(VM *g, int c, int pcid) {
    struct kvm_sregs sr;
    if (ioctl(g->vcpu[c], KVM_GET_SREGS, &sr)) die("KVM_GET_SREGS");
    set_seg(&sr.cs, 0x08, 11, 1);
    set_seg(&sr.ds, 0x10, 3, 0);
    sr.es = sr.fs = sr.gs = sr.ss = sr.ds;
    memset(&sr.tr, 0, sizeof sr.tr);
    sr.tr.base = c ? G_TSS1 : G_TSS0;
    sr.tr.limit = 103;
    sr.tr.selector = 0x30;
    sr.tr.type = 11;
    sr.tr.present = 1;
    sr.gdt.base = c ? G_GDT1 : G_GDT0;
    sr.gdt.limit = 8 * 8 - 1;
    sr.idt.base = c ? G_IDT1 : G_IDT0;
    sr.idt.limit = 256 * 16 - 1;
    sr.cr3 = G_PML4_BOOT;
    /* PAE, PGE, OSFXSR, OSXMMEXCPT, OSXSAVE (+ PCIDE, SMEP when available). */
    sr.cr4 = (1u << 5) | (1u << 7) | (1u << 9) | (1u << 10) | (1u << 18) | (pcid ? 1u << 17 : 0) |
             (g->smep ? 1u << 20 : 0);
    sr.cr0 = 0x8005003b; /* PG, AM, WP, NE, ET, TS, MP, PE: TS makes any SIMD use trap (#NM), so no vector state crosses domains */
    sr.efer = (1u << 0) | (1u << 8) | (1u << 10) | (1u << 11); /* SCE, LME, LMA, NXE */
    if (ioctl(g->vcpu[c], KVM_SET_SREGS, &sr)) die("KVM_SET_SREGS");
}

static int vcpu_setup(VM *g, int c, struct kvm_cpuid2 *cpuid, uint64_t xcr0) {
    g->vcpu[c] = ioctl(g->vm, KVM_CREATE_VCPU, c);
    if (g->vcpu[c] < 0) return kvm_skip_reason = "KVM_CREATE_VCPU failed (need 2 vCPUs)", -1;
    int msz = ioctl(g->kvm, KVM_GET_VCPU_MMAP_SIZE, 0);
    if (msz <= 0 || (size_t)msz < sizeof(*g->run[c])) die("KVM_GET_VCPU_MMAP_SIZE");
    g->run_size = (size_t)msz;
    g->run[c] = mmap(NULL, g->run_size, PROT_READ | PROT_WRITE, MAP_SHARED, g->vcpu[c], 0);
    if (g->run[c] == MAP_FAILED) die("mmap kvm_run");
    if (ioctl(g->vcpu[c], KVM_SET_CPUID2, cpuid)) die("KVM_SET_CPUID2");
    vcpu_sregs(g, c, 0);
    struct kvm_xcrs xcrs;
    memset(&xcrs, 0, sizeof xcrs);
    xcrs.nr_xcrs = 1;
    xcrs.xcrs[0].value = xcr0;
    if (ioctl(g->vcpu[c], KVM_SET_XCRS, &xcrs)) die("KVM_SET_XCRS");
    /* STAR: SYSRET selector base 0x1b (RPL 3: AMD copies the RPL into SS/CS as stored, like Linux). */
    if (set_msr(g->vcpu[c], 0xc0000081, (UINT64_C(0x1b) << 48) | (UINT64_C(0x08) << 32)) ||
        set_msr(g->vcpu[c], 0xc0000082, (uint64_t)(uintptr_t)(c ? kmd_sc1 : kmd_sc0)) ||
        set_msr(g->vcpu[c], 0xc0000083, 0) || set_msr(g->vcpu[c], 0xc0000084, 0x47700))
        die("KVM_SET_MSRS");
    /* xAPIC: software enable (SVR = 0x1ff); vCPU 0 latches vCPU 1 (APIC ID 1) as the ICR destination. */
    struct kvm_lapic_state la;
    if (ioctl(g->vcpu[c], KVM_GET_LAPIC, &la)) die("KVM_GET_LAPIC");
    uint32_t svr = 0x1ff, icr2 = c ? 0 : 1u << 24;
    memcpy(la.regs + 0xf0, &svr, 4);
    memcpy(la.regs + 0x310, &icr2, 4);
    if (ioctl(g->vcpu[c], KVM_SET_LAPIC, &la)) die("KVM_SET_LAPIC");
    if (c) {
        struct kvm_mp_state mp = {KVM_MP_STATE_RUNNABLE};
        if (ioctl(g->vcpu[c], KVM_SET_MP_STATE, &mp)) die("KVM_SET_MP_STATE");
    }
    return 0;
}

static int guest_open(VM *g) {
    memset(g, 0, sizeof *g);
    g->kvm = g->vm = g->vcpu[0] = g->vcpu[1] = -1;
    if (KMD_SANITIZED) return kvm_skip_reason = "sanitizer build (Ring-0 code cannot call the sanitizer runtime)", -1;
    if ((uintptr_t)kmd_kstart0 < G_IMG_LO || (uintptr_t)kmd_kstart0 >= G_IMG_HI)
        return kvm_skip_reason = "executable not linked -no-pie at 0x400000", -1;
    if (__stop_guest_user - __start_guest_user > 8192) return kvm_skip_reason = "user code exceeds 2 pages", -1;
    g->kvm = open("/dev/kvm", O_RDWR | O_CLOEXEC);
    if (g->kvm < 0) return kvm_skip_reason = "/dev/kvm not available", -1;
    if (ioctl(g->kvm, KVM_GET_API_VERSION, 0) != 12) {
        kvm_skip_reason = "KVM API version != 12";
        goto skip;
    }
    if (ioctl(g->kvm, KVM_CHECK_EXTENSION, KVM_CAP_IRQCHIP) <= 0) {
        kvm_skip_reason = "KVM_CAP_IRQCHIP unavailable";
        goto skip;
    }
    g->vm = ioctl(g->kvm, KVM_CREATE_VM, 0);
    if (g->vm < 0) {
        kvm_skip_reason = "KVM_CREATE_VM failed";
        goto skip;
    }
    g->mem = mmap(NULL, G_MEM_SIZE, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS | MAP_POPULATE, -1, 0);
    if (g->mem == MAP_FAILED) die("mmap guest memory");
    struct kvm_userspace_memory_region region = {0, 0, 0, G_MEM_SIZE, (uint64_t)(uintptr_t)g->mem};
    if (ioctl(g->vm, KVM_SET_USER_MEMORY_REGION, &region)) die("KVM_SET_USER_MEMORY_REGION");
    if (ioctl(g->vm, KVM_CREATE_IRQCHIP, 0)) {
        kvm_skip_reason = "KVM_CREATE_IRQCHIP failed";
        goto skip;
    }
    if (guest_image(g->mem)) {
        kvm_skip_reason = "executable segments outside the guest image window";
        goto skip;
    }
    memcpy(g->mem + G_AOS, aos.bytes, aos.size);
    guest_static(g->mem);
    struct kvm_cpuid2 *cpuid = get_supported_cpuid(g->kvm);
    uint64_t xcr0 = 3;
    int strip_pcid = getenv("KMD_NO_PCID") && *getenv("KMD_NO_PCID") == '1'; /* test aid: a CPU without PCID */
    for (uint32_t i = 0; i < cpuid->nent; ++i) {
        struct kvm_cpuid_entry2 *e = &cpuid->entries[i];
        if (strip_pcid && e->function == 1) e->ecx &= ~(1u << 17);
        if (strip_pcid && e->function == 7 && e->index == 0) e->ebx &= ~(1u << 10);
        if (e->function == 0xd && e->index == 0) xcr0 |= e->eax & 0xe7;
        if (e->function == 1) g->pcid = (e->ecx >> 17) & 1;
        if (e->function == 7 && e->index == 0) g->invpcid = (e->ebx >> 10) & 1, g->smep = (e->ebx >> 7) & 1;
    }
    for (int c = 0; c < 2; ++c)
        if (vcpu_setup(g, c, cpuid, xcr0)) {
            free(cpuid);
            goto skip;
        }
    free(cpuid);
    long khz = ioctl(g->vcpu[0], KVM_GET_TSC_KHZ, 0);
    g->tsc_khz = khz > 0 ? (uint64_t)khz : 0;
    return 0;
skip:
    guest_close(g);
    return -1;
}

#include "kvm_md_virtio.h"

/* ---- Guest runs ---- */
typedef struct { struct kvm_regs r; uint64_t exc[8]; int ok; } Exit;

/* Runs vCPU c until it reports through the exit port, serving virtio MMIO exits on the way. */
static void vcpu_go(int c, Exit *x) {
    VM *g = &vmg;
    for (;;) {
        if (ioctl(g->vcpu[c], KVM_RUN, 0) < 0) {
            if (errno == EINTR || errno == EAGAIN) continue;
            die("KVM_RUN");
        }
        struct kvm_run *run = g->run[c];
        if (run->exit_reason == KVM_EXIT_MMIO) {
            /* Only vCPU 0 owns the benchmark device; the model is intentionally synchronous. */
            if (c != 0 || run->mmio.phys_addr - G_VIRTIO >= LEN_VIRTIO) {
                fprintf(stderr, "kvm_md_bench: unexpected MMIO on vCPU %d at %#llx\n", c,
                        (unsigned long long)run->mmio.phys_addr);
                exit(1);
            }
            vio_mmio(run);
            continue;
        }
        if (run->exit_reason == KVM_EXIT_IO && run->io.port == EXIT_PORT) break;
        if (ioctl(g->vcpu[c], KVM_GET_REGS, &x->r)) die("KVM_GET_REGS");
        fprintf(stderr, "kvm_md_bench: vCPU %d unexpected exit %u at rip %#llx\n", c, run->exit_reason,
                (unsigned long long)x->r.rip);
        exit(1);
    }
    if (ioctl(g->vcpu[c], KVM_GET_REGS, &x->r)) die("KVM_GET_REGS");
    memcpy(x->exc, g->mem + (c ? G_PCPU1 : G_PCPU0) + PC_EXC, sizeof x->exc);
    x->ok = 1;
}

static void vcpu_start(int c, uint64_t rip, uint64_t rdi, uint64_t rsi) {
    struct kvm_regs r;
    memset(&r, 0, sizeof r);
    r.rip = rip;
    r.rflags = 2;
    r.rdi = rdi;
    r.rsi = rsi;
    if (ioctl(vmg.vcpu[c], KVM_SET_REGS, &r)) die("KVM_SET_REGS");
}

/* vCPU 1 runs in its own pinned host thread; thread 0 hands it one run at a time. */
static struct {
    pthread_mutex_t mu;
    pthread_cond_t cv;
    int cpu, pending, done, quit;
    uint64_t rip, rdi;
    Exit x;
} t1 = {PTHREAD_MUTEX_INITIALIZER, PTHREAD_COND_INITIALIZER, 0, 0, 0, 0, 0, 0, {{0}, {0}, 0}};

static void *vcpu1_main(void *arg) {
    (void)arg;
    pin_self(t1.cpu);
    for (;;) {
        pthread_mutex_lock(&t1.mu);
        while (!t1.pending && !t1.quit) pthread_cond_wait(&t1.cv, &t1.mu);
        if (t1.quit) {
            pthread_mutex_unlock(&t1.mu);
            break;
        }
        t1.pending = 0;
        uint64_t rip = t1.rip, rdi = t1.rdi;
        pthread_mutex_unlock(&t1.mu);
        Exit x;
        memset(&x, 0, sizeof x);
        vcpu_start(1, rip, rdi, 0);
        vcpu_go(1, &x);
        pthread_mutex_lock(&t1.mu);
        t1.x = x;
        t1.done = 1;
        pthread_cond_broadcast(&t1.cv);
        pthread_mutex_unlock(&t1.mu);
    }
    return NULL;
}

static void t1_stop(void) {
    pthread_mutex_lock(&t1.mu);
    t1.quit = 1;
    pthread_cond_broadcast(&t1.cv);
    pthread_mutex_unlock(&t1.mu);
}

static void t1_launch(uint64_t rip, uint64_t rdi) {
    pthread_mutex_lock(&t1.mu);
    t1.rip = rip, t1.rdi = rdi, t1.done = 0, t1.pending = 1;
    pthread_cond_broadcast(&t1.cv);
    pthread_mutex_unlock(&t1.mu);
}

static Exit t1_wait(void) {
    pthread_mutex_lock(&t1.mu);
    while (!t1.done) pthread_cond_wait(&t1.cv, &t1.mu);
    Exit x = t1.x;
    pthread_mutex_unlock(&t1.mu);
    return x;
}

static void desc_put(uint8_t *m, uint64_t at, uint64_t fn, uint64_t kind, const uint64_t w[6]) {
    p64(m, at + D_FN, fn);
    p64(m, at + D_KIND, kind);
    for (int i = 0; i < 6; ++i) p64(m, at + D_W0 + 8 * (uint64_t)i, w ? w[i] : 0);
}

enum { W_IPC, W_PF, W_RESPAWN, W_BLK_ISR, W_BLK_POLL, W_SHOOT, W_SMP_IPI, W_SMP_POLL, W_COUNT };
static const char *const wl_names[W_COUNT] = {"cr3_pcid_ipc",   "pf_demand_page",      "fault_respawn",
                                              "virtio_mmio_io", "virtio_mmio_io_poll", "smp_tlb_shootdown",
                                              "smp_ipc",        "smp_ipc_poll"};
static const int wl_ops[W_COUNT] = {2, 2, 1, 2, 2, 1, 1, 1};
#define XD(i) (G_XDESC + 64 * (uint64_t)(i))

/* Untimed VMM-initialized fixtures for the legacy traps and the hardening invariants. */
enum { P_NONE, P_SLICE, P_U32, P_MMIO, P_NOINV, P_PF_ZERO, P_RESP_HIGH, P_OOM1, P_OOM2, P_EP_WRAP, P_SMP_WRAP,
       P_SMP_FULL, P_BAD_FRAME, P_BAD_ALIGN, P_BAD_RESPAWN, P_VIO };

typedef struct {
    int w, impl, pcid, probe;
    uint64_t entry; /* Ring-3 entry of domain A (0 = the workload default) */
} Run;

/* Seed only untimed probes, before either vCPU can run. */
static void seed_hardening_probe(uint8_t *m, int probe) {
    uint64_t bm = G_KSTATE + KS_BM, ch = G_KSTATE + KS_CHAN;
    switch (probe) {
    case P_PF_ZERO:
        memset(m + FRAME(11), 0xa5, 8192);
        break;
    case P_RESP_HIGH:
        p64(m, PT_B + 4088, UPTE(11) | PTE_OWN);
        m[bm + 1] |= 8; /* extra owned page outside the old 64-entry scan */
        break;
    case P_OOM1:
    case P_OOM2:
        memset(m + bm, 0xff, LEN_BM);
        /* Pinned frames stay unavailable when B tears down its mappings. Leave one or two reclaimable. */
        p64(m, PT_B + pt_slot(U_SECRET), UPTE(10));
        if (probe == P_OOM1) p64(m, PT_B + pt_slot(U_DATA), UPTE(9));
        break;
    case P_EP_WRAP:
        p64(m, G_KSTATE + KS_EP_AB, UINT64_MAX);
        p64(m, G_KSTATE + KS_EP_BA, UINT64_MAX);
        break;
    case P_SMP_WRAP:
        for (uint64_t ring = ch; ring <= ch + 512; ring += 512) {
            p64(m, ring + 120, UINT64_MAX - 7); /* previous sequence of slot 7 */
            p64(m, ring + 256, UINT64_MAX);
            p64(m, ring + 320, UINT64_MAX);
            p64(m, ring + 328, UINT64_MAX);
        }
        break;
    case P_BAD_ALIGN:
    case P_BAD_RESPAWN:
        memset(m + FRAME(11), 0xa5, 8192);
        break;
    case P_SMP_FULL:
        /* Full reply bookkeeping, with no ready reply tag: the main CPU must time out. */
        p64(m, ch + 512 + 320, 8);
        break;
    default: break;
    }
}

/* Per-run guest state: kernel objects, frames, descriptors, TCBs and per-CPU blocks. */
static void guest_prepare(const Run *rn) {
    uint8_t *m = vmg.mem;
    int impl = rn->impl;
    ks_init(m, impl);
    size_t ulen = (size_t)(__stop_guest_user - __start_guest_user);
    memset(m + FRAME(F_CODE0), 0, 8192);
    memcpy(m + FRAME(F_CODE0), __start_guest_user, ulen);
    for (int f = F_ASTACK; f <= F_QUIT; ++f) memset(m + FRAME(f), 0, 4096);
    p64(m, FRAME(F_SHOOT_A), VAL_A);
    p64(m, FRAME(F_SHOOT_B), VAL_B);
    seed_hardening_probe(m, rn->probe);
    if (rn->probe == P_NOINV) p64(m, G_KSTATE + KS_MBOX + 32, 0x4000 | IPI_TLB_NOINV);
    uint64_t ks = G_KSTATE;
    uint64_t send_a[6] = {0, 0, ks + KS_CAPS_A, LEN_CAPS, ks + KS_EP_AB, LEN_EP};
    uint64_t send_b[6] = {0, 0, ks + KS_CAPS_B, LEN_CAPS, ks + KS_EP_BA, LEN_EP};
    uint64_t mm[6] = {0, 0, ks + KS_BM, LEN_BM, PT_A, 4096};
    uint64_t blk[6] = {0, 0, G_VIRTIO + (rn->probe == P_MMIO ? 2 : 0), LEN_VIRTIO, G_VQ, LEN_VQ};
    uint64_t shoot[6] = {PT_A + pt_slot(U_SHOOT), 8, ks + KS_MBOX, LEN_MBOX, G_LAPIC, 4096};
    uint64_t smp[6] = {0, 0, ks + KS_CHAN, LEN_CHAN, G_LAPIC, 4096};
    uint64_t recv_a[6] = {0, 0, ks + KS_EP_BA, LEN_EP, 0, 0}, recv_b[6] = {0, 0, ks + KS_EP_AB, LEN_EP, 0, 0};
    uint64_t resp[6] = {ks + KS_CAPS_B, LEN_B_RESP_CTX, ks + KS_BM, LEN_BM, PT_B, 8192};
    uint64_t ack[6] = {U_SHOOT, 8, ks + KS_MBOX, LEN_MBOX, G_LAPIC, 4096};
    uint64_t poll[6] = {0, 0, ks + KS_CHAN, LEN_CHAN, FRAME(F_QUIT), 8};
    if (rn->probe == P_SLICE) send_a[5] = 100;
    for (int k = 0; k < 3; ++k)
        for (int s = 0; s < NSYS; ++s)
            desc_put(m, (k == 0 ? G_KTAB_A : k == 1 ? G_KTAB_B : G_KTAB_A2) + 64 * (uint64_t)s,
                     (uint64_t)(uintptr_t)kmd_h_zero, K_RET | KIND_USER, NULL);
    uint64_t U = KIND_USER;
    desc_put(m, G_KTAB_A + 64 * SYS_SEND, hand(impl, H_SEND, 1), K_SWITCH | U, send_a);
    if (rn->probe == P_U32) {
        uint64_t narrow[6] = {UINT64_MAX, 0, ks + KS_EP_AB, LEN_EP, 0, 0};
        desc_put(m, G_KTAB_A + 64 * SYS_SEND, hand(impl, H_PROBE_U32, 1), K_RET, narrow);
    }
    desc_put(m, G_KTAB_A + 64 * SYS_UNMAP, hand(impl, H_UNMAP, 1), K_INVLPG_ARG | U, mm);
    desc_put(m, G_KTAB_A + 64 * SYS_BLK, hand(impl, H_BLK, 1), K_RET | U, blk);
    desc_put(m, G_KTAB_A + 64 * SYS_BLK_INIT, hand(impl, H_BLK_INIT, 1), K_RET | U, blk);
    desc_put(m, G_KTAB_A + 64 * SYS_SHOOT, hand(impl, H_SHOOT, 1), K_INVLPG_FIX, shoot);
    desc_put(m, G_KTAB_A + 64 * SYS_SMP_CALL, hand(impl, H_SMP_CALL, 1), (impl == I_FLOOR ? K_RET : K_SMP_REPLY) | U, smp);
    desc_put(m, G_KTAB_A + 64 * SYS_MMIO_FLOOR, (uint64_t)(uintptr_t)kmd_h_mmio_floor, K_RET | U, NULL);
    uint64_t probe[6] = {0, 0, PT_A + pt_slot(U_SHOOT), 8, UPTE(F_SHOOT_B), 0};
    desc_put(m, G_KTAB_A + 64 * SYS_PROBE_PTE, (uint64_t)(uintptr_t)kmd_h_probe_pte, K_RET | U, probe);
    desc_put(m, G_KTAB_A + 64 * SYS_PROBE_INV, (uint64_t)(uintptr_t)kmd_h_zero, K_INVLPG_FIX | U, NULL);
    uint64_t probea[6] = {0, 0, PT_A + pt_slot(U_SHOOT), 8, UPTE(F_SHOOT_A), 0};
    desc_put(m, G_KTAB_A + 64 * SYS_PROBE_PTE_A, (uint64_t)(uintptr_t)kmd_h_probe_pte, K_RET | U, probea);
    desc_put(m, G_KTAB_B + 64 * SYS_SEND, hand(impl, H_SEND, 1), K_SWITCH | U, send_b);
    desc_put(m, XD(0), hand(impl, H_RECV, 1), K_RET, recv_a);
    desc_put(m, XD(1), hand(impl, H_RECV, 1), K_RET, recv_b);
    if (impl == I_FLOOR && rn->w == W_PF) desc_put(m, XD(2), 0, K_BP_SKIP, NULL);
    else desc_put(m, XD(2), hand(impl, H_PF, 1), K_PF | U, mm);
    desc_put(m, XD(3), hand(impl, H_RESPAWN, 1), K_RESPAWN, resp);
    if (rn->probe == P_BAD_FRAME || rn->probe == P_BAD_ALIGN) {
        uint64_t bad[6] = {0, 0, ks + KS_BM, LEN_BM, PT_A, rn->probe == P_BAD_FRAME ? G_KSTATE : FRAME(11) + 8};
        desc_put(m, XD(2), (uint64_t)(uintptr_t)kmd_h_bad_frame, K_PF | U, bad);
    }
    if (rn->probe == P_BAD_RESPAWN) desc_put(m, XD(3), (uint64_t)(uintptr_t)kmd_h_bad_respawn, K_RESPAWN, resp);
    if (rn->probe == P_VIO) desc_put(m, G_KTAB_A + 64 * SYS_PROBE_VIO, (uint64_t)(uintptr_t)kmd_h_vio_evil, K_RET | U, blk);
    desc_put(m, XD(4), hand(impl, H_TLB_ACK, 1), K_RET, ack);
    desc_put(m, XD(5), hand(impl, H_SMP_SERVE, 1), K_RET, smp);
    desc_put(m, XD(6), hand(impl, H_TLB_ACK, 1), K_RET, ack);
    desc_put(m, XD(7), hand(impl, H_POLL, 1), K_RET, poll);
    memset(m + G_TCB_A, 0, 3 * 0x200);
    uint64_t A = G_TCB_A, B = G_TCB_B, A2 = G_TCB_A2;
    uint64_t pa = rn->pcid ? 1 | (UINT64_C(1) << 63) : 0, pb = rn->pcid ? 2 | (UINT64_C(1) << 63) : 0;
    uint64_t entry = rn->entry;
    if (!entry) {
        const char *e = rn->w == W_IPC ? ku_ipc
                        : rn->w == W_PF ? (impl == I_FLOOR ? ku_bp : ku_pf)
                        : rn->w == W_RESPAWN ? ku_crash
                        : rn->w == W_BLK_ISR || rn->w == W_BLK_POLL ? (impl == I_FLOOR ? ku_mmio_floor : ku_blk)
                        : rn->w == W_SHOOT ? ku_shoot
                                           : ku_smp;
        entry = UVA(e);
    }
    p64(m, A + T_CR3, G_DOM_A | pa);
    p64(m, A + T_KTAB, G_KTAB_A);
    p64(m, A + T_RECV, XD(0));
    p64(m, A + T_FAULT, XD(2));
    p64(m, A + T_SWTCB, B);
    p64(m, A + T_PCID, rn->pcid ? 1 : 0);
    p64(m, A + T_RIP, entry);
    p64(m, A + T_RSP, TCB_A_ENTRY_RSP);
    p64(m, A + T_RFL, 0x202);
    p64(m, A + T_RBX, rn->w == W_BLK_ISR || rn->w == W_SMP_POLL ? 1 : 0);
    p64(m, B + T_CR3, G_DOM_B | pb);
    p64(m, B + T_KTAB, G_KTAB_B);
    p64(m, B + T_RECV, XD(1));
    p64(m, B + T_FAULT, XD(3));
    p64(m, B + T_PEER, A);
    p64(m, B + T_SWTCB, A);
    p64(m, B + T_PCID, rn->pcid ? 2 : 0);
    p64(m, B + T_ERIP, UVA(ku_b_entry));
    p64(m, B + T_ERSP, U_STACK + 0x1000);
    p64(m, B + T_CAP0, (g64(m, ks + KS_CAPS_B + 16) >> 32) << 32);
    p64(m, B + T_RIP, UVA(ku_b_entry));
    p64(m, B + T_RSP, U_STACK + 0x1000);
    p64(m, B + T_RFL, 0x202);
    p64(m, A2 + T_CR3, G_DOM_A | pa);
    p64(m, A2 + T_KTAB, G_KTAB_A2);
    p64(m, A2 + T_RIP, UVA(ku_spin));
    p64(m, A2 + T_RSP, TCB_A2_RSP);
    p64(m, A2 + T_RFL, 0x202);
    for (int c = 0; c < 2; ++c) {
        uint64_t pc = c ? G_PCPU1 : G_PCPU0;
        memset(m + pc, 0, 0x200);
        p64(m, pc + PC_INVPCID, (uint64_t)vmg.invpcid);
        p64(m, pc + PC_PCIDE, (uint64_t)rn->pcid);
        p64(m, pc + PC_IRQ, XD(4));
        p64(m, pc + PC_IRQ + 8, XD(5));
        p64(m, pc + PC_IRQ + 16, XD(6));
        p64(m, pc + PC_EXC, UINT64_MAX);
    }
    memset(m + G_VQ, 0, LEN_VQ);
    p64(m, G_VQ + VQ_PA, G_VQ);
    for (int i = 8; i < 512; ++i) m[G_VQ + VQ_WBUF + i] = (uint8_t)(i * 7 + 3);
    vio_reset();
    vio_faults = 0;
}

static void exit_dump(const char *what, const Exit *x);
static int is_smp(int w) { return w == W_SHOOT || w == W_SMP_IPI || w == W_SMP_POLL; }

/* Runs one guest workload; SMP workloads first start vCPU 1 (Ring-3 spinner or Ring-0 polling server)
 * and wait until it is running, then stop it through the quit page after vCPU 0 exits. */
static Exit guest_exec(const Run *rn, int64_t n, uint64_t *wall_ns) {
    for (int c = 0; c < 1 + is_smp(rn->w); ++c) vcpu_sregs(&vmg, c, rn->pcid);
    guest_prepare(rn);
    if (is_smp(rn->w)) {
        if (rn->w == W_SMP_POLL) t1_launch((uint64_t)(uintptr_t)kmd_pollsrv1, XD(7));
        else t1_launch((uint64_t)(uintptr_t)kmd_kstart1, G_TCB_A2);
        uint64_t *ready = (uint64_t *)(vmg.mem + (rn->w == W_SMP_POLL ? G_PCPU1 + PC_DESC
                                                                      : FRAME(F_ADATA) + 64));
        int64_t t0 = now_ns();
        while (__atomic_load_n(ready, __ATOMIC_ACQUIRE) == 0)
            if (now_ns() - t0 > 5000000000LL) {
                fprintf(stderr, "kvm_md_bench: vCPU 1 did not start\n");
                exit(1);
            }
    }
    Exit x;
    memset(&x, 0, sizeof x);
    vcpu_start(0, (uint64_t)(uintptr_t)kmd_kstart0, G_TCB_A, (uint64_t)n);
    int64_t t0 = now_ns();
    vcpu_go(0, &x);
    *wall_ns = (uint64_t)(now_ns() - t0);
    if (is_smp(rn->w)) {
        __atomic_store_n((uint64_t *)(vmg.mem + FRAME(F_QUIT)), 1, __ATOMIC_RELEASE);
        Exit y = t1_wait();
        if (y.r.rax != SYS_EXIT) {
            exit_dump("vCPU 1 stopped", &y);
            fprintf(stderr, "kvm_md_bench: vCPU 1 frame cs=%#llx rflags=%#llx rsp=%#llx\n", (unsigned long long)y.exc[3],
                    (unsigned long long)y.exc[4], (unsigned long long)y.exc[5]);
            if (y.exc[5] <= G_MEM_SIZE - 40 && !(y.exc[5] & 7)) /* the recorded rsp is guest-controlled */
                for (int k = 0; k < 5; ++k)
                    fprintf(stderr, "  frame[%d]=%#llx\n", k,
                            (unsigned long long)g64(vmg.mem, y.exc[5] + 8 * (uint64_t)k));
            fprintf(stderr, "  gdt1[4]=%#llx gdt1[5]=%#llx\n", (unsigned long long)g64(vmg.mem, G_GDT1 + 32),
                    (unsigned long long)g64(vmg.mem, G_GDT1 + 40));
            exit(1);
        }
    }
    return x;
}

static void exit_dump(const char *what, const Exit *x) {
    fprintf(stderr,
            "kvm_md_bench: %s: rax=%#llx rdi=%#llx rsi=%#llx rcx=%#llx rip=%#llx vector=%#llx err=%#llx frip=%#llx cr2=%#llx "
            "hres=%#llx\n",
            what, (unsigned long long)x->r.rax, (unsigned long long)x->r.rdi, (unsigned long long)x->r.rsi, (unsigned long long)x->r.rcx,
            (unsigned long long)x->r.rip, (unsigned long long)x->exc[0], (unsigned long long)x->exc[1],
            (unsigned long long)x->exc[2], (unsigned long long)x->exc[6], (unsigned long long)x->exc[7]);
}

/* Timed guest run: the Ring-3 loop must exit normally; cycles come from Ring-3 RDTSC. */
static Result guest_run(const Run *rn, int64_t n) {
    uint64_t wall = 0;
    Exit x = guest_exec(rn, n, &wall);
    if (x.r.rax != SYS_EXIT) {
        char what[96];
        snprintf(what, sizeof what, "%s/%s guest stopped", wl_names[rn->w], impl_names[rn->impl]);
        exit_dump(what, &x);
        exit(1);
    }
    if (vio_faults) {
        fprintf(stderr, "kvm_md_bench: %s/%s: the virtio device refused %" PRIu64 " driver actions\n", wl_names[rn->w],
                impl_names[rn->impl], vio_faults);
        exit(1);
    }
    uint64_t sum = x.r.rsi;
    if (rn->w == W_SHOOT && rn->impl != I_FLOOR && x.r.rbx != 0) {
        fprintf(stderr, "kvm_md_bench: shootdown read %llu stale values with INVLPG\n", (unsigned long long)x.r.rbx);
        exit(1);
    }
    return (Result){x.r.rdi, fold_state(sum, vmg.mem, rn->w == W_BLK_ISR || rn->w == W_BLK_POLL), wall};
}

/* ---- Single-address-space (software-isolated) arms: the same handlers called directly ---- */
static uint8_t *sip_mem; /* host twin of guest RAM, including the frame pool */

static uint64_t boot_handle(const uint8_t *m) { return g64(m, G_KSTATE + KS_CAPS_B + 16) & ~UINT64_C(0xffffffff); }

static int64_t sip_pf(int impl, uint8_t *m, int64_t va, int64_t event) {
    int64_t pa = hcall(impl, H_PF, va, event, (int64_t)(uintptr_t)(m + G_KSTATE + KS_BM), LEN_BM,
                       (int64_t)(uintptr_t)(m + PT_A), 4096);
    if (pa >= 0 && kmd_publish_fault_page(m, m + PT_A + pt_slot((uint64_t)va), (uint64_t)pa)) abort();
    return pa;
}

static int64_t sip_respawn(int impl, uint8_t *m) {
    int64_t g = hcall(impl, H_RESPAWN, (int64_t)(uintptr_t)(m + G_KSTATE + KS_CAPS_B), LEN_B_RESP_CTX,
                      (int64_t)(uintptr_t)(m + G_KSTATE + KS_BM), LEN_BM, (int64_t)(uintptr_t)(m + PT_B), 8192);
    if (g >= 0 && kmd_publish_respawn(m, m + PT_B)) abort();
    return g;
}

static Result sip_run(int w, int impl, int64_t n) {
    uint8_t *m = sip_mem;
    ks_init(m, impl);
    int64_t caps_a = (int64_t)(uintptr_t)(m + G_KSTATE + KS_CAPS_A), caps_b = (int64_t)(uintptr_t)(m + G_KSTATE + KS_CAPS_B);
    int64_t ep_ab = (int64_t)(uintptr_t)(m + G_KSTATE + KS_EP_AB), ep_ba = (int64_t)(uintptr_t)(m + G_KSTATE + KS_EP_BA);
    int64_t bm = (int64_t)(uintptr_t)(m + G_KSTATE + KS_BM), pt_a = (int64_t)(uintptr_t)(m + PT_A);
    const uint64_t cap_b = boot_handle(m);
    uint64_t sum = 0;
    int64_t t0 = now_ns();
    uint64_t c0 = rdtsc_begin();
    for (int64_t i = 0; i < n; ++i) {
        if (w == W_IPC) {
            if (hcall(impl, H_SEND, i, CAP0_A, caps_a, LEN_CAPS, ep_ab, LEN_EP) != 0 ||
                hcall(impl, H_RECV, 0, 0, ep_ab, LEN_EP, 0, 0) != 0) abort();
            uint64_t q = g64(m, G_KSTATE + KS_EP_AB + EP_RESULT);
            if (hcall(impl, H_SEND, (int64_t)(3 * q + 1), (int64_t)cap_b, caps_b, LEN_CAPS, ep_ba, LEN_EP) != 0 ||
                hcall(impl, H_RECV, 0, 0, ep_ba, LEN_EP, 0, 0) != 0) abort();
            sum += g64(m, G_KSTATE + KS_EP_BA + EP_RESULT);
        } else if (w == W_PF) {
            int64_t va = U_DEMAND + (i & 63) * 4096;
            if (sip_pf(impl, m, va, 6 | (INT64_C(14) << 32)) <= 0) abort();
            sum += (uint64_t)i + (uint64_t)hcall(impl, H_UNMAP, va, 0, bm, LEN_BM, pt_a, 4096);
        } else {
            if (hcall(impl, H_SEND, (i & 1) | (int64_t)MSG_CRASH, CAP0_A, caps_a, LEN_CAPS, ep_ab, LEN_EP) != 0 ||
                hcall(impl, H_RECV, 0, 0, ep_ab, LEN_EP, 0, 0) != 0) abort();
            int64_t g = sip_respawn(impl, m);
            if (g < 0) abort();
            sum += (uint64_t)g;
        }
    }
    uint64_t c1 = rdtsc_end();
    int64_t t1 = now_ns();
    return (Result){c1 - c0, fold_state(sum, m, 0), (uint64_t)(t1 - t0)};
}

/* ---- Probes ---- */
static int probe_fail(const char *what) {
    fprintf(stderr, "kvm_md_bench: probe %s failed\n", what);
    return -1;
}

/* Hardware isolation: A cannot read B's page, kernel memory or CR3; bad capabilities are rejected; the
 * legal IPC channel still reaches B's private page and B's data word at the same VA as A's. */
static int isolation_probes(int impl) {
    const char *in = impl_names[impl];
    for (int pc = 0; pc < 1 + vmg.pcid; ++pc) {
        Run rn = {W_IPC, impl, pc, P_NONE, UVA(ku_probe_secret)};
        uint64_t wall;
        Exit x = guest_exec(&rn, 1, &wall);
        if (x.r.rax != X_FATAL || x.exc[0] != 14 || x.exc[6] != U_SECRET || (x.exc[1] & 5) != 4) return probe_fail("secret");
        uint64_t err_secret = x.exc[1];
        rn.entry = UVA(ku_probe_kernel);
        x = guest_exec(&rn, 1, &wall);
        if (x.r.rax != X_FATAL || x.exc[0] != 14 || x.exc[6] != G_KSTATE || (x.exc[1] & 5) != 5)
            return probe_fail("kernel");
        uint64_t err_kernel = x.exc[1];
        rn.entry = UVA(ku_probe_cr3);
        x = guest_exec(&rn, 1, &wall);
        if (x.r.rax != X_FATAL || x.exc[0] != 13) return probe_fail("cr3");
        rn.entry = UVA(ku_probe_sse);
        x = guest_exec(&rn, 1, &wall);
        if (x.r.rax != X_FATAL || x.exc[0] != 7) return probe_fail("sse #NM");
        rn.entry = UVA(ku_probe_x87);
        x = guest_exec(&rn, 1, &wall);
        if (x.r.rax != X_FATAL || x.exc[0] != 7) return probe_fail("x87 #NM");
        rn.entry = UVA(ku_probe_caps);
        x = guest_exec(&rn, 1, &wall);
        if (x.r.rax != SYS_EXIT || (int64_t)x.r.r12 != -2 || (int64_t)x.r.r13 != -3 || (int64_t)x.r.r14 != -4 ||
            (int64_t)x.r.r15 != -1 || x.r.rbx != UINT64_C(0x5ec2e75ec2e7) || x.r.rbp != 0xb0b0 || x.r.rdi != 0xa0a0) {
            exit_dump("caps probe", &x);
            return probe_fail("caps");
        }
        printf("META probe_%s_%s A_reads_B_page=#PF(cr2=%#x,err=%llu) A_reads_kernel=#PF(cr2=%#x,err=%llu) "
               "A_mov_cr3=#GP A_sse=#NM A_x87=#NM empty_slot=-2 recv_only=-3 stale_epoch=-4 bad_slot=-1 B_secret_via_ipc=ok "
               "same_va_distinct_frames=ok\n",
               in, pc ? "pcid" : "nopcid", U_SECRET, (unsigned long long)err_secret, G_KSTATE,
               (unsigned long long)err_kernel);
    }
    return 0;
}

/* S1/S2 checks in Ring 0: Alien-S stops in rt_prim_oob (syscall 60 / 99), C in ud2 (#UD). */
static int trap_probes(void) {
    static const char *const pn[] = {"", "slice_bounds", "u32_range", "mmio_align"};
    for (int impl = I_AOS; impl <= I_C; ++impl)
        for (int p = P_SLICE; p <= P_MMIO; ++p) {
            Run rn = {p == P_MMIO ? W_BLK_POLL : W_IPC, impl, vmg.pcid, p, 0};
            uint64_t wall;
            Exit x = guest_exec(&rn, 1, &wall);
            /* An Alien-S trap re-enters through SYSCALL from Ring 0: its return rip lies inside the kernel image,
             * so a Ring-3 domain issuing rax=60 cannot pass for one. C traps are #UD at CPL 0. */
            int from_image = x.r.rcx > G_AOS && x.r.rcx <= G_AOS + aos.size; /* rt_prim_oob ends the image */
            int got = x.r.rax == SYS_ALIEN_TRAP && x.r.rdi == 99 && from_image ? 1
                      : x.r.rax == X_FATAL && x.exc[0] == 6 && (x.exc[3] & 3) == 0 ? 2
                                                                                      : 0;
            int want = impl == I_AOS ? 1 : 2;
            if (got != want) {
                exit_dump(pn[p], &x);
                return probe_fail(pn[p]);
            }
            printf("META trap_probe_%s_%s %s\n", impl_names[impl], pn[p], want == 1 ? "alien_s_trap" : "ud2_trap");
        }
    /* The return path refuses a non-canonical user rip before it loads the user stack. */
    Run rn = {W_IPC, I_C, vmg.pcid, P_NONE, UINT64_C(0x800000000000)};
    uint64_t wall;
    Exit x = guest_exec(&rn, 1, &wall);
    if (x.r.rax != X_BADRET || x.r.rcx != UINT64_C(0x800000000000)) {
        exit_dump("non-canonical sysret", &x);
        return probe_fail("non-canonical sysret");
    }
    printf("META trap_probe_sysret_noncanonical refused\n");
    return 0;
}

/* Validate page preparation without publishing anything, then exercise both window endpoints on KVM. */
static int paging_probes(int impl) {
    uint8_t *m = sip_mem;
    ks_init(m, impl);
    int64_t bm = (int64_t)(uintptr_t)(m + G_KSTATE + KS_BM), pt = (int64_t)(uintptr_t)(m + PT_A);
    const int64_t pf = INT64_C(14) << 32;
    const int64_t errors[] = {0, 5, 7, 12, 20, 36, 68, 32772};
    for (unsigned k = 0; k < sizeof errors / sizeof *errors; ++k)
        if (hcall(impl, H_PF, U_DEMAND, pf | errors[k], bm, LEN_BM, pt, 4096) != -2)
            return probe_fail("PF error classification");
    if (hcall(impl, H_PF, U_DEMAND, (INT64_C(13) << 32) | 4, bm, LEN_BM, pt, 4096) != -1 ||
        hcall(impl, H_PF, U_DEMAND - 1, pf | 4, bm, LEN_BM, pt, 4096) != -3 ||
        hcall(impl, H_PF, U_DEMAND + U_DEMAND_PAGES * 4096, pf | 6, bm, LEN_BM, pt, 4096) != -3 ||
        m[G_KSTATE + KS_BM + 1] != 7 || g64(m, PT_A + pt_slot(U_DEMAND)))
        return probe_fail("PF reject without mutation");
    uint8_t saved_bm[LEN_BM];
    memcpy(saved_bm, m + G_KSTATE + KS_BM, LEN_BM);
    memset(m + G_KSTATE + KS_BM, 0xff, LEN_BM);
    int64_t full = hcall(impl, H_PF, U_DEMAND, pf | 6, bm, LEN_BM, pt, 4096);
    for (int i = 0; i < LEN_BM; ++i)
        if (m[G_KSTATE + KS_BM + (unsigned)i] != 0xff) full = 0;
    if (full != -5 || g64(m, PT_A + pt_slot(U_DEMAND))) return probe_fail("PF with an exhausted pool");
    memcpy(m + G_KSTATE + KS_BM, saved_bm, LEN_BM);
    memset(m + FRAME(11), 0x6b, 4096);
    int64_t pa = hcall(impl, H_PF, U_DEMAND, pf | 4, bm, LEN_BM, pt, 4096);
    if (pa != (int64_t)FRAME(11) || g64(m, PT_A + pt_slot(U_DEMAND)) || m[pa] != 0x6b)
        return probe_fail("PF reservation without publication");
    if (kmd_publish_fault_page(m, m + PT_A + pt_slot(U_DEMAND), (uint64_t)pa) || m[pa] || g64(m, PT_A + pt_slot(U_DEMAND)) != (UPTE(11) | PTE_OWN) ||
        hcall(impl, H_PF, U_DEMAND, pf | 4, bm, LEN_BM, pt, 4096) != -4)
        return probe_fail("PF installed mapping");
    Run rn = {W_PF, impl, vmg.pcid, P_PF_ZERO, UVA(ku_probe_pf_zero)};
    uint64_t wall;
    Exit x = guest_exec(&rn, 1, &wall);
    if (x.r.rax != SYS_EXIT || x.r.r12 != 0) return probe_fail("dirty demand pages are zero on first load");
    return 0;
}

/* Exercise complete teardown and both partial-reservation rollbacks on the real fault path. */
static int respawn_probes(int impl) {
    Run rn = {W_RESPAWN, impl, vmg.pcid, P_RESP_HIGH, UVA(ku_probe_respawn)};
    uint64_t wall;
    Exit x = guest_exec(&rn, 1, &wall);
    uint8_t *m = vmg.mem;
    uint64_t ks = G_KSTATE, bm = ks + KS_BM;
    if (x.r.rax != SYS_EXIT || x.r.r12 != 2 || x.r.r13 != 0xb0b0 || x.r.r14 != 0 || g64(m, PT_B + 4088) ||
        m[bm + 1] != 7 || boot_handle(m) != (UINT64_C(2) << 32) || g64(m, ks + KS_EP_BA + 208) != 8) {
        exit_dump("respawn probe", &x);
        return probe_fail("respawn reclaimed last PTE and re-established authorized service");
    }
    int64_t caps = (int64_t)(uintptr_t)(m + ks + KS_CAPS_B), ep = (int64_t)(uintptr_t)(m + ks + KS_EP_BA);
    if (hcall(impl, H_SEND, 0, INT64_C(1) << 32, caps, LEN_CAPS, ep, LEN_EP) != -4)
        return probe_fail("retired slot generation");
    p64(m, ks + KS_CAPS_B + 8, 7); /* simulate an old capability object record, not a guest action */
    if (hcall(impl, H_SEND, 0, INT64_C(2) << 32, caps, LEN_CAPS, ep, LEN_EP) != -4)
        return probe_fail("retired endpoint generation");
    for (int p = P_OOM1; p <= P_OOM2; ++p) {
        rn.probe = p;
        rn.entry = 0;
        x = guest_exec(&rn, 1, &wall);
        if (x.r.rax != X_FATAL || x.exc[0] != 13 || (int64_t)x.exc[7] != -3 || g64(m, G_META_B) != 1 ||
            g64(m, ks + KS_EP_BA + 208) != 7 || g64(m, G_META_B + 48) || g64(m, G_META_B + 56) ||
            g64(m, G_META_B + 64) || m[bm + 1] != (p == P_OOM1 ? 0xfe : 0xfc))
            return probe_fail("respawn allocation rollback");
        for (int i = 0; i < LEN_BM; ++i)
            if (i != 1 && m[bm + (unsigned)i] != 0xff) return probe_fail("respawn bitmap rollback");
        for (unsigned i = 0; i < 512; ++i)
            if (g64(m, PT_B + 8 * i)) return probe_fail("respawn failure left a PTE");
        for (unsigned i = 0; i < 8; ++i)
            if (g64(m, ks + KS_CAPS_B + 24 + 32 * i) & UINT64_C(0xffff0000)) return probe_fail("respawn kept a live cap");
    }
    return 0;
}

/* Check signed payload delivery across wrapping counters and inspect LAPIC ISR after a failed reply. */
static int ipc_hardening_probes(int impl) {
    Run rn = {W_IPC, impl, vmg.pcid, P_EP_WRAP, UVA(ku_probe_ep_wrap)};
    uint64_t wall, ch = G_KSTATE + KS_CHAN;
    uint8_t *m = vmg.mem;
    Exit x = guest_exec(&rn, 1, &wall);
    if (x.r.rax != SYS_EXIT || x.r.r12 != UINT64_C(0xc000000000000001) || x.r.r13 ||
        g64(m, G_KSTATE + KS_EP_AB) || g64(m, G_KSTATE + KS_EP_BA))
        return probe_fail("endpoint wrap and negative reply");
    rn.entry = UVA(ku_probe_smp);
    rn.probe = P_SMP_WRAP;
    for (int w = W_SMP_IPI; w <= W_SMP_POLL; ++w) {
        rn.w = w;
        x = guest_exec(&rn, 1, &wall);
        if (x.r.rax != SYS_EXIT || (int64_t)x.r.r12 != -2 || x.r.r13 || g64(m, ch + 256) ||
            g64(m, ch + 320) || g64(m, ch + 512 + 256) || g64(m, ch + 512 + 320))
            return probe_fail("SMP wrap and negative reply");
    }
    rn.w = W_SMP_IPI;
    rn.probe = P_SMP_FULL;
    x = guest_exec(&rn, 1, &wall);
    struct kvm_lapic_state lapic;
    uint32_t isr;
    if (ioctl(vmg.vcpu[1], KVM_GET_LAPIC, &lapic) < 0) die("KVM_GET_LAPIC");
    memcpy(&isr, lapic.regs + 0x100 + 16 * (IPI_SMP / 32), sizeof isr);
    if (x.r.rax != SYS_EXIT || (int64_t)x.r.r13 != -2 || g64(m, ch + 256) != 1 ||
        g64(m, ch + 512 + 320) != 8 || (isr & (UINT32_C(1) << (IPI_SMP % 32))))
        return probe_fail("EOI after a full reply ring");
    return 0;
}

/* The shared fault continuations validate a handler's reserved frames before any store: a frame
 * outside the pool or misaligned, and a respawn record with one bad frame, are fatal and change nothing. */
static int frame_probes(void) {
    uint8_t *m = vmg.mem;
    for (int p = P_BAD_FRAME; p <= P_BAD_ALIGN; ++p) {
        Run rn = {W_PF, I_C, vmg.pcid, p, UVA(ku_probe_pf_zero)};
        uint64_t wall, want = p == P_BAD_FRAME ? G_KSTATE : FRAME(11) + 8;
        Exit x = guest_exec(&rn, 1, &wall);
        if (x.r.rax != X_FATAL || x.exc[0] != 14 || x.exc[7] != want || g64(m, G_KSTATE) != 1 ||
            g64(m, PT_A + pt_slot(U_DEMAND)) || (p == P_BAD_ALIGN && m[FRAME(11) + 8] != 0xa5)) {
            exit_dump("bad reserved frame", &x);
            return probe_fail("bad reserved frame refused");
        }
    }
    Run rn = {W_RESPAWN, I_C, vmg.pcid, P_BAD_RESPAWN, 0};
    uint64_t wall;
    Exit x = guest_exec(&rn, 1, &wall);
    if (x.r.rax != X_FATAL || x.exc[0] != 13 || x.exc[7] != UINT64_MAX || g64(m, G_KSTATE) != 1 ||
        m[FRAME(11)] != 0xa5 || m[FRAME(12)] != 0xa5 || g64(m, PT_B + pt_slot(U_STACK)) != (UPTE(8) | PTE_OWN)) {
        exit_dump("bad respawn frame", &x);
        return probe_fail("bad respawn record refused before publication");
    }
    printf("META hardening_frames pf_out_of_pool=refused pf_misaligned=refused respawn_bad_record=refused\n");
    return 0;
}

/* A hostile Ring-0 driver submits 9 malformed requests through real doorbell exits; the device must
 * refuse each one without DMA, and the arm's own driver must then re-initialize it and do real I/O. */
static int virtio_probes(int impl) {
    Run rn = {W_BLK_POLL, impl, vmg.pcid, P_VIO, UVA(ku_probe_vio)};
    uint64_t wall;
    Exit x = guest_exec(&rn, 1, &wall);
    if (x.r.rax != SYS_EXIT || x.r.r12 != 0x1ff || x.r.r15 != 2 || x.r.r14 != 5 * UINT64_C(0x9E3779B97F4A7C15) ||
        vio_faults != 9 || vio.requests != 2) {
        exit_dump("virtio probe", &x);
        fprintf(stderr, "kvm_md_bench: virtio probe r12=%#llx r14=%#llx r15=%llu faults=%" PRIu64 " requests=%" PRIu64 "\n",
                (unsigned long long)x.r.r12, (unsigned long long)x.r.r14, (unsigned long long)x.r.r15, vio_faults,
                vio.requests);
        return probe_fail("virtio hostile driver");
    }
    return 0;
}

static int hardening_probes(void) {
    int rc = vio_selfcheck();
    if (rc != 0) {
        fprintf(stderr, "kvm_md_bench: virtio defensive self-check failed (%d)\n", rc);
        return -1;
    }
    printf("META hardening_virtio mmio_state dma_extents avail_bound_wrap completion\n");
    if (frame_probes()) return -1;
    for (int impl = I_AOS; impl <= I_C; ++impl) {
        if (paging_probes(impl) || respawn_probes(impl) || ipc_hardening_probes(impl) || virtio_probes(impl)) return -1;
        printf("META hardening_%s page_prepare_zero_bounds respawn_full_pt_rollback_epochs ipc_wrap_status_eoi "
               "virtio_hostile_driver_9_refused\n",
               impl_names[impl]);
    }
    return 0;
}

/* The TLB is real on one vCPU: after retargeting U_SHOOT's PTE without INVLPG the cached translation
 * still reads the old frame (counted over 1000 tries); after INVLPG it reads the new one (else the run
 * fails). A nested-virtualization exit in between flushes the TLB, so the count may be below 1000. */
static int tlb_probe(void) {
    Run rn = {W_SHOOT, I_C, vmg.pcid, P_NONE, UVA(ku_probe_tlb)};
    uint64_t wall;
    Exit x = guest_exec(&rn, 1, &wall);
    if (x.r.rax != SYS_EXIT || x.r.r12 != VAL_A || x.r.r14 != VAL_B) {
        exit_dump("tlb probe", &x);
        return probe_fail("tlb");
    }
    printf("META tlb_probe_single_vcpu stale_reads_without_invlpg=%llu/1000 read_after_invlpg=frame_b\n",
           (unsigned long long)x.r.r13);
    return 0;
}

/* Negative control for the shootdown: vCPU 1 acknowledges without INVLPG. Nested SVM flushes the L2 TLB on
 * the L1/L2 transitions that deliver the IPI, so stale reads may not be observable here (reported only). */
static void shootdown_control(int64_t n) {
    Run rn = {W_SHOOT, I_C, vmg.pcid, P_NOINV, 0};
    uint64_t wall;
    Exit x = guest_exec(&rn, n, &wall);
    if (x.r.rax != SYS_EXIT) {
        exit_dump("shootdown control", &x);
        exit(1);
    }
    printf("META shootdown_control_noinvlpg_stale %llu/%" PRId64 "%s\n", (unsigned long long)x.r.rbx, n,
           x.r.rbx ? "" : " (the IPI's VM exit on vCPU 1 flushed its TLB)");
}

/* Differential fuzz of the host-callable handlers (IPC, paging, respawn, block driver against a plain
 * register file) with edge-case arguments; returns the hash of every result and the final state. */
static uint64_t fuzz(int impl, int64_t steps) {
    static const int64_t edge[] = {0, 1, 2, 3, 7, 8, 9, 63, 64, -1, -2, -64, INT32_MAX, (int64_t)UINT32_MAX,
                                   INT64_MAX, INT64_MIN, U_DEMAND, U_DEMAND - 1, U_DEMAND + 0x3ffff,
                                   U_DEMAND + 0x40000, U_DEMAND + 4096, (int64_t)MSG_CRASH};
    uint8_t *m = sip_mem;
    ks_init(m, impl);
    static _Alignas(64) uint8_t regs[LEN_VIRTIO];
    memset(regs, 0, sizeof regs);
    uint32_t magic = 0x74726976, two = 2, eight = 8;
    memcpy(regs, &magic, 4), memcpy(regs + 4, &two, 4), memcpy(regs + 8, &two, 4), memcpy(regs + 52, &eight, 4);
    memset(m + G_VQ, 0, LEN_VQ);
    int64_t ks = (int64_t)(uintptr_t)(m + G_KSTATE), vq = (int64_t)(uintptr_t)(m + G_VQ);
    int64_t rg = (int64_t)(uintptr_t)regs;
    uint64_t x = UINT64_C(0x9e3779b97f4a7c15), h = 0;
    for (int64_t i = 0; i < steps; ++i) {
        int64_t v[3];
        for (int j = 0; j < 3; ++j) {
            x ^= x << 13, x ^= x >> 7, x ^= x << 17;
            v[j] = (x >> 60) < 8 ? edge[(x >> 8) % (sizeof edge / sizeof edge[0])] : (int64_t)(x >> (x & 31));
        }
        int64_t r;
        switch ((uint64_t)v[2] % 9) {
        case 0: r = hcall(impl, H_SEND, v[0], (v[0] & 1) ? CAP0_A : v[1], ks + KS_CAPS_A, LEN_CAPS, ks + KS_EP_AB, LEN_EP); break;
        case 1: r = hcall(impl, H_SEND, v[0], (v[0] & 1) ? (int64_t)boot_handle(m) : v[1],
                          ks + KS_CAPS_B, LEN_CAPS, ks + KS_EP_BA, LEN_EP); break;
        case 2: r = hcall(impl, H_RECV, 0, 0, ks + ((v[0] & 1) ? KS_EP_AB : KS_EP_BA), LEN_EP, 0, 0); break;
        case 3: r = sip_pf(impl, m, v[0], v[1]); break;
        case 4: r = sip_pf(impl, m, U_DEMAND + (v[0] & 0x3ffff), 6 | (INT64_C(14) << 32)); break;
        case 5: r = hcall(impl, H_UNMAP, (v[0] & 1) ? v[1] : U_DEMAND + (v[1] & 0x3ffff), 0, ks + KS_BM, LEN_BM,
                          (int64_t)(uintptr_t)(m + PT_A), 4096); break;
        case 6: r = sip_respawn(impl, m); break;
        case 7: r = hcall(impl, H_BLK, v[0], v[1], rg, LEN_VIRTIO, vq, LEN_VQ); break;
        default: r = hcall(impl, H_BLK_INIT, 0, 0, rg, LEN_VIRTIO, vq, LEN_VQ); break;
        }
        h = (h ^ (uint64_t)r) * UINT64_C(1099511628211);
    }
    for (int i = 0; i < LEN_VIRTIO; ++i) h = (h ^ regs[i]) * UINT64_C(1099511628211);
    return fold_state(h, m, 1);
}

/* ---- Driver ---- */
uint64_t rdtsc_begin(void) {
    uint32_t lo, hi;
    __asm__ volatile("lfence\n rdtsc\n lfence" : "=a"(lo), "=d"(hi)::"memory");
    return ((uint64_t)hi << 32) | lo;
}

uint64_t rdtsc_end(void) {
    uint32_t lo, hi;
    __asm__ volatile("lfence\n rdtsc" : "=a"(lo), "=d"(hi)::"memory");
    return ((uint64_t)hi << 32) | lo;
}

int64_t now_ns(void) {
    struct timespec t;
    if (clock_gettime(CLOCK_MONOTONIC_RAW, &t)) abort();
    return (int64_t)t.tv_sec * 1000000000 + t.tv_nsec;
}

void die(const char *what) {
    fprintf(stderr, "kvm_md_bench: %s: %s\n", what, strerror(errno));
    exit(1);
}

void pin_self(int cpu) {
    cpu_set_t set;
    CPU_ZERO(&set);
    CPU_SET(cpu, &set);
    if (sched_setaffinity(0, sizeof set, &set)) die("sched_setaffinity");
}

static int64_t parse(const char *s, int64_t lo, int64_t hi) {
    char *end;
    errno = 0;
    long long v = strtoll(s, &end, 10);
    if (errno || end == s || *end || v < lo || v > hi) {
        fprintf(stderr, "kvm_md_bench: bad numeric argument '%s'\n", s);
        exit(2);
    }
    return v;
}

static uint64_t calibrate_tsc_khz(void) {
    int64_t t0 = now_ns();
    uint64_t c0 = rdtsc_begin();
    while (now_ns() - t0 < 50000000) {}
    uint64_t c1 = rdtsc_end();
    return (c1 - c0) * 1000000 / (uint64_t)(now_ns() - t0);
}

static void print_meta(int cpu0, int cpu1, uint64_t khz, int kvm_ok) {
    struct utsname u;
    if (!uname(&u)) printf("META kernel %s %.*s\n", u.sysname, (int)strcspn(u.release, "-"), u.release);
    FILE *f = fopen("/proc/cpuinfo", "r");
    char line[4096];
    int model = 0, hv = 0;
    while (f && fgets(line, sizeof line, f)) {
        if (!model && !strncmp(line, "model name", 10) && strchr(line, ':'))
            printf("META cpu_model %s", strchr(line, ':') + 2), model = 1;
        if (!strncmp(line, "flags", 5)) {
            hv = strstr(line, " hypervisor") != NULL;
            break;
        }
    }
    if (f) fclose(f);
    static const char *const vulns[] = {"spectre_v2", "meltdown", "spec_rstack_overflow"};
    for (int i = 0; i < 3; ++i) {
        char path[128];
        snprintf(path, sizeof path, "/sys/devices/system/cpu/vulnerabilities/%s", vulns[i]);
        FILE *v = fopen(path, "r");
        if (v && fgets(line, sizeof line, v)) printf("META vuln_%s %s", vulns[i], line);
        if (v) fclose(v);
    }
    printf("META cpu0 %d\nMETA cpu1 %d\nMETA tsc_khz %" PRIu64 "\nMETA kvm %d\nMETA host_is_vm %d\n", cpu0, cpu1, khz,
           kvm_ok, hv);
    if (kvm_ok)
        printf("META guest_pcid %d\nMETA guest_invpcid %d\nMETA guest_smep %d\n", vmg.pcid, vmg.invpcid, vmg.smep);
}

static void emit(const char *group, const char *wl, const char *arm, int round, int64_t iters, int ops, Result r) {
    printf("SAMPLE %s %s %s %d %" PRId64 " %d %" PRIu64 " %" PRIu64 " %016" PRIx64 "\n", group, wl, arm, round, iters,
           ops, r.cycles, r.wall_ns, r.sum);
}

/* Arms: guest (impl, pcid) or single-address-space direct calls. */
typedef struct { const char *name; int impl, pcid, sip; } Arm;
static const Arm ipc_arms[] = {{"floor_pcid", I_FLOOR, 1, 0}, {"aos_pcid", I_AOS, 1, 0},     {"c_pcid", I_C, 1, 0},
                               {"floor_nopcid", I_FLOOR, 0, 0}, {"aos_nopcid", I_AOS, 0, 0}, {"c_nopcid", I_C, 0, 0},
                               {"aos_sip", I_AOS, 0, 1},       {"c_sip", I_C, 0, 1}};
/* pcid: 1 = requires PCID, 0 = without, 2 = with PCID when the guest CPUID offers it. */
static const Arm pf_arms[] = {{"floor_exc", I_FLOOR, 2, 0}, {"aos", I_AOS, 2, 0}, {"c", I_C, 2, 0},
                              {"aos_sip", I_AOS, 0, 1},     {"c_sip", I_C, 0, 1}};
static const Arm resp_arms[] = {{"aos", I_AOS, 2, 0}, {"c", I_C, 2, 0}, {"aos_sip", I_AOS, 0, 1}, {"c_sip", I_C, 0, 1}};
static const Arm blk_arms[] = {{"floor_mmio", I_FLOOR, 2, 0}, {"aos", I_AOS, 2, 0}, {"c", I_C, 2, 0}};
static const Arm smp_arms[] = {{"floor_ipi", I_FLOOR, 2, 0}, {"aos", I_AOS, 2, 0}, {"c", I_C, 2, 0}};
static const Arm poll_arms[] = {{"floor_poll", I_FLOOR, 2, 0}, {"aos", I_AOS, 2, 0}, {"c", I_C, 2, 0}};
static const struct { const Arm *a; int n; int64_t div; } wl_arms[W_COUNT] = {
    {ipc_arms, 8, 1},  {pf_arms, 5, 2},  {resp_arms, 4, 10}, {blk_arms, 3, 25},
    {blk_arms, 3, 25}, {smp_arms, 3, 25}, {smp_arms, 3, 25}, {poll_arms, 3, 2}};

/* KMD_ONLY=<workload> restricts the run to one workload (profiling); KMD_NO_LINUX=1 skips host Linux;
 * KMD_NO_PCID=1 hides PCID and INVPCID from the guest CPUID (the no-PCID host path). */
static int wl_on(int w) {
    const char *only = getenv("KMD_ONLY");
    return !only || !*only || !strcmp(only, wl_names[w]);
}

static int arm_ok(const Arm *a, int kvm_ok) {
    if (a->sip) return 1;
    if (!kvm_ok) return 0;
    return a->pcid != 1 || vmg.pcid;
}

static Result run_arm(int w, const Arm *a, int64_t n) {
    if (a->sip) return sip_run(w, a->impl, n);
    Run rn = {w, a->impl, a->pcid == 2 ? vmg.pcid : a->pcid, P_NONE, 0};
    return guest_run(&rn, n);
}

static int is_floor(const Arm *a) { return a->impl == I_FLOOR; }

int main(int argc, char **argv) {
    if (argc == 2 && !strcmp(argv[1], "--segv-child")) linux_segv_child();
    if (argc > 1 && !strcmp(argv[1], "--linux-arm")) return linux_arm_main(argc, argv);
    int no_kvm = argc > 1 && !strcmp(argv[argc - 1], "--no-kvm");
    if (argc - 1 - no_kvm != 6) {
        fprintf(stderr, "Usage: %s AOS_ELF AOS_OFFSETS ROUNDS ITERS CPU0 CPU1 [--no-kvm]\n", argv[0]);
        return 2;
    }
    int rounds = (int)parse(argv[3], 1, 99);
    int64_t n = parse(argv[4], 1000, 50000000);
    int cpu0 = (int)parse(argv[5], 0, CPU_SETSIZE - 1), cpu1 = (int)parse(argv[6], 0, CPU_SETSIZE - 1);
    if (cpu0 == cpu1) {
        fprintf(stderr, "kvm_md_bench: CPU0 and CPU1 must differ\n");
        return 2;
    }
    pin_self(cpu0);
    setvbuf(stdout, NULL, _IOLBF, 0);
    load_aos(argv[1], argv[2]);
    sip_mem = aligned_alloc(4096, G_MEM_SIZE);
    if (!sip_mem) die("aligned_alloc");
    t1.cpu = cpu1;
    int kvm_ok = !no_kvm && guest_open(&vmg) == 0;
    if (no_kvm) kvm_skip_reason = "--no-kvm";
    pthread_t th;
    if (kvm_ok && pthread_create(&th, NULL, vcpu1_main, NULL)) die("pthread_create");
    uint64_t host_khz = calibrate_tsc_khz();
    uint64_t khz = kvm_ok && vmg.tsc_khz ? vmg.tsc_khz : host_khz;
    print_meta(cpu0, cpu1, khz, kvm_ok);
    printf("META host_tsc_khz %" PRIu64 "\n", host_khz);
    if (!kvm_ok) printf("SKIP %s\n", kvm_skip_reason ? kvm_skip_reason : "/dev/kvm unavailable");
    else if (!vmg.pcid) printf("SKIP guest CPUID lacks PCID (PCID arms)\n");
    if (kvm_ok && (trap_probes() || isolation_probes(I_AOS) || isolation_probes(I_C) || tlb_probe() || hardening_probes()))
        return 1;
    uint64_t fz = fuzz(I_C, 200000);
    if (fuzz(I_AOS, 200000) != fz) {
        fprintf(stderr, "kvm_md_bench: differential fuzz mismatch\n");
        return 1;
    }
    printf("META fuzz_steps 200000\nMETA fuzz_hash %016" PRIx64 "\n", fz);
    if (kvm_ok) shootdown_control(2000);
    /* Warm-up and oracle: every non-floor arm of a workload must agree before timing. */
    uint64_t expect[W_COUNT] = {0};
    int have[W_COUNT] = {0};
    for (int w = 0; w < W_COUNT; ++w) {
        int64_t wn = n / wl_arms[w].div;
        if (!wl_on(w)) continue;
        fprintf(stderr, "  warmup %s (%" PRId64 " iterations/arm)\n", wl_names[w], wn);
        for (int k = 0; k < wl_arms[w].n; ++k) {
            const Arm *a = &wl_arms[w].a[k];
            if (!arm_ok(a, kvm_ok)) continue;
            Result r = run_arm(w, a, wn);
            if (is_floor(a)) continue;
            if (!have[w]) expect[w] = r.sum, have[w] = 1;
            else if (r.sum != expect[w]) {
                fprintf(stderr, "kvm_md_bench: checksum mismatch %s/%s: %016" PRIx64 " != %016" PRIx64 "\n",
                        wl_names[w], a->name, r.sum, expect[w]);
                return 1;
            }
        }
        if (have[w]) printf("META checksum_%s %016" PRIx64 "\n", wl_names[w], expect[w]);
    }
    for (int round = 0; round < rounds; ++round) {
        for (int w = 0; w < W_COUNT; ++w) {
            int64_t wn = n / wl_arms[w].div;
            if (!wl_on(w)) continue;
            fprintf(stderr, "  round %d/%d guest/SIP %s (%" PRId64 " iterations/arm)\n",
                    round + 1, rounds, wl_names[w], wn);
            for (int j = 0; j < wl_arms[w].n; ++j) {
                const Arm *a = &wl_arms[w].a[(j + round) % wl_arms[w].n];
                if (!arm_ok(a, kvm_ok)) continue;
                Result r = run_arm(w, a, wn);
                if (!is_floor(a) && r.sum != expect[w]) {
                    fprintf(stderr, "kvm_md_bench: checksum drift %s/%s\n", wl_names[w], a->name);
                    return 1;
                }
                emit(a->sip ? "sip" : "guest", wl_names[w], a->name, round, wn, wl_ops[w], r);
            }
        }
        for (int li = 0; li < linux_arm_count; ++li) {
            int l = (li + round) % linux_arm_count;
            if (getenv("KMD_NO_LINUX") || (getenv("KMD_ONLY") && *getenv("KMD_ONLY") &&
                                           strcmp(getenv("KMD_ONLY"), linux_arms[l].workload)))
                continue;
            int64_t ln = n / linux_arms[l].div;
            if (ln < 1) ln = 1;
            fprintf(stderr, "  round %d/%d Linux %s/%s (%" PRId64 " iterations)\n",
                    round + 1, rounds, linux_arms[l].workload, linux_arms[l].name, ln);
            Result r;
            const char *why = NULL;
            if (linux_run(l, ln, cpu0, cpu1, &r, &why)) {
                if (round == 0) printf("SKIP linux %s %s: %s\n", linux_arms[l].workload, linux_arms[l].name, why);
                continue;
            }
            if (round == 0 && why && *why) printf("META linux_note_%s %s\n", linux_arms[l].name, why);
            if (r.sum != linux_expect(l, ln)) {
                fprintf(stderr, "kvm_md_bench: linux arm %s checksum %016" PRIx64 " != %016" PRIx64 "\n",
                        linux_arms[l].name, r.sum, linux_expect(l, ln));
                return 1;
            }
            emit("linux", linux_arms[l].workload, linux_arms[l].name, round, ln, linux_arms[l].ops, r);
        }
    }
    if (kvm_ok) {
        t1_stop();
        if (pthread_join(th, NULL)) die("pthread_join");
        guest_close(&vmg);
    }
    free(sip_mem);
    munmap(aos.bytes, aos.size);
    return 0;
}
