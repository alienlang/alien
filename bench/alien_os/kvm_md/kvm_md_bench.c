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
 * Usage:
 *   kvm_md_bench AOS_ELF AOS_OFFSETS ROUNDS ITERS CPU0 CPU1 [--no-kvm]
 *   kvm_md_bench [--kernel ELF] [--offsets FILE] [--layout FILE] [--kvm-dev PATH]
 *                [--timeout 1..3600] [--io-case 0..3] [--cpu0 N] [--cpu1 N]
 *                probe|witness|verify|io_test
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
#include <stdbool.h>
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
#include "kvm_md_policy.h"
#pragma GCC push_options
#pragma GCC target("general-regs-only")
#include "kvm_md_c_kernel.h"
#pragma GCC pop_options
#include "kvm_md_host.h"

#ifdef KMD_HAVE_EMBEDDED_AOS
extern const uint8_t kmd_embedded_aos_start[], kmd_embedded_aos_end[];
extern const uint8_t kmd_embedded_offsets_start[], kmd_embedded_offsets_end[];
extern const struct kmd_aos_layout kmd_embedded_layout;
extern const uint8_t kmd_embedded_layout_end[];
#endif

#define KMD_ELF_MAX_PHDRS 64u
#define KMD_ELF_MAX_BYTES ((uint64_t)(G_AOS_HI - G_AOS))
#define KMD_OFFSETS_MAX_BYTES UINT64_C(65536)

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

extern const char kmd_kstart0[], kmd_kstart1[], kmd_sc0[], kmd_sc1[], kmd_exc0[], kmd_exc1[], kmd_compat_reject[];
extern const char kmd_witness_preflight[], kmd_fatal_nosmap[], kmd_io_test[];
extern const uint64_t kmd_exc_vectors0[32], kmd_exc_vectors1[32];
extern const char kmd_irq40_1[], kmd_irq41_1[], kmd_irq42_1[], kmd_irq_noinv_sample1[], kmd_spurious0[], kmd_spurious1[];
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
extern const char ku_probe_write_secret[], ku_probe_write_code[], ku_probe_nx[], ku_probe_sysret_clean[];
extern const char ku_probe_pf_zero[], ku_probe_ep_wrap[], ku_probe_smp[], ku_probe_respawn[], ku_probe_vio[];
extern const char ku_probe_flag_syscall[], ku_probe_flag_ud[], ku_probe_flag_ud_rip[];
extern const char ku_probe_flag_pf[], ku_probe_flag_pf_rip[], ku_probe_flag_df_guard[];
extern const char ku_probe_umip[], ku_probe_umip_sgdt[];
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
    uint64_t file_size;
    uint64_t entry;
    uint64_t rx_lo;
    uint64_t rx_pg_hi;
    uint64_t rw_lo;
    uint64_t elf_hash;
    uint64_t offsets_hash;
    uint64_t trap_off;
    uint64_t off[H_COUNT];
} AosImage;
static AosImage aos;
static pthread_t main_tid;
static int main_tid_set;
static volatile sig_atomic_t t1_stopping;
static volatile sig_atomic_t g_timed_out;
static int64_t global_deadline_ns;
static void kmd_cleanup_all(void);

static int kmd_is_main_thread(void) {
    return !main_tid_set || pthread_equal(pthread_self(), main_tid);
}

static _Noreturn void kmd_fail_exit(const char *msg) {
    fprintf(stderr, "kvm_md_bench: %s\n", msg);
    fflush(stderr);
    if (!kmd_is_main_thread()) _exit(1);
    kmd_cleanup_all();
    exit(1);
}

static _Noreturn void kmd_no_kvm_exit(const char *msg, int err) {
    if (err != 0)
        fprintf(stderr, "kvm_md_bench: %s: %s\n", msg, strerror(err));
    else
        fprintf(stderr, "kvm_md_bench: %s\n", msg);
    fflush(stderr);
    if (!kmd_is_main_thread()) _exit(KMD_EXIT_NO_KVM);
    kmd_cleanup_all();
    exit(KMD_EXIT_NO_KVM);
}

static _Noreturn void kmd_probe_skip(const char *msg) {
    printf("skip: %s\n", msg);
    int rc = fflush(stdout);
    if (!kmd_is_main_thread()) _exit(rc == EOF ? 1 : 0);
    kmd_cleanup_all();
    exit(rc == EOF ? 1 : 0);
}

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

/* Use subtraction for file and address intervals; no unchecked start+length in header parsing. */
static int extent(uint64_t start, uint64_t len, uint64_t lo, uint64_t hi) {
    return start >= lo && start <= hi && len <= hi - start;
}

static uint64_t align_up_page(uint64_t value) {
    return (value + UINT64_C(4095)) & ~UINT64_C(4095);
}

static int elf_header_ok(const Elf64_Ehdr *e, uint64_t header_bytes, int allow_dyn) {
    return !memcmp(e->e_ident, ELFMAG, SELFMAG) && e->e_ident[EI_CLASS] == ELFCLASS64 &&
           e->e_ident[EI_DATA] == ELFDATA2LSB && e->e_ident[EI_VERSION] == EV_CURRENT &&
           e->e_version == EV_CURRENT &&
           (e->e_type == ET_EXEC || (allow_dyn && e->e_type == ET_DYN)) &&
           e->e_machine == EM_X86_64 && !e->e_flags && e->e_ehsize == sizeof(*e) &&
           e->e_phentsize == sizeof(Elf64_Phdr) && e->e_phnum &&
           (e->e_phoff % _Alignof(Elf64_Phdr)) == 0 &&
           extent(e->e_phoff, e->e_phnum * sizeof(Elf64_Phdr), sizeof(*e), header_bytes);
}

static int elf_load_ok(const Elf64_Phdr *p, uint64_t file_bytes, uint64_t lo, uint64_t hi) {
    return p->p_type == PT_LOAD && (p->p_flags & PF_R) && !(p->p_flags & ~(PF_R | PF_W | PF_X)) &&
           (p->p_flags & (PF_W | PF_X)) != (PF_W | PF_X) &&
           p->p_align >= 4096 && (p->p_align & (p->p_align - 1)) == 0 &&
           !((p->p_vaddr ^ p->p_offset) & 4095) && p->p_filesz <= p->p_memsz &&
           extent(p->p_offset, p->p_filesz, 0, file_bytes) && extent(p->p_vaddr, p->p_memsz, lo, hi);
}

/* Accept the exact packed image structure: one offset-zero RX load and one empty RW load. */
static int aos_headers_ok(const Elf64_Ehdr *e, const Elf64_Phdr p[2], uint64_t size) {
    if (!elf_header_ok(e, size, 0) || e->e_phnum != 2 || e->e_phoff != sizeof(*e) ||
        !elf_load_ok(p, size, G_IMG_LO, G_IMG_LO + (G_AOS_HI - G_AOS)) ||
        !elf_load_ok(p + 1, size, G_IMG_LO, G_IMG_LO + (G_AOS_HI - G_AOS))) return 0;
    uint64_t header_end = sizeof(*e) + 2 * sizeof(*p);
    uint64_t padded = (p->p_filesz + 4095) & ~UINT64_C(4095);
    return p->p_flags == (PF_R | PF_X) && p->p_align == 4096 && !p->p_offset && p->p_vaddr == G_IMG_LO &&
           p->p_paddr == p->p_vaddr && p->p_filesz == p->p_memsz && p->p_filesz > header_end &&
           extent(e->e_entry, 1, G_IMG_LO + header_end, G_IMG_LO + p->p_filesz) &&
           p[1].p_flags == (PF_R | PF_W) && p[1].p_align == 4096 && !p[1].p_filesz && !p[1].p_memsz &&
           p[1].p_offset == padded && p[1].p_vaddr == G_IMG_LO + padded && p[1].p_paddr == p[1].p_vaddr &&
           size == padded;
}

/* ---- Pre-/dev/kvm validate-then-copy ELF64 loader ---- */
struct kmd_elf_span {
    uint64_t lo, hi, file_hi, pg_lo, pg_hi, off;
    uint32_t flags;
};

struct kmd_elf_meta {
    uint64_t entry, rx_lo, rx_filesz, rx_pg_hi, rw_lo, file_size;
};

static bool kmd_elf_validate_buf(const uint8_t *buf, size_t size, struct kmd_elf_meta *meta, const char **err) {
    if (!buf || size < sizeof(Elf64_Ehdr) || size > KMD_ELF_MAX_BYTES) {
        *err = "kernel image is empty or outside plausible ELF64 size";
        return false;
    }
    Elf64_Ehdr eh;
    memcpy(&eh, buf, sizeof(eh));
    if (memcmp(eh.e_ident, ELFMAG, SELFMAG) != 0 || eh.e_ident[EI_CLASS] != ELFCLASS64 ||
        eh.e_ident[EI_DATA] != ELFDATA2LSB || eh.e_ident[EI_VERSION] != EV_CURRENT ||
        eh.e_version != EV_CURRENT || eh.e_type != ET_EXEC || eh.e_machine != EM_X86_64 ||
        eh.e_flags != 0 || eh.e_ehsize != sizeof(Elf64_Ehdr) || eh.e_phentsize != sizeof(Elf64_Phdr)) {
        *err = "invalid ELF64 header (expected ELF64 LSB x86-64 ET_EXEC)";
        return false;
    }
    if (eh.e_phnum == 0 || eh.e_phnum > KMD_ELF_MAX_PHDRS) {
        *err = "bad ELF64 program header count";
        return false;
    }
    const uint64_t ph_bytes = (uint64_t)eh.e_phnum * (uint64_t)sizeof(Elf64_Phdr);
    if (eh.e_phoff < sizeof(eh) || (eh.e_phoff % _Alignof(Elf64_Phdr)) != 0 ||
        eh.e_phoff > size || ph_bytes > size - eh.e_phoff) {
        *err = "ELF64 program header table out of bounds";
        return false;
    }

    struct kmd_elf_span spans[KMD_ELF_MAX_PHDRS];
    size_t nspans = 0, rx_idx = 0, rw_idx = 0;
    unsigned rx_count = 0, rw_count = 0;
    bool entry_covered = false;
    const uint64_t aos_window_hi = (uint64_t)G_IMG_LO + (uint64_t)(G_AOS_HI - G_AOS);

    for (uint16_t i = 0; i < eh.e_phnum; ++i) {
        Elf64_Phdr ph;
        memcpy(&ph, buf + eh.e_phoff + (uint64_t)i * sizeof(Elf64_Phdr), sizeof(ph));
        if (ph.p_offset > size || ph.p_filesz > size - ph.p_offset) {
            *err = "ELF64 phdr file span out of bounds";
            return false;
        }
        if (ph.p_type == PT_INTERP || ph.p_type == PT_DYNAMIC ||
            ph.p_type == PT_TLS || ph.p_type == PT_SHLIB) {
            *err = "unexpected PT_INTERP/PT_DYNAMIC/PT_TLS segment";
            return false;
        }
        if (ph.p_type != PT_LOAD) continue;
        if (ph.p_filesz > ph.p_memsz) {
            *err = "PT_LOAD filesz > memsz";
            return false;
        }
        if ((ph.p_flags & ~(uint32_t)(PF_R | PF_W | PF_X)) != 0u) {
            *err = "PT_LOAD has unsupported p_flags bits";
            return false;
        }
        if ((ph.p_flags & (PF_W | PF_X)) == (PF_W | PF_X)) {
            *err = "W+X PT_LOAD segment";
            return false;
        }
        if ((ph.p_flags & PF_R) == 0u) {
            *err = "PT_LOAD without PF_R";
            return false;
        }
        if (ph.p_align < 4096u || (ph.p_align & (ph.p_align - 1u)) != 0u) {
            *err = "PT_LOAD p_align is not a power of two >= 4096";
            return false;
        }
        if (((ph.p_offset ^ ph.p_vaddr) & (ph.p_align - 1u)) != 0u) {
            *err = "PT_LOAD p_offset not congruent to p_vaddr modulo p_align";
            return false;
        }
        const uint64_t addr = ph.p_paddr;
        if (ph.p_vaddr != addr) {
            *err = "PT_LOAD not identity-linked (p_vaddr != p_paddr)";
            return false;
        }
        if (addr < 4096u) {
            *err = "PT_LOAD below page 0x1000";
            return false;
        }
        if (addr >= (uint64_t)G_MEM_SIZE || ph.p_memsz > (uint64_t)G_MEM_SIZE - addr) {
            *err = "PT_LOAD out of guest RAM";
            return false;
        }
        if (addr < (uint64_t)G_IMG_LO) {
            *err = "PT_LOAD overlaps reserved low control/kernel pages";
            return false;
        }
        const uint64_t end = addr + ph.p_memsz;
        if (end > aos_window_hi) {
            *err = "PT_LOAD overlaps reserved high/pool region";
            return false;
        }
        const uint64_t pg_lo = addr & ~UINT64_C(4095);
        const uint64_t pg_hi = (end == addr) ? (pg_lo + UINT64_C(4096)) : align_up_page(end);
        for (size_t j = 0; j < nspans; ++j) {
            const struct kmd_elf_span *prev = &spans[j];
            if ((addr < prev->hi && prev->lo < end) ||
                (end == addr && prev->lo <= addr && addr < prev->hi) ||
                (prev->hi == prev->lo && addr <= prev->lo && prev->lo < end)) {
                *err = "overlapping PT_LOAD segments";
                return false;
            }
            if (pg_lo < prev->pg_hi && prev->pg_lo < pg_hi &&
                ((ph.p_flags ^ prev->flags) & (PF_W | PF_X)) != 0u) {
                *err = "PT_LOAD segments with conflicting W/X share a 4 KiB page";
                return false;
            }
        }
        spans[nspans] = (struct kmd_elf_span){
            .lo = addr,
            .hi = end,
            .file_hi = addr + ph.p_filesz,
            .pg_lo = pg_lo,
            .pg_hi = pg_hi,
            .off = ph.p_offset,
            .flags = ph.p_flags,
        };
        if (ph.p_flags == (PF_R | PF_X)) {
            rx_idx = nspans;
            ++rx_count;
            if (eh.e_entry >= addr && eh.e_entry < addr + ph.p_filesz)
                entry_covered = true;
        } else if (ph.p_flags == (PF_R | PF_W)) {
            rw_idx = nspans;
            ++rw_count;
        } else {
            *err = "PT_LOAD has unexpected permission combination";
            return false;
        }
        ++nspans;
    }

    if (!entry_covered) {
        *err = "entry point not covered by file-backed executable PT_LOAD";
        return false;
    }
    const uint64_t header_end = sizeof(Elf64_Ehdr) + 2u * sizeof(Elf64_Phdr);
    if (eh.e_entry < (uint64_t)G_IMG_LO + header_end) {
        *err = "entry point inside ELF header";
        return false;
    }
    if (eh.e_phnum != 2u || eh.e_phoff != sizeof(Elf64_Ehdr) || rx_count != 1u || rw_count != 1u || nspans != 2u) {
        *err = "invalid K3 RX/RW PT_LOAD segment layout";
        return false;
    }
    const struct kmd_elf_span *rx = &spans[rx_idx];
    const struct kmd_elf_span *rw = &spans[rw_idx];
    const uint64_t rx_filesz = rx->file_hi - rx->lo;
    const uint64_t padded = align_up_page(rx_filesz);
    if (rx->off != 0 || rx->lo != (uint64_t)G_IMG_LO || rx->file_hi != rx->hi || rx_filesz <= header_end ||
        rw->file_hi != rw->lo || rw->hi != rw->lo || rw->off != padded || rw->lo != (uint64_t)G_IMG_LO + padded ||
        size != padded) {
        *err = "invalid K3 RX/RW PT_LOAD segment layout";
        return false;
    }
    if (meta) {
        meta->entry = eh.e_entry;
        meta->rx_lo = rx->lo;
        meta->rx_filesz = rx_filesz;
        meta->rx_pg_hi = rx->pg_hi;
        meta->rw_lo = rw->lo;
        meta->file_size = size;
    }
    return true;
}

/* Read a regular file completely using O_NONBLOCK so FIFOs fail closed without blocking open(). */
static bool kmd_read_regular_file(const char *path, size_t min_sz, size_t max_sz,
                                  uint8_t **out_buf, size_t *out_sz, const char **err) {
    *out_buf = NULL;
    *out_sz = 0;
    const int fd = open(path, O_RDONLY | O_CLOEXEC | O_NONBLOCK);
    if (fd < 0) {
        *err = "cannot open file";
        return false;
    }
    struct stat st;
    if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) ||
        st.st_size < (off_t)min_sz || (uint64_t)st.st_size > (uint64_t)max_sz) {
        close(fd);
        *err = "not a regular file of a plausible size";
        return false;
    }
    const size_t size = (size_t)st.st_size;
    uint8_t *buf = malloc(size > 0 ? size : 1u);
    if (!buf) {
        close(fd);
        *err = "cannot allocate host buffer";
        return false;
    }
    size_t done = 0;
    while (done < size) {
        const ssize_t n = read(fd, buf + done, size - done);
        if (n < 0) {
            if (errno == EINTR) continue;
            free(buf);
            close(fd);
            *err = "read error on file";
            return false;
        }
        if (n == 0) break;
        done += (size_t)n;
    }
    unsigned char extra = 0;
    ssize_t tail;
    do {
        tail = read(fd, &extra, 1);
    } while (tail < 0 && errno == EINTR);
    close(fd);
    if (done != size || tail != 0) {
        free(buf);
        *err = "short or concurrent-growth read on file";
        return false;
    }
    *out_buf = buf;
    *out_sz = size;
    return true;
}

/* Bind unique, strictly ordered routine offsets inside the RX segment [0, aos.size), with
 * entry < off < trap_off < aos.size (where "end" records the rt_prim_oob trap entry). */
static int load_offsets_buf(const uint8_t *buf, size_t len, uint64_t entry) {
    if (!buf || len == 0 || entry >= aos.size) return -1;
    uint64_t previous = entry;
    unsigned found = 0;
    size_t pos = 0;
    while (pos < len) {
        const uint8_t *nl = memchr(buf + pos, '\n', len - pos);
        if (!nl) return -1;
        const size_t llen = (size_t)(nl - (buf + pos));
        if (llen == 0 || llen >= 191u) return -1;
        char line[192];
        memcpy(line, buf + pos, llen);
        line[llen] = '\0';
        pos += llen + 1u;
        char *num = strchr(line, ' ');
        if (!num || num == line) return -1;
        *num++ = '\0';
        uint64_t off = 0;
        if (!kmd_parse_u64_range(num, 0u, UINT64_MAX, &off) || off <= previous || off >= aos.size) return -1;
        if (!strcmp(line, "end")) {
            if (found != (1u << H_COUNT) - 1 || pos != len) return -1;
            aos.trap_off = off;
            return 0;
        }
        previous = off;
        for (int h = 0; h < H_COUNT; ++h)
            if (!strcmp(line, aos_names[h])) {
                if (found & (1u << h)) return -1;
                aos.off[h] = off;
                found |= 1u << h;
            }
    }
    return -1;
}

/* Validate and snapshot the Alien-S guest ELF, offsets, and optional/embedded layout BEFORE opening /dev/kvm. */
static void load_aos_pre_kvm(const char *elf_path, const char *offsets_path, const char *layout_path) {
    const char *err = NULL;
    uint8_t *elf_owned = NULL, *off_owned = NULL, *lay_owned = NULL;
    const uint8_t *elf_buf = NULL, *off_buf = NULL;
    size_t elf_sz = 0, off_sz = 0;
    const struct kmd_aos_layout *check_layout = NULL;
    struct kmd_aos_layout file_layout;

    if (elf_path != NULL) {
        if (!kmd_read_regular_file(elf_path, sizeof(Elf64_Ehdr), KMD_ELF_MAX_BYTES, &elf_owned, &elf_sz, &err))
            goto fail;
        elf_buf = elf_owned;
    } else {
#ifdef KMD_HAVE_EMBEDDED_AOS
        const uintptr_t s = (uintptr_t)kmd_embedded_aos_start, e = (uintptr_t)kmd_embedded_aos_end;
        const uintptr_t ls = (uintptr_t)&kmd_embedded_layout, le = (uintptr_t)kmd_embedded_layout_end;
        if (e <= s || le <= ls || le - ls != sizeof(struct kmd_aos_layout)) {
            err = "embedded guest ELF or layout metadata size mismatch";
            goto fail;
        }
        elf_buf = kmd_embedded_aos_start;
        elf_sz = (size_t)(e - s);
        check_layout = &kmd_embedded_layout;
#else
        err = "no kernel image specified and binary was built without embedded AOS image";
        goto fail;
#endif
    }

    struct kmd_elf_meta meta;
    if (!kmd_elf_validate_buf(elf_buf, elf_sz, &meta, &err)) goto fail;

    if (offsets_path != NULL) {
        if (!kmd_read_regular_file(offsets_path, 8u, KMD_OFFSETS_MAX_BYTES, &off_owned, &off_sz, &err))
            goto fail;
        off_buf = off_owned;
    } else {
#ifdef KMD_HAVE_EMBEDDED_AOS
        const uintptr_t s = (uintptr_t)kmd_embedded_offsets_start, e = (uintptr_t)kmd_embedded_offsets_end;
        if (e <= s) {
            err = "embedded offsets table is empty";
            goto fail;
        }
        off_buf = kmd_embedded_offsets_start;
        off_sz = (size_t)(e - s);
#else
        err = "no offsets file specified";
        goto fail;
#endif
    }

    if (layout_path != NULL) {
        size_t lay_sz = 0;
        if (!kmd_read_regular_file(layout_path, sizeof(struct kmd_aos_layout), sizeof(struct kmd_aos_layout),
                                   &lay_owned, &lay_sz, &err) || lay_sz != sizeof(struct kmd_aos_layout)) {
            err = "invalid guest layout metadata header or size";
            goto fail;
        }
        memcpy(&file_layout, lay_owned, sizeof(file_layout));
        check_layout = &file_layout;
    }

    memset(&aos, 0, sizeof aos);
    aos.size = (size_t)meta.rx_filesz;
    aos.file_size = meta.file_size;
    aos.entry = meta.entry;
    aos.rx_lo = meta.rx_lo;
    aos.rx_pg_hi = meta.rx_pg_hi;
    aos.rw_lo = meta.rw_lo;
    aos.elf_hash = kmd_fnv1a64(elf_buf, elf_sz);
    aos.offsets_hash = kmd_fnv1a64(off_buf, off_sz);
    if (load_offsets_buf(off_buf, off_sz, meta.entry - (uint64_t)G_IMG_LO) != 0) {
        err = "invalid Alien-S handler offsets";
        goto fail;
    }
    if (check_layout != NULL &&
        !kmd_layout_matches(check_layout, meta.entry, meta.rx_lo, meta.rx_filesz, meta.rx_pg_hi,
                            meta.rw_lo, meta.file_size, aos.trap_off, aos.elf_hash, aos.offsets_hash)) {
        err = "invalid guest layout metadata header or parity mismatch";
        goto fail;
    }

    aos.bytes = mmap(NULL, aos.size, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    if (aos.bytes == MAP_FAILED) {
        aos.bytes = NULL;
        free(lay_owned), free(off_owned), free(elf_owned);
        die("mmap Alien-S image");
    }
    memcpy(aos.bytes, elf_buf, aos.size);
    if (mprotect(aos.bytes, aos.size, PROT_READ | PROT_EXEC)) {
        free(lay_owned), free(off_owned), free(elf_owned);
        die("mprotect Alien-S image");
    }
    free(lay_owned), free(off_owned), free(elf_owned);
    return;

fail:
    free(lay_owned), free(off_owned), free(elf_owned);
    fprintf(stderr, "kvm_md_bench: cannot load ELF64 guest kernel: %s\n", err ? err : "invalid ELF64 image");
    kmd_cleanup_all();
    exit(1);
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
#define CODE_PTE(f) (FRAME(f) | PTE_USER_CODE)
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
        kmd_cleanup_all();
        exit(1);
    }
    if (kmd_publish_respawn(m, m + PT_B))
        kmd_fail_exit("initial domain B publication refused");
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
    int pcid, invpcid, smep, smap, umip;
    int open_errno;
} VM;
static VM vmg = {.kvm = -1, .vm = -1, .vcpu = {-1, -1}};
static const char *kvm_skip_reason;
static int single_vcpu;
static pthread_t t1_thread;
static int t1_started;

static int env_one(const char *name) {
    const char *val = getenv(name);
    return val && !strcmp(val, "1");
}

static bool is_no_kvm_open_errno(int err) {
    return err == ENOENT || err == ENODEV || err == ENXIO ||
           err == EACCES || err == EPERM || err == EISDIR || err == ENOTDIR;
}

static bool is_no_kvm_vm_errno(int err) {
    return err == ENODEV || err == ENXIO || err == EACCES || err == EPERM;
}

static void guest_close(VM *g) {
    sigset_t alrm, prev_alrm;
    int alrm_blocked = 0;
    if (g == &vmg) {
        alarm(0);
        sigemptyset(&alrm);
        sigaddset(&alrm, SIGALRM);
        sigaddset(&alrm, SIGUSR1);
        if (pthread_sigmask(SIG_BLOCK, &alrm, &prev_alrm) == 0) alrm_blocked = 1;
    }
    for (int c = 0; c < 2; ++c) {
        struct kvm_run *run = __atomic_exchange_n(&g->run[c], NULL, __ATOMIC_ACQ_REL);
        if (run && run != MAP_FAILED && g->run_size > 0) munmap(run, g->run_size);
        if (g->vcpu[c] >= 0) close(g->vcpu[c]);
        g->vcpu[c] = -1;
    }
    if (alrm_blocked) (void)pthread_sigmask(SIG_SETMASK, &prev_alrm, NULL);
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
    kmd_fail_exit("KVM_GET_SUPPORTED_CPUID exceeds 4096 entries");
}

static void set_gate(uint8_t *idt, int v, uint64_t h) {
    uint64_t ist = v == 2 ? 1 : v == 8 ? 2 : v == 18 ? 3 : 0;
    uint64_t lo = (h & 0xffff) | (UINT64_C(0x08) << 16) | (ist << 32) | (UINT64_C(0x8e) << 40) |
                  (((h >> 16) & 0xffff) << 48);
    p64(idt, 16 * (uint64_t)v, lo);
    p64(idt, 16 * (uint64_t)v + 8, h >> 32);
}

#define K_RW (PTE_P | PTE_W | PTE_G | PTE_NX)
#define K_RX (PTE_P | PTE_G)
#define K_RO (PTE_P | PTE_G | PTE_NX)
#define K_2M (1u << 21)
#define LOW_PT_COUNT (G_AOS_HI / K_2M)
#define POOL_PT (G_KPT + LOW_PT_COUNT * 4096)

_Static_assert(POOL_PT + 4096 <= G_IST0_LO && G_KPT >= G_VQ + LEN_VQ, "kernel PTs overlap guest state");
_Static_assert((G_POOL & (K_2M - 1)) == 0 && G_AOS_HI <= G_POOL, "pool and image PTs must be disjoint");

/* Unmapped 4 KiB low-end guard pages: at G_KSTACK{0,1}_GUARD (below G_KSTACK*) and below each IST1..IST3. */
static int is_stack_guard(uint64_t pa) {
    for (int c = 0; c < 2; ++c) {
        uint64_t g0 = c ? G_KSTACK1_GUARD : G_KSTACK0_GUARD;
        for (int i = 0; i <= 3; ++i)
            if (pa == g0 - (uint64_t)i * G_IST_STRIDE) return 1;
    }
    return 0;
}

/* Zero every allocated table. Split identity mappings at NULL, stack guards, the images and pool code aliases. */
static void guest_paging(uint8_t *m) {
    memset(m + G_PML4_BOOT, 0, 4 * 4096);
    memset(m + G_KPT, 0, (LOW_PT_COUNT + 1) * 4096);
    for (uint64_t i = 0; i < G_MEM_SIZE; i += K_2M) {
        uint64_t pde = G_KPD + 8 * (i >> 21);
        if (i < G_AOS_HI || i == G_POOL) {
            uint64_t pt = i == G_POOL ? POOL_PT : G_KPT + (i >> 21) * 4096;
            p64(m, pde, pt | PTE_P | PTE_W);
            for (uint64_t off = 0; off < K_2M; off += 4096) {
                uint64_t pa = i + off;
                if (pa && !is_stack_guard(pa) && (pa < G_IMG_LO || pa >= G_AOS_HI))
                    p64(m, pt + 8 * (off >> 12), pa | (pa == FRAME(F_CODE0) || pa == FRAME(F_CODE1) ? K_RO : K_RW));
            }
        } else p64(m, pde, i | K_RW | PTE_PS);
    }
    uint64_t mmio = K_RW | PTE_PS | PTE_PWT | PTE_PCD;
    p64(m, G_HIPD + 8 * ((G_VIRTIO >> 21) & 511), G_VIRTIO | mmio);
    p64(m, G_HIPD + 8 * ((G_LAPIC >> 21) & 511), G_LAPIC | mmio);
    p64(m, G_PML4_BOOT, G_PDPT_BOOT | PTE_P | PTE_W);
    p64(m, G_PDPT_BOOT, G_KPD | PTE_P | PTE_W);
    p64(m, G_PDPT_BOOT + 24, G_HIPD | PTE_P | PTE_W);
}

/* Set per-vCPU GDT, TSS (normal and emergency stacks with guard pages), and IDT. */
static void guest_static(uint8_t *m) {
    guest_paging(m);
    for (int c = 0; c < 2; ++c) {
        uint64_t gdt = c ? G_GDT1 : G_GDT0, tss = c ? G_TSS1 : G_TSS0, lim = 103;
        p64(m, gdt + 8, UINT64_C(0x00af9b000000ffff));  /* 0x08 kernel code64 */
        p64(m, gdt + 16, UINT64_C(0x00cf93000000ffff)); /* 0x10 kernel data */
        p64(m, gdt + 24, 0); /* STAR's base index is not a present compatibility-mode code segment. */
        p64(m, gdt + 32, UINT64_C(0x00cff3000000ffff)); /* 0x20 user data */
        p64(m, gdt + 40, UINT64_C(0x00affb000000ffff)); /* 0x28 user code64 */
        p64(m, gdt + 48, (lim & 0xffff) | ((tss & 0xffffff) << 16) | (UINT64_C(0x89) << 40) |
                             (((tss >> 24) & 0xff) << 56));
        p64(m, gdt + 56, tss >> 32);
        p64(m, tss + 4, c ? G_KSTACK1 : G_KSTACK0);
        for (int i = 0; i < 3; ++i)
            p64(m, tss + 36 + 8 * (uint64_t)i, (c ? G_IST1 : G_IST0) - G_IST_STRIDE * (uint64_t)i);
        p16(m, tss + 102, 104);
        uint8_t *idt = m + (c ? G_IDT1 : G_IDT0);
        const uint64_t *vecs = c ? kmd_exc_vectors1 : kmd_exc_vectors0;
        uint64_t spur = (uint64_t)(uintptr_t)(c ? kmd_spurious1 : kmd_spurious0);
        for (int v = 0; v < 256; ++v) set_gate(idt, v, v < 32 ? vecs[v] : spur);
        idt[16 * 3 + 5] = 0xee; /* #BP: DPL 3 so Ring-3 int3 reaches the handler (the exception floor) */
        if (c) {
            set_gate(idt, IPI_TLB, (uint64_t)(uintptr_t)kmd_irq40_1);
            set_gate(idt, IPI_SMP, (uint64_t)(uintptr_t)kmd_irq41_1);
            /* IPI_TLB_NOINV stays bound to kmd_spurious1 except during the explicit P_NOINV probe. */
        }
    }
}

/* One slot per image page: reject even byte-disjoint segments that share a page. */
static int map_image(uint8_t *m, uint64_t addr, uint64_t len, uint64_t flags) {
    if (!len || !extent(addr, len, G_IMG_LO, G_AOS_HI)) return -1;
    uint64_t page = addr & ~UINT64_C(4095);
    for (; page < addr + len; page += 4096) {
        uint64_t slot = G_KPT + 8 * (page >> 12);
        if (g64(m, slot)) return -1;
        p64(m, slot, page | flags);
    }
    return 0;
}

extern const Elf64_Ehdr __ehdr_start;
static int guest_image(uint8_t *m) {
    const Elf64_Ehdr *eh = &__ehdr_start;
    struct stat st;
    if (stat("/proc/self/exe", &st) || st.st_size < 4096 || !elf_header_ok(eh, 4096, 1)) return -1;
    const Elf64_Phdr *ph = (const Elf64_Phdr *)((const char *)eh + eh->e_phoff);
    uint8_t seen[(G_IMG_HI - G_IMG_LO) / 4096] = {0};
    int seen_ehdr_load = 0;
    for (int i = 0; i < eh->e_phnum; ++i) {
        const Elf64_Phdr *p = &ph[i];
        if (p->p_type != PT_LOAD) continue;
        if (!elf_load_ok(p, (uint64_t)st.st_size, G_IMG_LO, G_IMG_HI) || !p->p_memsz) return -1;
        if (p->p_offset == 0) {
            if ((uintptr_t)eh != p->p_vaddr) return -1; /* require zero load bias (ET_EXEC or fixed-base ET_DYN) */
            seen_ehdr_load = 1;
        }
        uint64_t page = p->p_vaddr & ~UINT64_C(4095);
        for (; page < p->p_vaddr + p->p_memsz; page += 4096) {
            uint64_t idx = (page - G_IMG_LO) >> 12;
            if (seen[idx]) return -1; /* reject even unmapped RW segments that share a page with RX/RO */
            seen[idx] = 1;
        }
        /* Guest stubs and C handlers reference zero host RW data/GOT/BSS: leave PF_W segments unmapped so
         * any accidental reference traps immediately in Ring 0. Map and copy only RX and RO segments. */
        if (!(p->p_flags & PF_W)) {
            if (map_image(m, p->p_vaddr, p->p_memsz, (p->p_flags & PF_X) ? K_RX : K_RO)) return -1;
            memcpy(m + p->p_vaddr, (const void *)(uintptr_t)p->p_vaddr, p->p_filesz);
        }
    }
    if (!seen_ehdr_load) return -1;
    for (int h = 0; h < H_COUNT; ++h) {
        uint64_t at = (uintptr_t)c_fns[h];
        if (!extent(at, 1, G_IMG_LO, G_IMG_HI) || (g64(m, G_KPT + 8 * (at >> 12)) & (PTE_P | PTE_W | PTE_NX)) != PTE_P)
            return -1;
    }
    const void *const stubs[] = {kmd_kstart0, kmd_kstart1, kmd_sc0, kmd_sc1, kmd_exc0, kmd_exc1, kmd_irq40_1,
                                 kmd_irq41_1, kmd_irq42_1, kmd_irq_noinv_sample1, kmd_spurious0, kmd_spurious1,
                                 kmd_pollsrv1, kmd_compat_reject, kmd_witness_preflight, kmd_fatal_nosmap, kmd_io_test};
    for (unsigned s = 0; s < sizeof stubs / sizeof *stubs; ++s) {
        uint64_t at = (uintptr_t)stubs[s];
        if (!extent(at, 1, G_IMG_LO, G_IMG_HI) || (g64(m, G_KPT + 8 * (at >> 12)) & (PTE_P | PTE_W | PTE_NX)) != PTE_P)
            return -1;
    }
    for (int v = 0; v < 32; ++v) {
        uint64_t a0 = kmd_exc_vectors0[v], a1 = kmd_exc_vectors1[v];
        if (!extent(a0, 4, G_IMG_LO, G_IMG_HI) || !extent(a1, 4, G_IMG_LO, G_IMG_HI) ||
            (g64(m, G_KPT + 8 * (a0 >> 12)) & (PTE_P | PTE_W | PTE_NX)) != PTE_P ||
            (g64(m, G_KPT + 8 * (a1 >> 12)) & (PTE_P | PTE_W | PTE_NX)) != PTE_P)
            return -1;
    }
    memcpy(m + G_AOS, aos.bytes, aos.size);
    return map_image(m, G_AOS, aos.size, K_RX);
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

static uint64_t expected_cr4(const VM *g, int pcid) {
    return (1u << 5) | (1u << 7) | (1u << 9) | (1u << 10) | (1u << 18) | KMD_CR4_SMEP | KMD_CR4_SMAP |
           (g->umip ? KMD_CR4_UMIP : 0u) | (pcid ? (1u << 17) : 0u);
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
    /* PAE, PGE, OSFXSR, OSXMMEXCPT, OSXSAVE, SMEP, SMAP, conditional UMIP, and optional PCIDE. */
    uint64_t cr4 = expected_cr4(g, pcid);
    uint64_t cr0 = 0x8005003b; /* PG, AM, WP, NE, ET, TS, MP, PE: TS prevents vector-state sharing. */
    uint64_t efer = (1u << 0) | (1u << 8) | (1u << 10) | (1u << 11); /* SCE, LME, LMA, NXE */
    sr.cr4 = cr4, sr.cr0 = cr0, sr.efer = efer;
    if (ioctl(g->vcpu[c], KVM_SET_SREGS, &sr) || ioctl(g->vcpu[c], KVM_GET_SREGS, &sr)) die("KVM vCPU paging state");
    if ((sr.cr0 & cr0) != cr0 || sr.cr4 != cr4 || (sr.efer & efer) != efer)
        kmd_fail_exit("KVM did not install the required paging protections");
}

/* Attest live CR0/CR4/EFER/IDT/segment state and all 7 SYSCALL/SYSENTER MSRs via KVM_GET_SREGS/KVM_GET_MSRS. */
static void verify_vcpu_sregs_and_msrs(VM *g, int c, int pcid) {
    struct kvm_sregs sr;
    if (ioctl(g->vcpu[c], KVM_GET_SREGS, &sr)) die("KVM_GET_SREGS");
    const uint64_t cr0 = 0x8005003b;
    const uint64_t cr4 = expected_cr4(g, pcid);
    const uint64_t efer = (1u << 0) | (1u << 8) | (1u << 10) | (1u << 11);
    if ((sr.cr0 & cr0) != cr0 || sr.cr4 != cr4 || (sr.efer & efer) != efer ||
        sr.idt.base != (uint64_t)(c ? G_IDT1 : G_IDT0) || sr.idt.limit != 256 * 16 - 1 ||
        sr.cs.selector != 0x08 || sr.ss.selector != 0x10)
        kmd_fail_exit("vCPU SREGS attestation mismatch");

    static const uint32_t indices[7] = {
        KMD_MSR_STAR, KMD_MSR_LSTAR, KMD_MSR_CSTAR, KMD_MSR_FMASK,
        KMD_MSR_SYSENTER_CS, KMD_MSR_SYSENTER_ESP, KMD_MSR_SYSENTER_EIP,
    };
    struct {
        struct kvm_msrs hdr;
        struct kvm_msr_entry entries[7];
    } req;
    memset(&req, 0, sizeof req);
    req.hdr.nmsrs = 7;
    for (unsigned i = 0; i < 7; ++i) {
        req.entries[i].index = indices[i];
        req.entries[i].data = ~UINT64_C(0);
    }
    int n = ioctl(g->vcpu[c], KVM_GET_MSRS, &req.hdr);
    if (n != 7) kmd_fail_exit("KVM_GET_MSRS returned incomplete SYSCALL/SYSENTER MSR set");
    const uint64_t want_star = (UINT64_C(0x1b) << 48) | (UINT64_C(0x08) << 32);
    const uint64_t want_lstar = (uint64_t)(uintptr_t)(c ? kmd_sc1 : kmd_sc0);
    const uint64_t want_cstar = (uint64_t)(uintptr_t)kmd_compat_reject;
    if (req.entries[0].data != want_star || req.entries[1].data != want_lstar ||
        req.entries[2].data != want_cstar || req.entries[3].data != SFMASK ||
        req.entries[4].data != 0 || req.entries[5].data != 0 || req.entries[6].data != 0)
        kmd_fail_exit("vCPU SYSCALL/SYSENTER MSR attestation mismatch");
}

static int vcpu_setup(VM *g, int c, struct kvm_cpuid2 *cpuid, uint64_t xcr0) {
    g->vcpu[c] = ioctl(g->vm, KVM_CREATE_VCPU, c);
    if (g->vcpu[c] < 0) return kvm_skip_reason = "KVM_CREATE_VCPU failed", -1;
    int msz = ioctl(g->kvm, KVM_GET_VCPU_MMAP_SIZE, 0);
    if (msz <= 0 || (size_t)msz < sizeof(*g->run[c])) die("KVM_GET_VCPU_MMAP_SIZE");
    g->run_size = (size_t)msz;
    struct kvm_run *run = mmap(NULL, g->run_size, PROT_READ | PROT_WRITE, MAP_SHARED, g->vcpu[c], 0);
    if (run == MAP_FAILED) die("mmap kvm_run");
    __atomic_store_n(&g->run[c], run, __ATOMIC_RELEASE);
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
        set_msr(g->vcpu[c], 0xc0000083, (uintptr_t)kmd_compat_reject) || set_msr(g->vcpu[c], 0xc0000084, SFMASK) ||
        set_msr(g->vcpu[c], KMD_MSR_SYSENTER_CS, 0) || set_msr(g->vcpu[c], KMD_MSR_SYSENTER_ESP, 0) ||
        set_msr(g->vcpu[c], KMD_MSR_SYSENTER_EIP, 0))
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

static void kmd_set_vcpu_sigmask(int vcpu_fd) {
    sigset_t kicks, cur;
    sigemptyset(&kicks);
    sigaddset(&kicks, SIGUSR1);
    int mask_err = pthread_sigmask(SIG_SETMASK, NULL, &cur);
    if (mask_err) {
        errno = mask_err;
        die("pthread_sigmask query");
    }
    sigdelset(&cur, SIGUSR1);
    _Static_assert(sizeof(sigset_t) >= 8, "sigset_t >= 8 bytes");
    union {
        struct kvm_signal_mask sm;
        uint8_t raw[sizeof(struct kvm_signal_mask) + 8];
    } smbuf;
    memset(&smbuf, 0, sizeof smbuf);
    smbuf.sm.len = 8;
    memcpy(smbuf.sm.sigset, &cur, 8);
    if (ioctl(vcpu_fd, KVM_SET_SIGNAL_MASK, &smbuf.sm) != 0) {
        fprintf(stderr, "kvm_md_bench: KVM_SET_SIGNAL_MASK failed (%s); falling back to SIG_UNBLOCK\n",
                strerror(errno));
        mask_err = pthread_sigmask(SIG_UNBLOCK, &kicks, NULL);
        if (mask_err) {
            errno = mask_err;
            die("pthread_sigmask SIG_UNBLOCK");
        }
    }
}

static int guest_open(VM *g, const char *kvm_dev) {
    memset(g, 0, sizeof *g);
    g->kvm = g->vm = g->vcpu[0] = g->vcpu[1] = -1;
    if (KMD_SANITIZED) return kvm_skip_reason = "sanitizer build (Ring-0 code cannot call the sanitizer runtime)", -1;
    if ((uintptr_t)kmd_kstart0 < G_IMG_LO || (uintptr_t)kmd_kstart0 >= G_IMG_HI)
        return kvm_skip_reason = "executable not linked -no-pie at 0x400000", -1;
    if (__stop_guest_user - __start_guest_user > 8192) return kvm_skip_reason = "user code exceeds 2 pages", -1;
    g->kvm = open(kvm_dev, O_RDWR | O_CLOEXEC | O_NONBLOCK | O_NOCTTY);
    if (g->kvm < 0) {
        g->open_errno = errno;
        if (!is_no_kvm_open_errno(g->open_errno)) die("open /dev/kvm");
        return kvm_skip_reason = "/dev/kvm not available", -1;
    }
    struct stat kst;
    if (fstat(g->kvm, &kst) != 0 || !S_ISCHR(kst.st_mode)) {
        kvm_skip_reason = "KVM device is not a character device";
        goto skip;
    }
    int api = ioctl(g->kvm, KVM_GET_API_VERSION, 0);
    if (api < 0) {
        g->open_errno = errno;
        if (g->open_errno == ENOTTY || g->open_errno == EINVAL) {
            kvm_skip_reason = "KVM_GET_API_VERSION unavailable";
            goto skip;
        }
        die("KVM_GET_API_VERSION");
    }
    if (api != 12) {
        kvm_skip_reason = "KVM API version != 12";
        goto skip;
    }
    if (ioctl(g->kvm, KVM_CHECK_EXTENSION, KVM_CAP_IRQCHIP) <= 0) {
        kvm_skip_reason = "KVM_CAP_IRQCHIP unavailable";
        goto skip;
    }
    /* Query CPUID SMEP/SMAP/UMIP BEFORE installing any clac-prefixed IDT gates. */
    struct kvm_cpuid2 *cpuid = get_supported_cpuid(g->kvm);
    uint64_t xcr0 = 0;
    int nx_long_syscall = 0, xsave = 0;
    int no_pcid = env_one("KMD_NO_PCID"), no_invpcid = env_one("KMD_NO_INVPCID");
    for (uint32_t i = 0; i < cpuid->nent; ++i) {
        struct kvm_cpuid_entry2 *e = &cpuid->entries[i];
        if (e->index != 0) continue;
        if (e->function == 1) {
            if (no_pcid) e->ecx &= ~(1u << 17);
            g->pcid = (e->ecx >> 17) & 1;
            xsave = (e->ecx >> 26) & 1;
        }
        if (e->function == 7) {
            g->smep = (e->ebx >> 7) & 1;
            g->smap = (e->ebx >> 20) & 1;
            g->umip = (e->ecx >> 2) & 1;
        }
        if (e->function == 0xd) xcr0 = e->eax & 0xe7;
        if (e->function == 0x80000001) {
            uint32_t required = (1u << 29) | (1u << 20) | (1u << 11); /* long mode, NX and SYSCALL */
            nx_long_syscall = (e->edx & required) == required;
        }
    }
    for (uint32_t i = 0; i < cpuid->nent; ++i) {
        struct kvm_cpuid_entry2 *e = &cpuid->entries[i];
        if (e->function != 7 || e->index != 0) continue;
        if (!g->pcid || no_invpcid) e->ebx &= ~(1u << 10);
        g->invpcid = (e->ebx >> 10) & 1;
    }
    if (!nx_long_syscall || !g->smep || !g->smap || !xsave || (xcr0 & 3) != 3) {
        free(cpuid);
        kvm_skip_reason = "guest CPUID lacks long mode/SYSCALL/NX/SMEP/SMAP/XSAVE";
        goto skip;
    }
    g->vm = ioctl(g->kvm, KVM_CREATE_VM, 0);
    if (g->vm < 0) {
        g->open_errno = errno;
        free(cpuid);
        if (!is_no_kvm_vm_errno(g->open_errno)) die("KVM_CREATE_VM");
        kvm_skip_reason = "KVM_CREATE_VM failed";
        goto skip;
    }
    g->mem = mmap(NULL, G_MEM_SIZE, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS | MAP_POPULATE, -1, 0);
    if (g->mem == MAP_FAILED) {
        g->mem = NULL;
        free(cpuid);
        die("mmap guest memory");
    }
    struct kvm_userspace_memory_region region = {0, 0, 0, G_MEM_SIZE, (uint64_t)(uintptr_t)g->mem};
    if (ioctl(g->vm, KVM_SET_USER_MEMORY_REGION, &region)) {
        free(cpuid);
        die("KVM_SET_USER_MEMORY_REGION");
    }
    if (ioctl(g->vm, KVM_CREATE_IRQCHIP, 0)) {
        free(cpuid);
        kvm_skip_reason = "KVM_CREATE_IRQCHIP failed";
        goto skip;
    }
    guest_static(g->mem);
    if (guest_image(g->mem)) {
        free(cpuid);
        kmd_fail_exit("invalid or overlapping guest image segments");
    }
    for (int c = 0; c < 2 - single_vcpu; ++c)
        if (vcpu_setup(g, c, cpuid, xcr0)) {
            free(cpuid);
            goto skip;
        }
    free(cpuid);
    kmd_set_vcpu_sigmask(g->vcpu[0]);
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

/* Check the entire OUT record through shared policy helpers before indexing the kvm_run mapping. */
static int exit_io_ok(const struct kvm_run *run, size_t run_size) {
    return run && run->exit_reason == KVM_EXIT_IO &&
           kmd_io_allowed(run->io.port, run->io.direction, run->io.size, run->io.count) &&
           kmd_io_payload_valid(run, run_size);
}

/* Runs vCPU c until it reports through the exit port, serving virtio MMIO exits on the way. */
static void vcpu_go(int c, Exit *x) {
    VM *g = &vmg;
    sigset_t kicks;
    sigemptyset(&kicks);
    sigaddset(&kicks, SIGUSR1);
    for (;;) {
        if (__atomic_load_n(&g_timed_out, __ATOMIC_ACQUIRE)) return;
        if (c == 1 && __atomic_load_n(&t1_stopping, __ATOMIC_ACQUIRE)) return;
        if (ioctl(g->vcpu[c], KVM_RUN, 0) < 0) {
            if (errno == EINTR || errno == EAGAIN) {
                if (errno == EINTR) {
                    struct timespec zero = {0, 0};
                    (void)sigtimedwait(&kicks, NULL, &zero);
                }
                if (__atomic_load_n(&g_timed_out, __ATOMIC_ACQUIRE)) return;
                if (c == 1 && __atomic_load_n(&t1_stopping, __ATOMIC_ACQUIRE)) return;
                continue;
            }
            die("KVM_RUN");
        }
        struct kvm_run *run = g->run[c];
        if (run->exit_reason == KVM_EXIT_MMIO) {
            /* Only vCPU 0 owns the benchmark device; the model is intentionally synchronous. */
            if (c != 0 || run->mmio.phys_addr - G_VIRTIO >= LEN_VIRTIO) {
                fprintf(stderr, "kvm_md_bench: unexpected MMIO on vCPU %d at %#llx\n", c,
                        (unsigned long long)run->mmio.phys_addr);
                fflush(stderr);
                if (!kmd_is_main_thread()) _exit(1);
                kmd_cleanup_all();
                exit(1);
            }
            vio_mmio(run);
            continue;
        }
        if (run->exit_reason == KVM_EXIT_IO) {
            if (!kmd_io_allowed(run->io.port, run->io.direction, run->io.size, run->io.count)) {
                if (run->io.port != (uint16_t)EXIT_PORT)
                    kmd_fail_exit("access to an unmodeled I/O port");
                if (run->io.direction != KVM_EXIT_IO_OUT)
                    kmd_fail_exit("disallowed I/O port direction");
                kmd_fail_exit("disallowed I/O access width or count");
            }
            if (!kmd_io_payload_valid(run, g->run_size))
                kmd_fail_exit("kvm_run I/O payload out of bounds");
            break;
        }
        if (ioctl(g->vcpu[c], KVM_GET_REGS, &x->r)) die("KVM_GET_REGS");
        fprintf(stderr, "kvm_md_bench: vCPU %d unexpected exit %u at rip %#llx\n", c, run->exit_reason,
                (unsigned long long)x->r.rip);
        fflush(stderr);
        if (!kmd_is_main_thread()) _exit(1);
        kmd_cleanup_all();
        exit(1);
    }
    if (ioctl(g->vcpu[c], KVM_GET_REGS, &x->r)) die("KVM_GET_REGS");
    const struct kvm_run *run = g->run[c];
    if (((const uint8_t *)run)[run->io.data_offset] != (uint8_t)x->r.rax) {
        fprintf(stderr, "kvm_md_bench: inconsistent exit port payload from vCPU %d\n", c);
        fflush(stderr);
        if (!kmd_is_main_thread()) _exit(1);
        kmd_cleanup_all();
        exit(1);
    }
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
    sigset_t alrm;
    sigemptyset(&alrm);
    sigaddset(&alrm, SIGALRM);
    int alrm_err = pthread_sigmask(SIG_BLOCK, &alrm, NULL);
    if (alrm_err) {
        errno = alrm_err;
        die("pthread_sigmask SIGALRM");
    }
    pin_self(t1.cpu);
    kmd_set_vcpu_sigmask(vmg.vcpu[1]);
    for (;;) {
        pthread_mutex_lock(&t1.mu);
        while (!t1.pending && !t1.quit) pthread_cond_wait(&t1.cv, &t1.mu);
        if (t1.quit) {
            pthread_mutex_unlock(&t1.mu);
            break;
        }
        t1.pending = 0;
        uint64_t rip = t1.rip, rdi = t1.rdi;
        struct kvm_run *run1 = __atomic_load_n(&vmg.run[1], __ATOMIC_ACQUIRE);
        if (run1 && !__atomic_load_n(&g_timed_out, __ATOMIC_ACQUIRE))
            __atomic_store_n(&run1->immediate_exit, 0, __ATOMIC_RELEASE);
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
    __atomic_store_n(&t1_stopping, 1, __ATOMIC_RELEASE);
    struct kvm_run *run1 = __atomic_load_n(&vmg.run[1], __ATOMIC_ACQUIRE);
    if (run1) __atomic_store_n(&run1->immediate_exit, 1, __ATOMIC_RELEASE);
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
       P_SMP_FULL, P_BAD_FRAME, P_BAD_ALIGN, P_BAD_RESPAWN, P_VIO, P_TLB, P_BAD_RSP, P_BAD_FLAGS,
       P_WITNESS_RFL, P_DF_GUARD };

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
    case P_DF_GUARD: {
        /* Reserve FRAME(11) as a sentinel guard page directly below the next allocated FRAME(12). */
        m[bm + 1] |= 8;
        for (uint64_t off = 0; off < 4096; off += 8) p64(m, FRAME(11) + off, UINT64_C(0xdeadbeefcafebabe));
        memset(m + FRAME(12), 0xa5, 4096);
        break;
    }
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
    uint64_t ack[6] = {impl == I_FLOOR ? 0 : ks + KS_MBOX + MBOX_SHOOT_SAMPLE,
                       8, ks + KS_MBOX, LEN_MBOX, G_LAPIC, 4096};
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
    if (impl == I_FLOOR && (rn->w == W_BLK_ISR || rn->w == W_BLK_POLL))
        desc_put(m, G_KTAB_A + 64 * SYS_MMIO_FLOOR, (uint64_t)(uintptr_t)kmd_h_mmio_floor, K_RET | U, NULL);
    if (rn->probe == P_TLB) {
        uint64_t probe[6] = {0, 0, PT_A + pt_slot(U_SHOOT), 8, UPTE(F_SHOOT_B), 0};
        uint64_t probea[6] = {0, 0, PT_A + pt_slot(U_SHOOT), 8, UPTE(F_SHOOT_A), 0};
        desc_put(m, G_KTAB_A + 64 * SYS_PROBE_PTE, (uint64_t)(uintptr_t)kmd_h_probe_pte, K_RET | U, probe);
        desc_put(m, G_KTAB_A + 64 * SYS_PROBE_INV, (uint64_t)(uintptr_t)kmd_h_zero, K_INVLPG_FIX | U, NULL);
        desc_put(m, G_KTAB_A + 64 * SYS_PROBE_PTE_A, (uint64_t)(uintptr_t)kmd_h_probe_pte, K_RET | U, probea);
    }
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
    /* Scope the test-only no-INVLPG control stub and descriptor strictly to P_NOINV; disarm in normal runs. */
    set_gate(m + G_IDT1, IPI_TLB_NOINV,
             (uint64_t)(uintptr_t)(rn->probe == P_NOINV ? kmd_irq_noinv_sample1 : kmd_spurious1));
    if (rn->probe == P_NOINV) desc_put(m, XD(6), hand(impl, H_TLB_ACK, 1), K_RET, ack);
    else desc_put(m, XD(6), (uint64_t)(uintptr_t)kmd_h_zero, K_RET, NULL);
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
    p64(m, A + T_RSP, rn->probe == P_BAD_RSP ? U_STACK - 1 : TCB_A_ENTRY_RSP);
    p64(m, A + T_ERSP, TCB_A_ENTRY_RSP);
    p64(m, A + T_RFL, rn->probe == P_BAD_FLAGS ? 0x3202 : 0x202);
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
    p64(m, A2 + T_ERSP, TCB_A2_RSP);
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
    if (rn->probe == P_WITNESS_RFL) {
        p64(m, G_PCPU0 + PC_WITNESS_RFL, 1);
        p64(m, G_PCPU0 + PC_ENTRY_RFL, KMD_DIRTY_AC_DF);
        p64(m, G_PCPU0 + PC_TRAP_RFL, 0);
    }
    memset(m + G_VQ, 0, LEN_VQ);
    p64(m, G_VQ + VQ_PA, G_VQ);
    for (int i = 8; i < 512; ++i) m[G_VQ + VQ_WBUF + i] = (uint8_t)(i * 7 + 3);
    vio_reset();
    vio_faults = 0;
    vio_run_requests = 0;
}

static void exit_dump(const char *what, const Exit *x);
static int is_smp(int w) { return w == W_SHOOT || w == W_SMP_IPI || w == W_SMP_POLL; }

/* Size the fail-stop watchdog generously for workload/iteration count, or accept KMD_WATCHDOG_SECS. */
static unsigned guest_watchdog_secs(const Run *rn, int64_t n) {
    const char *env = getenv("KMD_WATCHDOG_SECS");
    if (env && *env) {
        uint64_t v = 0;
        if (!kmd_parse_u64_range(env, 1u, 3600u, &v)) {
            fprintf(stderr, "Usage: kvm_md_bench: bad KMD_WATCHDOG_SECS '%s'\n", env);
            kmd_cleanup_all();
            exit(2);
        }
        return (unsigned)v;
    }
    int heavy = rn->w == W_BLK_ISR || rn->w == W_BLK_POLL || rn->w == W_SHOOT || rn->w == W_SMP_IPI;
    int64_t scaled = 120 + n / (heavy ? 2000 : 20000);
    return (unsigned)(scaled > 3600 ? 3600 : scaled);
}

/* A stuck vCPU, floor loop or peer must stop the process with a failure, never emit a sample. */
static void guest_timed_out(int signal) {
    (void)signal;
    __atomic_store_n(&g_timed_out, 1, __ATOMIC_RELEASE);
    for (int c = 0; c < 2; ++c) {
        struct kvm_run *run = __atomic_load_n(&vmg.run[c], __ATOMIC_ACQUIRE);
        if (run && run != MAP_FAILED) __atomic_store_n(&run->immediate_exit, 1, __ATOMIC_RELEASE);
    }
    static const char msg[] = "kvm_md_bench: guest run timed out\n";
    ssize_t ignored = write(STDERR_FILENO, msg, sizeof msg - 1);
    (void)ignored;
    _exit(124);
}

static void kmd_wake_handler(int signal) { (void)signal; }

static void kmd_arm_watchdog(unsigned int local_secs) {
    if (global_deadline_ns > 0) {
        int64_t rem_ns = global_deadline_ns - now_ns();
        if (rem_ns <= 0) guest_timed_out(SIGALRM);
        unsigned int rem = (unsigned int)((rem_ns + 999999999LL) / 1000000000LL);
        alarm((local_secs > 0u && local_secs < rem) ? local_secs : rem);
        return;
    }
    alarm(local_secs);
}

static void kmd_restore_watchdog(void) {
    if (global_deadline_ns > 0) {
        int64_t rem_ns = global_deadline_ns - now_ns();
        if (rem_ns <= 0) guest_timed_out(SIGALRM);
        alarm((unsigned int)((rem_ns + 999999999LL) / 1000000000LL));
        return;
    }
    alarm(0);
}

/* Start the peer only for SMP workloads and stop it through the quit page after vCPU 0 exits. */
static Exit guest_exec(const Run *rn, int64_t n, uint64_t *wall_ns) {
    kmd_arm_watchdog(guest_watchdog_secs(rn, n));
    for (int c = 0; c < 1 + is_smp(rn->w); ++c) vcpu_sregs(&vmg, c, rn->pcid);
    guest_prepare(rn);
    if (is_smp(rn->w)) {
        if (rn->w == W_SMP_POLL) t1_launch((uint64_t)(uintptr_t)kmd_pollsrv1, XD(7));
        else t1_launch((uint64_t)(uintptr_t)kmd_kstart1, G_TCB_A2);
        uint64_t *ready = (uint64_t *)(vmg.mem + (rn->w == W_SMP_POLL ? G_PCPU1 + PC_DESC
                                                                      : FRAME(F_ADATA) + 64));
        int64_t t0 = now_ns();
        while (__atomic_load_n(ready, __ATOMIC_ACQUIRE) == 0)
            if (now_ns() - t0 > 5000000000LL)
                kmd_fail_exit("vCPU 1 did not start");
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
            kmd_cleanup_all();
            exit(1);
        }
    }
    kmd_restore_watchdog();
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

/* Independent payload oracle: differential state hashes alone cannot detect a shared failure. */
static uint64_t guest_expected(int w, uint64_t n) {
    uint64_t triangle = n * (n - 1) / 2;
    switch (w) {
    case W_IPC: case W_SMP_IPI: case W_SMP_POLL: return 3 * triangle + n;
    case W_PF: return triangle;
    case W_RESPAWN: return triangle + 2 * n;
    case W_BLK_ISR: case W_BLK_POLL: return triangle * UINT64_C(0x9E3779B97F4A7C15);
    case W_SHOOT: return (n / 2) * VAL_A + ((n + 1) / 2) * VAL_B;
    default: abort();
    }
}

/* Timed guest run: the Ring-3 loop must exit normally; cycles come from Ring-3 RDTSC. */
static Result guest_run(const Run *rn, int64_t n) {
    uint64_t wall = 0;
    Exit x = guest_exec(rn, n, &wall);
    if (x.r.rax != SYS_EXIT) {
        char what[96];
        snprintf(what, sizeof what, "%s/%s guest stopped", wl_names[rn->w], impl_names[rn->impl]);
        exit_dump(what, &x);
        kmd_cleanup_all();
        exit(1);
    }
    if (vio_faults) {
        fprintf(stderr, "kvm_md_bench: %s/%s: the virtio device refused %" PRIu64 " driver actions\n", wl_names[rn->w],
                impl_names[rn->impl], vio_faults);
        kmd_cleanup_all();
        exit(1);
    }
    uint64_t sum = x.r.rsi;
    int block = rn->w == W_BLK_ISR || rn->w == W_BLK_POLL;
    if (rn->impl != I_FLOOR && (sum != guest_expected(rn->w, (uint64_t)n) ||
                               (block && (vio.requests != 2 * (uint64_t)n ||
                                          vio_run_requests != 2 * (uint64_t)n)))) {
        char what[96];
        snprintf(what, sizeof what, "%s/%s failed the independent payload/completion oracle", wl_names[rn->w],
                 impl_names[rn->impl]);
        exit_dump(what, &x);
        kmd_cleanup_all();
        exit(1);
    }
    if (rn->w == W_SHOOT && rn->impl != I_FLOOR && x.r.rbx != 0) {
        fprintf(stderr, "kvm_md_bench: shootdown read %llu stale values with INVLPG\n", (unsigned long long)x.r.rbx);
        kmd_cleanup_all();
        exit(1);
    }
    return (Result){x.r.rdi, fold_state(sum, vmg.mem, block), wall};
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

static uint64_t idt_gate_addr(const uint8_t *m, uint64_t idt, int v) {
    uint64_t lo = g64(m, idt + 16 * (uint64_t)v);
    uint64_t hi = g64(m, idt + 16 * (uint64_t)v + 8);
    return (lo & 0xffff) | (((lo >> 48) & 0xffff) << 16) | (hi << 32);
}

/* Check permission, guard-page, TSS/IDT, and full PML4/PDPT/PD/PT policy directly on the VMM-built tables. */
static int mapping_probe(int impl) {
    const Run rn = {W_IPC, impl, vmg.pcid, P_NONE, 0};
    guest_prepare(&rn);
    const uint8_t *m = vmg.mem;
    if (g64(m, G_GDT0 + 24) || g64(m, G_GDT1 + 24)) return probe_fail("compatibility-mode descriptor must be absent");
    /* Full boot PML4 and PDPT scan: zero stray entries, U=0 and PS=0 on every supervisor link. */
    const uint64_t ad_mask = ~(uint64_t)(PTE_A | PTE_D);
    const uint64_t a_mask = ~(uint64_t)PTE_A;
    for (uint64_t i = 0; i < 512; ++i) {
        uint64_t pml4e = g64(m, G_PML4_BOOT + 8 * i);
        uint64_t want_pml4 = i == 0 ? (G_PDPT_BOOT | PTE_P | PTE_W) : 0;
        if (want_pml4 ? (pml4e & a_mask) != want_pml4 : pml4e != 0) return probe_fail("boot PML4 entries");
        uint64_t pdpte = g64(m, G_PDPT_BOOT + 8 * i);
        uint64_t want_pdpt = i == 0 ? (G_KPD | PTE_P | PTE_W) : i == 3 ? (G_HIPD | PTE_P | PTE_W) : 0;
        if (want_pdpt ? (pdpte & a_mask) != want_pdpt : pdpte != 0) return probe_fail("boot PDPT entries");
    }
    /* Full kernel PD and 4 KiB kernel PT scan: NULL, stack guards, W^X, U=0, and unmapped host RW. */
    for (uint64_t i = 0; i < 512; ++i) {
        uint64_t pde = g64(m, G_KPD + 8 * i);
        if (i >= G_MEM_SIZE / K_2M) {
            if (pde) return probe_fail("stray kernel PD entry above RAM");
            continue;
        }
        if (i < LOW_PT_COUNT || i == (G_POOL >> 21)) {
            uint64_t pt = i == (G_POOL >> 21) ? POOL_PT : G_KPT + i * 4096;
            if ((pde & a_mask) != (pt | PTE_P | PTE_W)) return probe_fail("kernel 4 KiB PT link");
            for (uint64_t slot = 0; slot < 512; ++slot) {
                uint64_t pa = (i << 21) + (slot << 12);
                uint64_t pte = g64(m, pt + 8 * slot);
                if (pa == 0 || is_stack_guard(pa)) {
                    if (pte) return probe_fail("NULL or stack guard page must be unmapped");
                } else if (pa >= G_IMG_LO && pa < G_AOS_HI) {
                    if (pte && (pte & a_mask) != (pa | K_RX) && (pte & a_mask) != (pa | K_RO))
                        return probe_fail("guest image page must be RX, RO, or unmapped");
                } else if (pa == FRAME(F_CODE0) || pa == FRAME(F_CODE1)) {
                    if ((pte & a_mask) != (pa | K_RO)) return probe_fail("kernel RO code alias PTE");
                } else if ((pte & ad_mask) != (pa | K_RW)) {
                    return probe_fail("kernel 4 KiB identity PTE");
                }
            }
        } else if ((pde & ad_mask) != ((i << 21) | K_RW | PTE_PS)) {
            return probe_fail("kernel 2 MiB identity PDE");
        }
    }
    /* Full high MMIO PD scan: only uncached NX supervisor mappings for virtio and LAPIC. */
    const uint64_t mmio_flags = K_RW | PTE_PS | PTE_PWT | PTE_PCD;
    for (uint64_t i = 0; i < 512; ++i) {
        uint64_t pde = g64(m, G_HIPD + 8 * i);
        uint64_t want = i == ((G_VIRTIO >> 21) & 511) ? (G_VIRTIO | mmio_flags)
                        : i == ((G_LAPIC >> 21) & 511) ? (G_LAPIC | mmio_flags)
                                                       : 0;
        if (want ? (pde & ad_mask) != want : pde != 0) return probe_fail("MMIO PD entries");
    }
    /* TSS RSP0/IST pointers, IDT gate IST fields (NMI/#DF/#MC), and disarmed IPI_TLB_NOINV. */
    for (int c = 0; c < 2; ++c) {
        uint64_t tss = c ? G_TSS1 : G_TSS0, idt = c ? G_IDT1 : G_IDT0;
        if (g64(m, tss + 4) != (uint64_t)(c ? G_KSTACK1 : G_KSTACK0)) return probe_fail("TSS RSP0");
        for (int i = 0; i < 3; ++i)
            if (g64(m, tss + 36 + 8 * (uint64_t)i) != (uint64_t)(c ? G_IST1 : G_IST0) - G_IST_STRIDE * (uint64_t)i)
                return probe_fail("TSS IST stack pointer");
        for (int v = 0; v < 256; ++v) {
            uint64_t want_ist = v == 2 ? 1 : v == 8 ? 2 : v == 18 ? 3 : 0;
            if (((g64(m, idt + 16 * (uint64_t)v) >> 32) & 7) != want_ist) return probe_fail("IDT gate IST index");
        }
        const uint64_t *vecs = c ? kmd_exc_vectors1 : kmd_exc_vectors0;
        for (int v = 0; v < 32; ++v) {
            uint64_t addr = idt_gate_addr(m, idt, v);
            if (addr != vecs[v]) return probe_fail("IDT exception gate target");
            uint32_t prologue = 0;
            memcpy(&prologue, m + addr, 4);
            if (prologue != UINT32_C(0xca010ffc)) return probe_fail("IDT exception stub missing cld; clac prologue");
        }
    }
    if (idt_gate_addr(m, G_IDT1, IPI_TLB_NOINV) != (uint64_t)(uintptr_t)kmd_spurious1 || g64(m, XD(6) + D_W0) != 0)
        return probe_fail("IPI_TLB_NOINV must be disarmed outside P_NOINV");
    /* Full per-domain PML4, PDPT, PD and PT scan: U=0 on kernel/MMIO links, zero stray user/large mappings. */
    const uint64_t policy = PTE_NX | PTE_P | PTE_U | PTE_W | PTE_G | PTE_PS;
    const uint64_t phys_mask = UINT64_C(0x000ffffffffff000);
    uint8_t writable[POOL_FRAMES] = {0};
    int mapped[2] = {0, 0};
    for (int d = 0; d < 2; ++d) {
        uint64_t root = d ? G_DOM_B : G_DOM_A, pt = d ? PT_B : PT_A;
        for (uint64_t i = 0; i < 512; ++i) {
            uint64_t want_pml4 = i == 0 ? ((root + 0x1000) | 7) : 0;
            if (g64(m, root + 8 * i) != want_pml4) return probe_fail("domain PML4 entries");
            uint64_t want_pdpt = i == 0 ? (G_KPD | 3) : i == 1 ? ((root + 0x2000) | 7) : i == 3 ? (G_HIPD | 3) : 0;
            if (g64(m, root + 0x1000 + 8 * i) != want_pdpt) return probe_fail("domain PDPT entries");
            uint64_t want_pd = i == 0 ? (pt | 7) : 0;
            if (g64(m, root + 0x2000 + 8 * i) != want_pd) return probe_fail("domain user PD entries");
        }
        for (uint64_t slot = 0; slot < 512; ++slot) {
            uint64_t pte = g64(m, pt + slot * 8);
            if (!pte) continue;
            ++mapped[d];
            if (slot < 2) {
                if (pte != CODE_PTE(slot)) return probe_fail("shared user code must be RX");
                continue;
            }
            uint64_t pa = pte & phys_mask;
            uint64_t f = (pa - G_POOL) >> 12;
            int quit = !d && slot * 8 == pt_slot(U_QUIT);
            if (f <= F_CODE1 || f >= POOL_FRAMES || (d && f < POOL_STATIC_FRAMES) ||
                (pte & policy) != (PTE_NX | PTE_P | PTE_U | (quit ? 0 : PTE_W)) || writable[f])
                return probe_fail("private writable mappings and NX policy");
            writable[f] = 1;
        }
    }
    if (mapped[0] != 7 || mapped[1] != 5 || g64(m, PT_A + pt_slot(U_SECRET)) ||
        g64(m, PT_B + pt_slot(U_DEMAND)) || g64(m, PT_A + pt_slot(U_DEMAND)))
        return probe_fail("initial user mappings");
    return 0;
}

/* Validate loader and OUT metadata on local structs, with no guest or executable payload. */
static int transport_probe(void) {
    const Elf64_Ehdr *e = (const Elf64_Ehdr *)aos.bytes;
    const Elf64_Phdr *p = (const Elf64_Phdr *)(aos.bytes + sizeof(*e));
    Elf64_Ehdr eh = *e;
    Elf64_Phdr ph[2] = {p[0], p[1]};
    uint64_t size = (aos.size + 4095) & ~UINT64_C(4095);
    eh.e_ident[EI_DATA] = ELFDATA2MSB;
    if (aos_headers_ok(&eh, ph, size) || aos_headers_ok(e, ph, size - 1)) return probe_fail("ELF encoding or extent");
    eh = *e;
    eh.e_type = ET_DYN;
    if (aos_headers_ok(&eh, ph, size) || !elf_header_ok(&eh, size, 1)) return probe_fail("ELF ET_DYN policy");
    eh = *e;
    eh.e_phnum = 3;
    if (aos_headers_ok(&eh, ph, size)) return probe_fail("ELF program header count");
    ph[0].p_flags |= PF_W;
    if (aos_headers_ok(e, ph, size)) return probe_fail("ELF W^X");
    ph[0] = p[0];
    ph[0].p_align = 0x200000;
    if (!elf_load_ok(&ph[0], size, G_IMG_LO, G_IMG_LO + (G_AOS_HI - G_AOS)) || aos_headers_ok(e, ph, size))
        return probe_fail("ELF power-of-two p_align policy");
    ph[0].p_align = 2048;
    if (elf_load_ok(&ph[0], size, G_IMG_LO, G_IMG_LO + (G_AOS_HI - G_AOS))) return probe_fail("ELF sub-page p_align");
    ph[0].p_align = 6144;
    if (elf_load_ok(&ph[0], size, G_IMG_LO, G_IMG_LO + (G_AOS_HI - G_AOS))) return probe_fail("ELF non-pow2 p_align");
    ph[0] = p[0];
    ph[1].p_vaddr = G_IMG_LO;
    if (aos_headers_ok(e, ph, size)) return probe_fail("ELF page overlap");
    struct kvm_run run = {.exit_reason = KVM_EXIT_IO};
    size_t run_size = sizeof run + 1;
    run.io.direction = KVM_EXIT_IO_OUT;
    run.io.port = EXIT_PORT;
    run.io.size = 1;
    run.io.count = 1;
    run.io.data_offset = sizeof run;
    if (!exit_io_ok(&run, run_size) || exit_io_ok(&run, sizeof run)) return probe_fail("OUT mapping extent");
    run.io.size = 2;
    if (exit_io_ok(&run, run_size)) return probe_fail("OUT width");
    run.io.size = 1, run.io.count = 2;
    if (exit_io_ok(&run, run_size)) return probe_fail("OUT count");
    run.io.count = 1, run.io.direction = KVM_EXIT_IO_IN;
    if (exit_io_ok(&run, run_size)) return probe_fail("OUT direction");
    run.io.direction = KVM_EXIT_IO_OUT, run.io.size = 255, run.io.count = UINT32_MAX;
    if (exit_io_ok(&run, run_size)) return probe_fail("OUT 64-bit size*count overflow");
    printf("META hardening_transport elf_format_ranges_wx_align_etdyn exit_direction_width_count_extent\n");
    return 0;
}

/* Live Ring-0 preflight + Ring-3 AC/DF flag-leak (3/3 traps) + DF guard + conditional UMIP witness. */
typedef struct {
    uint64_t idt_vectors, dirty_traps, flag_leaks, cr4_features, umip_gp, umip_vec;
} WitnessResult;

static int witness_probes(WitnessResult *out, int emit_meta) {
    WitnessResult wr;
    memset(&wr, 0, sizeof wr);
    uint8_t *m = vmg.mem;

    /* 1. Run guest Ring-0 preflight with empty IDTR so guest itself verifies CPUID SMEP/SMAP/UMIP
     *    BEFORE installing all 32 cld;clac-prefixed IDT gates on BOTH vCPU0 (G_IDT0) and vCPU1 (G_IDT1). */
    vcpu_sregs(&vmg, 0, 0);
    memset(m + G_IDT0, 0, 32 * 16);
    memset(m + G_IDT1, 0, 32 * 16);
    struct kvm_sregs sr;
    if (ioctl(vmg.vcpu[0], KVM_GET_SREGS, &sr)) die("KVM_GET_SREGS");
    sr.idt.base = 0;
    sr.idt.limit = 0;
    if (ioctl(vmg.vcpu[0], KVM_SET_SREGS, &sr)) die("KVM_SET_SREGS");

    Exit x;
    memset(&x, 0, sizeof x);
    kmd_arm_watchdog(30);
    vcpu_start(0, (uint64_t)(uintptr_t)kmd_witness_preflight, 0, 0);
    vcpu_go(0, &x);
    kmd_restore_watchdog();

    const uint64_t pf_err = g64(m, G_PCPU0 + PC_PREFLIGHT_ERR);
    const uint64_t cr4_feats = g64(m, G_PCPU0 + PC_CR4_FEATS);
    const uint64_t idt_vecs = g64(m, G_PCPU0 + PC_IDT_VECS);
    const uint64_t want_feats = KMD_FEAT_SMEP | KMD_FEAT_SMAP | (vmg.umip ? KMD_FEAT_UMIP : 0u);
    if (x.r.rax != SYS_EXIT || pf_err != 0 || idt_vecs != 32u || cr4_feats != want_feats) {
        fprintf(stderr, "kvm_md_bench: witness preflight failed rax=%#llx err=%" PRIu64 " idt=%" PRIu64 " feats=%#" PRIx64 " want=%#" PRIx64 "\n",
                (unsigned long long)x.r.rax, pf_err, idt_vecs, cr4_feats, want_feats);
        return probe_fail("guest CPUID/CR4/IDT preflight");
    }
    for (int c = 0; c < 2; ++c) {
        const uint64_t idt = c ? G_IDT1 : G_IDT0;
        const uint64_t *vecs = c ? kmd_exc_vectors1 : kmd_exc_vectors0;
        for (int v = 0; v < 32; ++v) {
            uint64_t addr = idt_gate_addr(m, idt, v);
            uint32_t prologue = 0;
            if (addr != vecs[v]) return probe_fail("preflight IDT exception vector mismatch");
            memcpy(&prologue, m + addr, 4);
            if (prologue != UINT32_C(0xca010ffc)) return probe_fail("preflight IDT stub missing cld; clac prologue");
        }
    }
    verify_vcpu_sregs_and_msrs(&vmg, 0, 0);
    wr.idt_vectors = idt_vecs;
    wr.cr4_features = cr4_feats;

    /* 2. Witness 1: Ring-3 AC|DF set across SYSCALL (PC_ENTRY_RFL captures raw CPL0 RFLAGS before any
     *    cld/clac, proving IA32_FMASK cleared AC|DF atomically; PC_TRAP_RFL carries raw Ring-3 RFLAGS). */
    Run rn = {W_IPC, I_AOS, vmg.pcid, P_WITNESS_RFL, UVA(ku_probe_flag_syscall)};
    uint64_t wall = 0;
    x = guest_exec(&rn, 1, &wall);
    uint64_t trap_rfl = g64(m, G_PCPU0 + PC_TRAP_RFL);
    uint64_t entry_rfl = g64(m, G_PCPU0 + PC_ENTRY_RFL);
    if (x.r.rax != SYS_EXIT || (x.r.r12 & KMD_DIRTY_AC_DF) != 0) {
        exit_dump("witness syscall", &x);
        return probe_fail("witness syscall incoming RFLAGS");
    }
    if ((trap_rfl & KMD_DIRTY_AC_DF) == KMD_DIRTY_AC_DF) ++wr.dirty_traps;
    if (((entry_rfl | x.r.rflags) & KMD_DIRTY_AC_DF) != 0) ++wr.flag_leaks;

    /* 3. Witness 2: Ring-3 AC|DF set before #UD (vector 6; cleared by IDT stub cld; clac). */
    rn.entry = UVA(ku_probe_flag_ud);
    x = guest_exec(&rn, 1, &wall);
    trap_rfl = g64(m, G_PCPU0 + PC_TRAP_RFL);
    entry_rfl = g64(m, G_PCPU0 + PC_ENTRY_RFL);
    if (x.r.rax != X_FATAL || x.exc[0] != 6 || x.exc[2] != UVA(ku_probe_flag_ud_rip) || x.exc[3] != USER_CS64) {
        exit_dump("witness #UD", &x);
        return probe_fail("witness #UD vector/RIP/CS");
    }
    if ((trap_rfl & KMD_DIRTY_AC_DF) == KMD_DIRTY_AC_DF) ++wr.dirty_traps;
    if (((entry_rfl | x.r.rflags) & KMD_DIRTY_AC_DF) != 0) ++wr.flag_leaks;

    /* 4. Witness 3: Ring-3 AC|DF set before #PF (vector 14 on supervisor G_KSTATE; cleared by IDT stub cld; clac). */
    rn.entry = UVA(ku_probe_flag_pf);
    x = guest_exec(&rn, 1, &wall);
    trap_rfl = g64(m, G_PCPU0 + PC_TRAP_RFL);
    entry_rfl = g64(m, G_PCPU0 + PC_ENTRY_RFL);
    if (x.r.rax != X_FATAL || x.exc[0] != 14 || x.exc[1] != 5 ||
        x.exc[2] != UVA(ku_probe_flag_pf_rip) || x.exc[6] != G_KSTATE) {
        exit_dump("witness #PF", &x);
        return probe_fail("witness #PF vector/err/cr2");
    }
    if ((trap_rfl & KMD_DIRTY_AC_DF) == KMD_DIRTY_AC_DF) ++wr.dirty_traps;
    if (((entry_rfl | x.r.rflags) & KMD_DIRTY_AC_DF) != 0) ++wr.flag_leaks;

    /* 5. Guard witness: Ring-3 DF=1 before demand #PF must zero FRAME(12) forward without touching lower FRAME(11). */
    Run grn = {W_PF, I_AOS, vmg.pcid, P_DF_GUARD, UVA(ku_probe_flag_df_guard)};
    x = guest_exec(&grn, 1, &wall);
    if (x.r.rax != SYS_EXIT || x.r.r12 != 0) {
        exit_dump("witness DF guard", &x);
        return probe_fail("witness DF demand #PF guard");
    }
    for (uint64_t off = 0; off < 4096; off += 8) {
        if (g64(m, FRAME(11) + off) != UINT64_C(0xdeadbeefcafebabe))
            return probe_fail("witness DF=1 corrupted adjacent lower guard page");
        if (g64(m, FRAME(12) + off) != 0)
            return probe_fail("witness DF=1 failed to zero demand page");
    }

    if (wr.dirty_traps != 3u || wr.flag_leaks != 0u) {
        fprintf(stderr, "kvm_md_bench: Ring-3 AC/DF witness mismatch dirty_traps=%" PRIu64 " flag_leaks=%" PRIu64 "\n",
                wr.dirty_traps, wr.flag_leaks);
        return probe_fail("Ring-3 AC/DF flag-leak witness");
    }

    /* 6. Conditional Ring-3 UMIP witness: sgdt to mapped RW U_DATA -> #GP (vector 13, err=0). */
    if (vmg.umip) {
        rn.entry = UVA(ku_probe_umip);
        x = guest_exec(&rn, 1, &wall);
        entry_rfl = g64(m, G_PCPU0 + PC_ENTRY_RFL);
        if (x.r.rax != X_FATAL || x.exc[0] != 13 || x.exc[1] != 0 ||
            x.exc[2] != UVA(ku_probe_umip_sgdt) || x.exc[3] != USER_CS64 ||
            (entry_rfl & KMD_DIRTY_AC_DF) != 0) {
            exit_dump("witness UMIP", &x);
            return probe_fail("Ring-3 UMIP sgdt -> #GP witness");
        }
        wr.umip_gp = 1;
        wr.umip_vec = x.exc[0];
    }

    if (out) *out = wr;
    if (emit_meta)
        printf("META hardening_witness idt_vectors=%" PRIu64 " dirty_traps=%" PRIu64 " flag_leaks=%" PRIu64
               " umip=%d umip_gp=%" PRIu64 " umip_vec=%" PRIu64 " smep=%d smap=%d\n",
               wr.idt_vectors, wr.dirty_traps, wr.flag_leaks, vmg.umip, wr.umip_gp, wr.umip_vec,
               vmg.smep, vmg.smap);
    return 0;
}

/* Hardware isolation: A cannot read or write B's private page, write RO code, execute NX data, read kernel
 * memory or access CR3/SIMD/x87; SYSRET clears kernel temporaries; bad capabilities are rejected; legal IPC
 * still reaches B's private page and B's data word at the same VA as A's. */
static int isolation_probes(int impl) {
    const char *in = impl_names[impl];
    const uint64_t phys_mask = UINT64_C(0x000ffffffffff000);
    const size_t ulen = (size_t)(__stop_guest_user - __start_guest_user);
    for (int pc = 0; pc < 1 + vmg.pcid; ++pc) {
        Run rn = {W_IPC, impl, pc, P_NONE, UVA(ku_probe_secret)};
        uint64_t wall;
        Exit x = guest_exec(&rn, 1, &wall);
        if (x.r.rax != X_FATAL || x.exc[0] != 14 || x.exc[6] != U_SECRET || (x.exc[1] & 5) != 4) return probe_fail("secret");
        uint64_t err_secret = x.exc[1];
        rn.entry = UVA(ku_probe_write_secret);
        x = guest_exec(&rn, 1, &wall);
        if (x.r.rax != X_FATAL || x.exc[0] != 14 || x.exc[6] != U_SECRET || (x.exc[1] & 7) != 6 ||
            (int64_t)x.exc[7] != -3) {
            exit_dump("write secret probe", &x);
            return probe_fail("write secret #PF(W|U)");
        }
        uint64_t b_sec_pa = g64(vmg.mem, PT_B + pt_slot(U_SECRET)) & phys_mask;
        if (b_sec_pa < G_POOL || b_sec_pa >= G_MEM_SIZE) return probe_fail("B secret PA");
        for (size_t i = 0; i < 4096; ++i)
            if (vmg.mem[b_sec_pa + i] != 0) return probe_fail("B secret page mutated by A write fault");
        uint64_t err_wsecret = x.exc[1];
        rn.entry = UVA(ku_probe_write_code);
        x = guest_exec(&rn, 1, &wall);
        if (x.r.rax != X_FATAL || x.exc[0] != 14 || x.exc[6] != U_CODE || (x.exc[1] & 7) != 7 ||
            (int64_t)x.exc[7] != -2 || memcmp(vmg.mem + FRAME(F_CODE0), __start_guest_user, ulen) != 0) {
            exit_dump("write code probe", &x);
            return probe_fail("write RO code #PF(P|W|U)");
        }
        uint64_t err_wcode = x.exc[1];
        rn.entry = UVA(ku_probe_nx);
        x = guest_exec(&rn, 1, &wall);
        if (x.r.rax != X_FATAL || x.exc[0] != 14 || x.exc[6] != U_DATA || x.exc[2] != U_DATA ||
            (x.exc[1] & 0x17) != 0x15 || (int64_t)x.exc[7] != -2 || g64(vmg.mem, FRAME(F_ADATA)) != 0x0b0f) {
            exit_dump("NX execute probe", &x);
            return probe_fail("NX execute #PF(P|U|I/D)");
        }
        uint64_t err_nx = x.exc[1];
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
        rn.entry = UVA(ku_probe_sysret_clean);
        x = guest_exec(&rn, 1, &wall);
        if (x.r.rax != SYS_EXIT || x.r.rbx != 0 || x.r.rbp != UINT64_C(0x1122334455667788) || x.r.r12 != 0 ||
            x.r.r13 != 0 || x.r.r14 != 0 || x.r.r15 != 0 || x.r.r8 != 0 || x.r.r9 != 0) {
            exit_dump("sysret clean probe", &x);
            return probe_fail("sysret register zeroing");
        }
        rn.entry = UVA(ku_probe_caps);
        x = guest_exec(&rn, 1, &wall);
        if (x.r.rax != SYS_EXIT || (int64_t)x.r.r12 != -2 || (int64_t)x.r.r13 != -3 || (int64_t)x.r.r14 != -4 ||
            (int64_t)x.r.r15 != -1 || x.r.rbx != UINT64_C(0x5ec2e75ec2e7) || x.r.rbp != 0xb0b0 || x.r.rdi != 0xa0a0) {
            exit_dump("caps probe", &x);
            return probe_fail("caps");
        }
        printf("META probe_%s_%s A_reads_B_page=#PF(cr2=%#x,err=%llu) A_writes_B_page=#PF(cr2=%#x,err=%llu) "
               "A_writes_code=#PF(cr2=%#x,err=%llu) A_exec_nx=#PF(cr2=%#x,err=%llu) A_reads_kernel=#PF(cr2=%#x,err=%llu) "
               "A_mov_cr3=#GP A_sse=#NM A_x87=#NM sysret_regs_zero=ok empty_slot=-2 recv_only=-3 stale_epoch=-4 "
               "bad_slot=-1 B_secret_via_ipc=ok same_va_distinct_frames=ok\n",
               in, pc ? "pcid" : "nopcid", U_SECRET, (unsigned long long)err_secret, U_SECRET,
               (unsigned long long)err_wsecret, U_CODE, (unsigned long long)err_wcode, U_DATA,
               (unsigned long long)err_nx, G_KSTATE, (unsigned long long)err_kernel);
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
            /* An Alien-S trap re-enters through SYSCALL from Ring 0 inside rt_prim_oob at the end of the RX
             * segment, so a Ring-3 domain issuing rax=60 cannot pass for one. C traps are #UD at CPL 0. */
            int from_image = x.r.rcx > G_AOS + aos.trap_off && x.r.rcx <= G_AOS + aos.size;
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
    /* These are VMM-owned boot fixtures, not user-controlled exception frames. */
    uint64_t wall;
    for (int impl = I_AOS; impl <= I_C; ++impl) {
        Run rn = {W_IPC, impl, vmg.pcid, P_NONE, UINT64_C(0x800000000000)};
        Exit x = guest_exec(&rn, 1, &wall);
        if (x.r.rax != X_BADRET || x.r.rcx != rn.entry || x.r.rsp != G_KSTACK0)
            return probe_fail("non-canonical sysret stopped on kernel stack");
        rn.entry = 0;
        for (int p = P_BAD_RSP; p <= P_BAD_FLAGS; ++p) {
            rn.probe = p;
            x = guest_exec(&rn, 1, &wall);
            if (x.r.rax != X_BADRET || x.r.rcx != UVA(ku_ipc) || x.r.rsp != G_KSTACK0)
                return probe_fail("invalid sysret stack or flags stopped on kernel stack");
        }
    }
    printf("META trap_probe_sysret_noncanonical refused\nMETA trap_probe_sysret_stack refused\n"
           "META trap_probe_sysret_flags refused\n");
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

/* Check mixed groups and bitmap edges without installing the synthetic PTEs in a vCPU. */
static int respawn_sparse_probe(int impl) {
    _Alignas(8) uint8_t caps[LEN_B_RESP_CTX] = {0}, bm[LEN_BM] = {0}, dom[8192] = {0};
    bm[0] = 0xff;
    bm[1] = 1;
    bm[7] = 0x80;
    bm[8] = 1;
    bm[LEN_BM - 1] = 0x80;
    p64(dom, 0, CODE_PTE(F_CODE0));
    p64(dom, 8, UPTE(8) | PTE_OWN);
    p64(dom, 24, UPTE(63) | PTE_OWN);
    p64(dom, 32, UPTE(64) | PTE_OWN);
    p64(dom, 2040, UPTE(F_ASTACK) | PTE_OWN); /* outside dynamic pool: do not free */
    p64(dom, 4088, UPTE(POOL_FRAMES - 1) | PTE_OWN);
    if (hcall(impl, H_RESPAWN, (uintptr_t)caps, sizeof caps, (uintptr_t)bm, sizeof bm,
              (uintptr_t)dom, sizeof dom) != -2 || bm[0] != 0xff)
        return probe_fail("mixed respawn teardown did not protect static frames");
    for (unsigned i = 1; i < sizeof bm; ++i)
        if (bm[i]) return probe_fail("mixed respawn teardown left a dynamic frame");
    for (unsigned i = 0; i <= 4160; i += 8)
        if (g64(dom, i)) return probe_fail("mixed respawn teardown left a PTE or reservation");
    return 0;
}

/* Exercise complete teardown and both partial-reservation rollbacks on the real fault path. */
static int respawn_probes(int impl) {
    if (respawn_sparse_probe(impl)) return 1;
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
    if (single_vcpu) return 0;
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
        vio_faults != 9 || vio.requests != 2 || vio_run_requests != 2) {
        exit_dump("virtio probe", &x);
        fprintf(stderr,
                "kvm_md_bench: virtio probe r12=%#llx r14=%#llx r15=%llu faults=%" PRIu64 " requests=%" PRIu64
                " run_requests=%" PRIu64 "\n",
                (unsigned long long)x.r.r12, (unsigned long long)x.r.r14, (unsigned long long)x.r.r15, vio_faults,
                vio.requests, vio_run_requests);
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
        if (mapping_probe(impl) || paging_probes(impl) || respawn_probes(impl) || ipc_hardening_probes(impl) ||
            virtio_probes(impl)) return -1;
        printf("META hardening_%s mapping_permissions page_prepare_zero_bounds respawn_full_pt_rollback_epochs ipc_wrap_status%s "
               "virtio_hostile_driver_9_refused\n", impl_names[impl], single_vcpu ? "" : "_smp_eoi");
    }
    return 0;
}

/* The TLB is real on one vCPU: after retargeting U_SHOOT's PTE without INVLPG the cached translation
 * still reads the old frame (counted over 1000 tries); after INVLPG it reads the new one (else the run
 * fails). A nested-virtualization exit in between flushes the TLB, so the count may be below 1000. */
static int tlb_probe(void) {
    Run rn = {W_IPC, I_C, vmg.pcid, P_TLB, UVA(ku_probe_tlb)};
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
    uint64_t sample = g64(vmg.mem, G_KSTATE + KS_MBOX + MBOX_SHOOT_SAMPLE);
    uint64_t last = g64(vmg.mem, G_KSTATE + KS_MBOX + 72);
    if (x.r.rax != SYS_EXIT || (sample != VAL_A && sample != VAL_B) || (last != VAL_A && last != VAL_B) ||
        (x.r.rbx == 0 && x.r.rsi != guest_expected(W_SHOOT, (uint64_t)n))) {
        exit_dump("shootdown control", &x);
        kmd_cleanup_all();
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

static void kmd_cleanup_all(void) {
    if (!kmd_is_main_thread()) return;
    if (t1_started) {
        t1_stop();
        pthread_kill(t1_thread, SIGUSR1);
        struct timespec ts;
        if (clock_gettime(CLOCK_REALTIME, &ts) == 0) {
            ts.tv_sec += 3;
            if (pthread_timedjoin_np(t1_thread, NULL, &ts) != 0) {
                /* Bounded teardown: leave shared mappings alive for kernel reclaim on process exit. */
                return;
            }
        } else {
            alarm(5);
            pthread_join(t1_thread, NULL);
        }
        t1_started = 0;
    }
    guest_close(&vmg);
    if (sip_mem) {
        free(sip_mem);
        sip_mem = NULL;
    }
    if (aos.bytes && aos.bytes != MAP_FAILED && aos.size > 0) {
        munmap(aos.bytes, aos.size);
        aos.bytes = NULL;
        aos.size = 0;
    }
}

void die(const char *what) {
    int err = errno;
    fprintf(stderr, "kvm_md_bench: %s: %s\n", what, strerror(err));
    fflush(stderr);
    if (!kmd_is_main_thread()) _exit(1);
    kmd_cleanup_all();
    exit(1);
}

void pin_self(int cpu) {
    cpu_set_t set;
    CPU_ZERO(&set);
    CPU_SET(cpu, &set);
    if (sched_setaffinity(0, sizeof set, &set)) die("sched_setaffinity");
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
        printf("META guest_pcid %d\nMETA guest_invpcid %d\nMETA guest_smep %d\nMETA guest_smap %d\nMETA guest_umip %d\n",
               vmg.pcid, vmg.invpcid, vmg.smep, vmg.smap, vmg.umip);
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
    return !(single_vcpu && is_smp(w)) && (!only || !*only || !strcmp(only, wl_names[w]));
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

enum kmd_mode { MODE_BENCH, MODE_PROBE, MODE_WITNESS, MODE_VERIFY, MODE_IO_TEST };

typedef struct {
    enum kmd_mode mode;
    const char *kernel_path;
    const char *offsets_path;
    const char *layout_path;
    const char *kvm_dev;
    uint64_t io_case;
    uint64_t timeout_sec;
    int rounds;
    int64_t iters;
    int cpu0, cpu1;
    bool custom_kvm_dev;
    bool has_io_case;
    bool has_cpu0, has_cpu1;
    bool no_kvm;
} KmdOpts;

static _Noreturn void usage(const char *prog) {
    fprintf(stderr,
            "Usage: %s AOS_ELF AOS_OFFSETS ROUNDS ITERS CPU0 CPU1 [--no-kvm]\n"
            "       %s [--kernel ELF --offsets FILE --layout FILE] [--kvm-dev PATH]\n"
            "          [--timeout 1..3600] [--io-case 0..3] [--cpu0 N] [--cpu1 N]\n"
            "          probe|witness|verify|io_test\n",
            prog, prog);
    exit(2);
}

static void default_cpus_from_affinity(int *cpu0, int *cpu1) {
    cpu_set_t set;
    CPU_ZERO(&set);
    if (sched_getaffinity(0, sizeof set, &set) == 0) {
        int found = 0, pick[2] = {0, 1};
        for (int c = 0; c < CPU_SETSIZE && found < 2; ++c)
            if (CPU_ISSET(c, &set)) pick[found++] = c;
        if (found == 2) {
            *cpu0 = pick[0];
            *cpu1 = pick[1];
            return;
        }
        if (found == 1) {
            *cpu0 = pick[0];
            *cpu1 = pick[0];
            single_vcpu = 1;
            return;
        }
    }
    *cpu0 = 0;
    *cpu1 = 1;
}

static void parse_cli_args(int argc, char **argv, KmdOpts *o) {
    const char *prog = (argc > 0 && argv[0]) ? argv[0] : "kvm_md_bench";
    memset(o, 0, sizeof *o);
    o->kvm_dev = "/dev/kvm";
    bool have_timeout = false;
    const char *pos[8];
    int npos = 0;

    for (int i = 1; i < argc; ++i) {
        const char *a = argv[i];
        if (!strcmp(a, "--kernel")) {
            if (o->kernel_path || i + 1 >= argc || !kmd_path_arg_valid(argv[i + 1])) usage(prog);
            o->kernel_path = argv[++i];
        } else if (!strcmp(a, "--offsets")) {
            if (o->offsets_path || i + 1 >= argc || !kmd_path_arg_valid(argv[i + 1])) usage(prog);
            o->offsets_path = argv[++i];
        } else if (!strcmp(a, "--layout")) {
            if (o->layout_path || i + 1 >= argc || !kmd_path_arg_valid(argv[i + 1])) usage(prog);
            o->layout_path = argv[++i];
        } else if (!strcmp(a, "--kvm-dev")) {
            if (o->custom_kvm_dev || i + 1 >= argc || !kmd_path_arg_valid(argv[i + 1])) usage(prog);
            o->kvm_dev = argv[++i];
            o->custom_kvm_dev = true;
        } else if (!strcmp(a, "--timeout")) {
            if (have_timeout || i + 1 >= argc || !kmd_parse_u64_range(argv[i + 1], 1u, 3600u, &o->timeout_sec))
                usage(prog);
            have_timeout = true;
            ++i;
        } else if (!strcmp(a, "--io-case")) {
            if (o->has_io_case || i + 1 >= argc || !kmd_parse_u64_range(argv[i + 1], 0u, 3u, &o->io_case))
                usage(prog);
            o->has_io_case = true;
            ++i;
        } else if (!strcmp(a, "--cpu0")) {
            uint64_t v = 0;
            if (o->has_cpu0 || i + 1 >= argc || !kmd_parse_u64_range(argv[i + 1], 0u, CPU_SETSIZE - 1, &v))
                usage(prog);
            o->cpu0 = (int)v;
            o->has_cpu0 = true;
            ++i;
        } else if (!strcmp(a, "--cpu1")) {
            uint64_t v = 0;
            if (o->has_cpu1 || i + 1 >= argc || !kmd_parse_u64_range(argv[i + 1], 0u, CPU_SETSIZE - 1, &v))
                usage(prog);
            o->cpu1 = (int)v;
            o->has_cpu1 = true;
            ++i;
        } else if (!strcmp(a, "--no-kvm")) {
            if (o->no_kvm) usage(prog);
            o->no_kvm = true;
        } else if (a[0] == '-') {
            usage(prog);
        } else {
            if (npos >= 6) usage(prog);
            pos[npos++] = a;
        }
    }

    if (npos == 1) {
        if (o->no_kvm) usage(prog);
        if (!strcmp(pos[0], "probe")) o->mode = MODE_PROBE;
        else if (!strcmp(pos[0], "witness")) o->mode = MODE_WITNESS;
        else if (!strcmp(pos[0], "verify")) o->mode = MODE_VERIFY;
        else if (!strcmp(pos[0], "io_test")) o->mode = MODE_IO_TEST;
        else usage(prog);
        if ((o->mode == MODE_IO_TEST) != o->has_io_case) usage(prog);
        /* Require --kernel, --offsets, and --layout together so external kernels never mix with
         * embedded offsets or bypass kmd_aos_layout parity. */
        if ((o->kernel_path != NULL || o->offsets_path != NULL || o->layout_path != NULL) &&
            !(o->kernel_path != NULL && o->offsets_path != NULL && o->layout_path != NULL))
            usage(prog);
        if (!o->has_cpu0 && !o->has_cpu1) {
            default_cpus_from_affinity(&o->cpu0, &o->cpu1);
        } else if (o->has_cpu0 && !o->has_cpu1) {
            o->cpu1 = o->cpu0;
            single_vcpu = 1;
        } else if (!o->has_cpu0 && o->has_cpu1) {
            usage(prog);
        }
        return;
    }

    if (npos == 6 && !o->kernel_path && !o->offsets_path && !o->has_io_case && !o->has_cpu0 && !o->has_cpu1) {
        o->mode = MODE_BENCH;
        if (!kmd_path_arg_valid(pos[0]) || !kmd_path_arg_valid(pos[1])) usage(prog);
        o->kernel_path = pos[0];
        o->offsets_path = pos[1];
        uint64_t r = 0, it = 0, c0 = 0, c1 = 0;
        if (!kmd_parse_u64_range(pos[2], 1u, 99u, &r) ||
            !kmd_parse_u64_range(pos[3], 1000u, 50000000u, &it) ||
            !kmd_parse_u64_range(pos[4], 0u, CPU_SETSIZE - 1, &c0) ||
            !kmd_parse_u64_range(pos[5], 0u, CPU_SETSIZE - 1, &c1))
            usage(prog);
        o->rounds = (int)r;
        o->iters = (int64_t)it;
        o->cpu0 = (int)c0;
        o->cpu1 = (int)c1;
        return;
    }

    usage(prog);
}

static int run_verify_mode(void) {
    if (transport_probe() || witness_probes(NULL, 1) || trap_probes() || isolation_probes(I_AOS) ||
        isolation_probes(I_C) || tlb_probe() || hardening_probes())
        return 1;
    uint64_t fz = fuzz(I_C, 200000);
    if (fuzz(I_AOS, 200000) != fz) {
        fprintf(stderr, "kvm_md_bench: differential fuzz mismatch\n");
        return 1;
    }
    if (!single_vcpu) shootdown_control(500);
    const int64_t base_n = 20000;
    int checked = 0;
    for (int w = 0; w < W_COUNT; ++w) {
        if (single_vcpu && is_smp(w)) continue;
        int64_t wn = base_n / wl_arms[w].div;
        if (wn < 200) wn = 200;
        uint64_t want = 0;
        int have = 0;
        for (int k = 0; k < wl_arms[w].n; ++k) {
            const Arm *a = &wl_arms[w].a[k];
            if (!arm_ok(a, 1) || is_floor(a)) continue;
            Result r = run_arm(w, a, wn);
            if (!have) want = r.sum, have = 1;
            else if (r.sum != want) {
                fprintf(stderr, "kvm_md_bench: verify checksum mismatch %s/%s: %016" PRIx64 " != %016" PRIx64 "\n",
                        wl_names[w], a->name, r.sum, want);
                return 1;
            }
        }
        if (have) ++checked;
    }
    const int expected_wl = single_vcpu ? (W_COUNT - 3) : W_COUNT;
    if (checked != expected_wl) {
        fprintf(stderr, "kvm_md_bench: verify checked %d workloads, expected %d\n", checked, expected_wl);
        return 1;
    }
    printf("verify ok workloads=%d expected=%d aos_c_parity=ok fuzz_hash=%016" PRIx64 "\n", checked, expected_wl, fz);
    return 0;
}

int main(int argc, char **argv) {
    main_tid = pthread_self();
    main_tid_set = 1;
    if (argc == 2 && !strcmp(argv[1], "--segv-child")) linux_segv_child();
    if (argc > 1 && !strcmp(argv[1], "--linux-arm")) return linux_arm_main(argc, argv);

    KmdOpts opts;
    parse_cli_args(argc, argv, &opts);

    /* Install SIGALRM (and wake-only SIGUSR1 for bounded vCPU1 teardown) BEFORE arming any alarm(). */
    struct sigaction sa = {.sa_handler = guest_timed_out};
    sigemptyset(&sa.sa_mask);
    if (sigaction(SIGALRM, &sa, NULL)) die("sigaction SIGALRM");
    struct sigaction sa_wake = {.sa_handler = kmd_wake_handler};
    sigemptyset(&sa_wake.sa_mask);
    if (sigaction(SIGUSR1, &sa_wake, NULL)) die("sigaction SIGUSR1");
    sigset_t kicks;
    sigemptyset(&kicks);
    sigaddset(&kicks, SIGUSR1);
    int mask_err = pthread_sigmask(SIG_BLOCK, &kicks, NULL);
    if (mask_err) {
        errno = mask_err;
        die("pthread_sigmask SIGUSR1");
    }
    sigset_t alrm_unblock;
    sigemptyset(&alrm_unblock);
    sigaddset(&alrm_unblock, SIGALRM);
    int alrm_err = pthread_sigmask(SIG_UNBLOCK, &alrm_unblock, NULL);
    if (alrm_err) {
        errno = alrm_err;
        die("pthread_sigmask SIGALRM");
    }
    if (opts.timeout_sec > 0u) {
        global_deadline_ns = now_ns() + (int64_t)opts.timeout_sec * 1000000000LL;
        alarm((unsigned int)opts.timeout_sec);
    }

    if (env_one("KMD_SINGLE_VCPU")) single_vcpu = 1;
    if (opts.mode == MODE_BENCH) {
        if ((!single_vcpu && opts.cpu0 == opts.cpu1) || (single_vcpu && opts.cpu0 != opts.cpu1)) {
            fprintf(stderr, "Usage: kvm_md_bench: CPU0 and CPU1 must differ unless KMD_SINGLE_VCPU=1\n");
            return 2;
        }
    } else if (opts.mode == MODE_PROBE || opts.mode == MODE_WITNESS || opts.mode == MODE_IO_TEST) {
        single_vcpu = 1;
    } else if (opts.cpu0 == opts.cpu1) {
        single_vcpu = 1;
    }

    setvbuf(stdout, NULL, _IOLBF, 0);

    /* Validate-then-copy ELF64 guest kernel + offsets + layout BEFORE opening /dev/kvm. */
    load_aos_pre_kvm(opts.kernel_path, opts.offsets_path, opts.layout_path);

    pin_self(opts.cpu0);
    sip_mem = aligned_alloc(4096, G_MEM_SIZE);
    if (!sip_mem) die("aligned_alloc");
    t1.cpu = opts.cpu1;

    int kvm_ok = !opts.no_kvm && guest_open(&vmg, opts.kvm_dev) == 0;
    if (opts.no_kvm) kvm_skip_reason = "--no-kvm";

    if (!kvm_ok && opts.mode != MODE_BENCH) {
        const char *why = kvm_skip_reason ? kvm_skip_reason : "/dev/kvm unavailable";
        if (env_one("KMD_REQUIRE_KVM")) kmd_fail_exit(why);
        if (opts.mode == MODE_PROBE && !opts.custom_kvm_dev) kmd_probe_skip(why);
        kmd_no_kvm_exit(why, vmg.open_errno);
    }

    if (kvm_ok && !single_vcpu) {
        if (pthread_create(&t1_thread, NULL, vcpu1_main, NULL)) die("pthread_create");
        t1_started = 1;
    }

    if (opts.mode == MODE_IO_TEST) {
        Exit x;
        memset(&x, 0, sizeof x);
        kmd_arm_watchdog(30);
        vcpu_sregs(&vmg, 0, 0);
        vcpu_start(0, (uint64_t)(uintptr_t)kmd_io_test, opts.io_case, 0);
        vcpu_go(0, &x);
        kmd_restore_watchdog();
        kmd_fail_exit("io_test guest unexpectedly completed without policy abort");
    }

    if (opts.mode == MODE_PROBE) {
        WitnessResult wr;
        if (witness_probes(&wr, 0) != 0) kmd_fail_exit("probe witness checks failed");
        if (vmg.tsc_khz == 0 && env_one("KMD_REQUIRE_KVM")) kmd_fail_exit("KVM_GET_TSC_KHZ unavailable");
        if (vmg.tsc_khz == 0 && !opts.custom_kvm_dev) kmd_probe_skip("KVM_GET_TSC_KHZ unavailable");
        if (vmg.tsc_khz == 0) kmd_fail_exit("KVM_GET_TSC_KHZ unavailable");
        puts("ok");
        kmd_cleanup_all();
        return 0;
    }

    if (opts.mode == MODE_WITNESS) {
        WitnessResult wr;
        if (witness_probes(&wr, 0) != 0) kmd_fail_exit("witness checks failed");
        printf("witness ok idt_vectors=%" PRIu64 " dirty_traps=%" PRIu64 " flag_leaks=%" PRIu64
               " umip=%d umip_gp=%" PRIu64 " umip_vec=%" PRIu64 " smep=%d smap=%d\n",
               wr.idt_vectors, wr.dirty_traps, wr.flag_leaks, vmg.umip, wr.umip_gp, wr.umip_vec,
               vmg.smep, vmg.smap);
        kmd_cleanup_all();
        return 0;
    }

    if (opts.mode == MODE_VERIFY) {
        int rc = run_verify_mode();
        kmd_cleanup_all();
        return rc;
    }

    if (transport_probe()) {
        kmd_cleanup_all();
        return 1;
    }
    uint64_t host_khz = calibrate_tsc_khz();
    uint64_t khz = kvm_ok && vmg.tsc_khz ? vmg.tsc_khz : host_khz;
    print_meta(opts.cpu0, opts.cpu1, khz, kvm_ok);
    printf("META host_tsc_khz %" PRIu64 "\n", host_khz);
    if (!kvm_ok) {
        printf("SKIP %s\n", kvm_skip_reason ? kvm_skip_reason : "/dev/kvm unavailable");
        if (env_one("KMD_REQUIRE_KVM"))
            kmd_fail_exit(kvm_skip_reason ? kvm_skip_reason : "/dev/kvm unavailable");
        if (opts.custom_kvm_dev)
            kmd_no_kvm_exit(kvm_skip_reason ? kvm_skip_reason : "/dev/kvm unavailable", vmg.open_errno);
    } else if (!vmg.pcid) printf("SKIP guest CPUID lacks PCID (PCID arms)\n");
    if (single_vcpu) printf("SKIP K3 SMP arms and probes: single-vCPU mode\n");
    if (kvm_ok && (witness_probes(NULL, 1) || trap_probes() || isolation_probes(I_AOS) || isolation_probes(I_C) ||
                   tlb_probe() || hardening_probes())) {
        kmd_cleanup_all();
        return 1;
    }
    uint64_t fz = fuzz(I_C, 200000);
    if (fuzz(I_AOS, 200000) != fz) {
        fprintf(stderr, "kvm_md_bench: differential fuzz mismatch\n");
        kmd_cleanup_all();
        return 1;
    }
    printf("META fuzz_steps 200000\nMETA fuzz_hash %016" PRIx64 "\n", fz);
    if (kvm_ok && !single_vcpu) shootdown_control(2000);
    /* Warm-up and oracle: every non-floor arm of a workload must agree before timing. */
    uint64_t expect[W_COUNT] = {0};
    int have[W_COUNT] = {0};
    for (int w = 0; w < W_COUNT; ++w) {
        int64_t wn = opts.iters / wl_arms[w].div;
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
                kmd_cleanup_all();
                return 1;
            }
        }
        if (have[w]) printf("META checksum_%s %016" PRIx64 "\n", wl_names[w], expect[w]);
    }
    for (int round = 0; round < opts.rounds; ++round) {
        for (int w = 0; w < W_COUNT; ++w) {
            int64_t wn = opts.iters / wl_arms[w].div;
            if (!wl_on(w)) continue;
            fprintf(stderr, "  round %d/%d guest/SIP %s (%" PRId64 " iterations/arm)\n",
                    round + 1, opts.rounds, wl_names[w], wn);
            for (int j = 0; j < wl_arms[w].n; ++j) {
                const Arm *a = &wl_arms[w].a[(j + round) % wl_arms[w].n];
                if (!arm_ok(a, kvm_ok)) continue;
                Result r = run_arm(w, a, wn);
                if (!is_floor(a) && r.sum != expect[w]) {
                    fprintf(stderr, "kvm_md_bench: checksum drift %s/%s\n", wl_names[w], a->name);
                    kmd_cleanup_all();
                    return 1;
                }
                emit(a->sip ? "sip" : "guest", wl_names[w], a->name, round, wn, wl_ops[w], r);
            }
        }
        for (int li = 0; li < linux_arm_count; ++li) {
            int l = (li + round) % linux_arm_count;
            if (getenv("KMD_NO_LINUX") || (single_vcpu && !strncmp(linux_arms[l].workload, "smp_", 4)) ||
                (getenv("KMD_ONLY") && *getenv("KMD_ONLY") &&
                                           strcmp(getenv("KMD_ONLY"), linux_arms[l].workload)))
                continue;
            int64_t ln = opts.iters / linux_arms[l].div;
            if (ln < 1) ln = 1;
            fprintf(stderr, "  round %d/%d Linux %s/%s (%" PRId64 " iterations)\n",
                    round + 1, opts.rounds, linux_arms[l].workload, linux_arms[l].name, ln);
            Result r;
            const char *why = NULL;
            if (linux_run(l, ln, opts.cpu0, opts.cpu1, &r, &why)) {
                if (round == 0) printf("SKIP linux %s %s: %s\n", linux_arms[l].workload, linux_arms[l].name, why);
                continue;
            }
            if (round == 0 && why && *why) printf("META linux_note_%s %s\n", linux_arms[l].name, why);
            if (r.sum != linux_expect(l, ln)) {
                fprintf(stderr, "kvm_md_bench: linux arm %s checksum %016" PRIx64 " != %016" PRIx64 "\n",
                        linux_arms[l].name, r.sum, linux_expect(l, ln));
                kmd_cleanup_all();
                return 1;
            }
            emit("linux", linux_arms[l].workload, linux_arms[l].name, round, ln, linux_arms[l].ops, r);
        }
    }
    if (kvm_ok && !single_vcpu) kmd_arm_watchdog(30);
    kmd_cleanup_all();
    alarm(0);
    return 0;
}
