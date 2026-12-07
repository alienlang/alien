/* AlienOS /dev/kvm syscall & microkernel benchmark (zero dependencies beyond Linux + a C11 compiler).
 *
 * Boots one 64-bit long-mode x86-64 guest with a real GDT, IDT, TSS, 4-level page tables (Ring-0
 * supervisor pages, Ring-3 user pages) and STAR/LSTAR/SFMASK, enters Ring 3 with SYSRET, and times
 * Ring-3 loops that issue hardware SYSCALL into one shared Ring-0 entry stub. The stub dispatches
 * the syscall number through a 64-byte descriptor table to a kernel handler, so the AlienOS arm
 * (Typed Alien-S machine code emitted by kvm_os_kernels.aln) and the bare-metal C arms run under the
 * identical stub, page tables and user loops. Timing uses guest RDTSC inside Ring 3.
 * The same handlers are also called directly on the host (no ring switch), and host Linux syscalls
 * are timed on the same pinned CPU. Every arm of a workload must produce the same checksum
 * (sum of syscall results folded with an FNV-1a hash of the final kernel state).
 *
 * Build: gcc -std=gnu11 -O3 -Wall -Wextra -Werror -no-pie -fno-stack-protector kvm_os_bench.c
 * Usage: kvm_os_bench AOS_ELF AOS_OFFSETS ROUNDS ITERS CPU [BEFORE_ELF BEFORE_OFFSETS] [--no-kvm]
 * Output: META/SKIP/SAMPLE lines on stdout (parsed by bench/alien_os/run_kvm_bench.aln). */
#define _GNU_SOURCE
#include <asm/prctl.h>
#include <elf.h>
#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
#include <linux/kvm.h>
#include <sched.h>
#include <signal.h>
#include <stddef.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/auxv.h>
#include <sys/eventfd.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <sys/personality.h>
#include <sys/prctl.h>
#include <sys/stat.h>
#include <sys/syscall.h>
#include <sys/utsname.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

#if defined(__SANITIZE_ADDRESS__) || defined(__SANITIZE_UNDEFINED__)
#define KVM_SANITIZED 1
#elif defined(__has_feature)
#if __has_feature(address_sanitizer) || __has_feature(undefined_behavior_sanitizer)
#define KVM_SANITIZED 1
#endif
#endif
#ifndef KVM_SANITIZED
#define KVM_SANITIZED 0
#endif

/* Guest physical == guest virtual layout (W^X, unmapped NULL page, 2 MiB code windows). */
#define G_PML4 0x1000
#define G_PDPT 0x2000
#define G_PD 0x3000
#define G_GDT 0x4000
#define G_IDT 0x4100
#define G_TSS 0x5000
#define G_KTABLE 0x6000
#define G_SAVED_RSP 0x7f80 /* low 12 bits clear of the kernel state, table and stack slots (no 4K aliasing) */
#define G_EXC 0x8000
#define G_GSAREA 0x9000
#define G_PT0 0xa000 /* unmaps NULL and marks supervisor data/stack NX */
#define G_PT_IMG 0xb000 /* four contiguous PTs for the host and Alien-S image windows (PDEs 2..5) */
#define G_STATE 0x10000
#define G_KSTACK_TOP 0x1ff000
#define G_EXC_STACK_TOP 0x2ff000
#define G_IMG_LO 0x400000
#define G_IMG_HI 0x800000
#define G_AOS 0x800000
#define G_AOSB 0xa00000
#define G_AOS_HI 0xc00000
#define G_USER 0x1000000
#define G_USER_STACK_TOP 0x13f0000 /* separate PDE (9) from user code (PDE 8) for hardware W^X */
#define G_USER_PDE 8
#define G_USER_STACK_PDE 9
#define G_MEM_SIZE 0x2000000
#define G_PAGE 4096u
#define G_PDE_SIZE (1u << 21)
#define G_PTE_P 1u
#define G_PTE_RW 2u
#define G_PTE_NX (UINT64_C(1) << 63)
#define AOS_VBASE UINT64_C(0x400000)
#define CR0_WP (1u << 16)
#define CR4_SMEP (1u << 20)
#define CR4_SMAP (1u << 21)
#define EFER_NXE (1u << 11)
#define MSR_EFER 0xc0000080u
#define MSR_STAR 0xc0000081u
#define MSR_LSTAR 0xc0000082u
#define MSR_CSTAR 0xc0000083u
#define MSR_SFMASK 0xc0000084u
#define KNOPS 9
#define KLEAFS 10
#define OP_EXIT 0x100
#define OP_FAULT 0x1ff
#define OP_ALIEN_TRAP 60
#define KADDR_MASK UINT64_C(4503599627366400)
_Static_assert(G_IMG_HI == G_AOS && G_IMG_HI - G_IMG_LO == 2 * G_PDE_SIZE &&
               G_AOSB - G_AOS == G_PDE_SIZE && G_AOS_HI - G_AOSB == G_PDE_SIZE &&
               G_PT_IMG + 4 * G_PAGE <= G_STATE, "guest image page table layout");

/* Kernel state block: bitmap, object table, capability slots, IPC ring, page table. */
#define ST_BM 0x000
#define ST_OBJS 0x040
#define ST_CAPS 0x100
#define ST_RING 0x200
#define ST_PT 0x400
#define ST_SIZE 0xc00
#define LEN_BM 16
#define LEN_OBJS 128
#define LEN_CAPS 256
#define LEN_RING (16 + 8 * 24)
#define LEN_PT 2048

#define STR2(x) #x
#define STR(x) STR2(x)

#if defined(__has_attribute)
#if __has_attribute(no_stack_protector)
#define NOSSP __attribute__((no_stack_protector))
#endif
#endif
#ifndef NOSSP
#define NOSSP
#endif

/* noipa keeps a real call boundary; clang (sanitizer builds) only offers noinline. */
#if defined(__clang__)
#define NOIPA __attribute__((noinline))
#else
#define NOIPA __attribute__((noipa))
#endif

typedef int64_t (*khandler_fn)(int64_t, int64_t, uint8_t *, int64_t, const uint8_t *, int64_t);
typedef int64_t (*lf_ipc_push_fn)(uint8_t *, int64_t, int64_t, uint64_t, uint64_t, uint64_t);
typedef struct { uint64_t fn, p1, l1, p2, l2, pad[3]; } KDesc;
_Static_assert(sizeof(KDesc) == 64, "descriptor stride is hard-coded in the entry stub");

#define KHANDLER static NOIPA __attribute__((used, aligned(64))) NOSSP
#define CK_SUFFIX inl
#define CK_LEAF static inline NOSSP
#include "kvm_c_kernel.h"
#undef CK_SUFFIX
#undef CK_LEAF
#define CK_SUFFIX ipa
#define CK_LEAF static NOIPA NOSSP
#include "kvm_c_kernel.h"
#undef CK_SUFFIX
#undef CK_LEAF

/* ---- Ring-0 stubs (supervisor pages; the host image is mapped at the same guest address) ---- */
extern const char kvm_kstart[], kvm_syscall_entry[], kvm_raw_entry[], kvm_exc_stubs[], kvm_exc_stubs_end[];
__asm__(".text\n"
        ".p2align 6\n"
        "kvm_kstart:\n" /* rsi = iterations, rdx = Ring-3 entry; enter Ring 3 with SYSRET. */
        "  mov $" STR(G_USER_STACK_TOP) ", %rsp\n"
        "  mov %rdx, %rcx\n"
        "  mov $0x202, %r11d\n"
        "  sysretq\n"
        ".p2align 6\n"
        "kvm_syscall_entry:\n" /* rax = number, rdi/rsi = args; rcx/r11 = user rip/rflags. */
        "  movq %rsp, " STR(G_SAVED_RSP) "\n"
        "  mov $" STR(G_KSTACK_TOP) ", %rsp\n"
        "  push %rcx\n"
        "  push %r11\n"
        "  cmp $" STR(KNOPS) ", %rax\n"
        "  jae 9f\n"
        "  mov %rax, %r10\n"
        "  shl $6, %r10\n"
        "  mov " STR(G_KTABLE) "+8(%r10), %rdx\n"
        "  mov " STR(G_KTABLE) "+16(%r10), %rcx\n"
        "  mov " STR(G_KTABLE) "+24(%r10), %r8\n"
        "  mov " STR(G_KTABLE) "+32(%r10), %r9\n"
        "  call *" STR(G_KTABLE) "(%r10)\n"
        "  pop %r11\n"
        "  pop %rcx\n"
        "  movq " STR(G_SAVED_RSP) ", %rsp\n"
        "  sysretq\n"
        "9: hlt\n" /* exit (rax = OP_EXIT) or fatal number such as the Alien-S trap (rax = 60). */
        "  jmp 9b\n"
        ".p2align 6\n"
        "kvm_raw_entry:\n" /* hardware floor: SYSCALL straight back to SYSRET. */
        "  cmp $" STR(OP_EXIT) ", %eax\n"
        "  je 9f\n"
        "  sysretq\n"
        "9: hlt\n"
        "  jmp 9b\n"
        ".p2align 4\n"
        "kvm_exc_stubs:\n" /* IDT gates do not clear DF/AC (SFMASK only covers SYSCALL); clear both first. */
        ".irp v,0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31\n"
        ".p2align 4\n"
        "  cld\n"
        "  clac\n"
        "  pushq $\\v\n"
        "  jmp kvm_exc_common\n"
        ".endr\n"
        ".p2align 4\n"
        "kvm_exc_stubs_end:\n"
        "kvm_exc_common:\n"
        "  popq " STR(G_EXC) "\n"
        "  mov (%rsp), %rax\n"
        "  mov %rax, " STR(G_EXC) "+8\n"
        "  mov 8(%rsp), %rax\n"
        "  mov %rax, " STR(G_EXC) "+16\n"
        "  mov $" STR(OP_FAULT) ", %eax\n"
        "8: hlt\n"
        "  jmp 8b\n");

/* ---- Ring-3 user loops (copied to the user page; position independent) ----
 * In: rsi = iterations. r12 = i, r13 = n, r14 = sum, r15 = start TSC. Exit: rdi = cycles, rsi = sum. */
extern const char __start_guest_user[], __stop_guest_user[];
extern const char ku_null[], ku_cap[], ku_frame[], ku_pte[], ku_ipc[], ku_caplife[], ku_probe_u32[];
#define U_HEAD(name) ".p2align 6\n" #name ":\n  mov %rsi, %r13\n  xor %r12d, %r12d\n  xor %r14d, %r14d\n"
#define U_TSC0 "  lfence\n  rdtsc\n  lfence\n  shl $32, %rdx\n  or %rdx, %rax\n  mov %rax, %r15\n.p2align 5\n1:\n"
#define U_TAIL                                                                                          \
    "  inc %r12\n  cmp %r13, %r12\n  jb 1b\n  lfence\n  rdtsc\n  shl $32, %rdx\n  or %rdx, %rax\n"     \
    "  sub %r15, %rax\n  mov %rax, %rdi\n  mov %r14, %rsi\n  mov $" STR(OP_EXIT) ", %eax\n  syscall\n" \
    "  ud2\n"
#define U_SC(op) "  mov $" #op ", %eax\n  mov %r12, %rdi\n  syscall\n  add %rax, %r14\n"
__asm__(".pushsection guest_user,\"ax\",@progbits\n"
        U_HEAD(ku_null) U_TSC0 U_SC(0) U_TAIL
        U_HEAD(ku_cap)
        "  xor %ebx, %ebx\n2:\n  mov $7, %eax\n  mov %rbx, %rdi\n  syscall\n  inc %rbx\n  cmp $8, %rbx\n  jb 2b\n"
        U_TSC0 U_SC(1) U_TAIL
        U_HEAD(ku_frame) U_TSC0
        "  mov $2, %eax\n  syscall\n  add %rax, %r14\n  mov %rax, %rdi\n  mov $3, %eax\n  syscall\n"
        "  add %rax, %r14\n" U_TAIL
        U_HEAD(ku_pte) U_TSC0
        "  mov $4, %eax\n  mov %r12, %rdi\n  mov %r12, %rsi\n  syscall\n  add %rax, %r14\n" U_TAIL
        U_HEAD(ku_ipc) U_TSC0 U_SC(5) "  mov $6, %eax\n  syscall\n  add %rax, %r14\n" U_TAIL
        U_HEAD(ku_caplife) U_TSC0 U_SC(7) U_SC(1) U_SC(8) U_TAIL
        ".p2align 6\nku_probe_u32:\n"
        "  mov $5, %eax\n"
        "  mov $" STR(G_STATE) "+" STR(ST_RING) ", %rdi\n"
        "  mov $" STR(LEN_RING) ", %rsi\n"
        "  syscall\n"
        "  mov $" STR(OP_EXIT) ", %eax\n"
        "  syscall\n"
        "  ud2\n"
        ".popsection\n");

enum { K_NULL, K_CAP, K_FRAME, K_PTE, K_IPC, K_CAPLIFE, K_COUNT };
static const char *const kind_names[K_COUNT] = {"null", "cap_check", "frame_alloc_free",
                                                "pte_map", "ipc_send_recv", "cap_mint_check_revoke"};
static const int kind_syscalls[K_COUNT] = {1, 1, 2, 1, 2, 3};
static const char *const kind_user[K_COUNT] = {ku_null, ku_cap, ku_frame, ku_pte, ku_ipc, ku_caplife};

/* Arms that run the Layer-0 workloads: in the guest (Ring 3 -> Ring 0) or as direct host calls. */
enum { I_FLOOR, I_AOS, I_C, I_CIPA, I_AOSB };
typedef struct { const char *name; int kvm, impl; } Arm;
static const Arm arms[] = {
    {"hw_floor", 1, I_FLOOR},  {"aos_kvm", 1, I_AOS},           {"c_kvm", 1, I_C},
    {"c_noipa_kvm", 1, I_CIPA}, {"aos_before_kvm", 1, I_AOSB},   {"aos_direct", 0, I_AOS},
    {"c_direct", 0, I_C},       {"c_noipa_direct", 0, I_CIPA},   {"aos_before_direct", 0, I_AOSB},
};
#define A_COUNT ((int)(sizeof arms / sizeof arms[0]))

static uint64_t rdtsc_begin(void) {
    uint32_t lo, hi;
    __asm__ volatile("lfence\n rdtsc\n lfence" : "=a"(lo), "=d"(hi)::"memory");
    return ((uint64_t)hi << 32) | lo;
}

static uint64_t rdtsc_end(void) {
    uint32_t lo, hi;
    __asm__ volatile("lfence\n rdtsc" : "=a"(lo), "=d"(hi)::"memory");
    return ((uint64_t)hi << 32) | lo;
}

static int64_t now_ns(void) {
    struct timespec t;
    if (clock_gettime(CLOCK_MONOTONIC_RAW, &t)) abort();
    return (int64_t)t.tv_sec * 1000000000 + t.tv_nsec;
}

static void die(const char *what) {
    fprintf(stderr, "kvm_os_bench: %s: %s\n", what, strerror(errno));
    exit(1);
}

/* ---- Kernel state, descriptors and checksums (shared by host and guest arms) ---- */
static void state_init(uint8_t *st) {
    memset(st, 0, ST_SIZE);
    uint64_t full = UINT64_MAX, partial = 31;
    memcpy(st + ST_BM, &full, 8);
    memcpy(st + ST_BM + 8, &partial, 8);
    for (uint64_t i = 0; i < 8; ++i) memcpy(st + ST_OBJS + 16 * i, &(uint64_t){i + 1}, 8);
    uint32_t mask = 7;
    memcpy(st + ST_RING + 8, &mask, 4);
}

static uint64_t fold_state(uint64_t sum, const uint8_t *st) {
    uint64_t h = sum ^ UINT64_C(14695981039346656037);
    for (int i = 0; i < ST_SIZE; ++i) h = (h ^ st[i]) * UINT64_C(1099511628211);
    return h;
}

/* Binds each syscall number to its handler and the kernel objects it may touch. */
static void build_table(KDesc *tab, const uint64_t fns[KNOPS], uint64_t st) {
    static const int obj[KNOPS][4] = {
        {0, 0, 0, 0},
        {ST_CAPS, LEN_CAPS, ST_OBJS, LEN_OBJS},
        {ST_BM, LEN_BM, 0, 0},
        {ST_BM, LEN_BM, 0, 0},
        {ST_PT, LEN_PT, 0, 0},
        {ST_RING, LEN_RING, 0, 0},
        {ST_RING, LEN_RING, 0, 0},
        {ST_CAPS, LEN_CAPS, ST_OBJS, LEN_OBJS},
        {ST_CAPS, LEN_CAPS, 0, 0},
    };
    memset(tab, 0, sizeof(KDesc) * KNOPS);
    for (int op = 0; op < KNOPS; ++op) {
        tab[op].fn = fns[op];
        tab[op].p1 = st + (uint64_t)obj[op][0];
        tab[op].l1 = (uint64_t)obj[op][1];
        tab[op].p2 = st + (uint64_t)obj[op][2];
        tab[op].l2 = (uint64_t)obj[op][3];
    }
}

static inline int64_t kcall(const KDesc *t, int op, int64_t a0, int64_t a1) {
    const KDesc *d = &t[op];
    return ((khandler_fn)d->fn)(a0, a1, (uint8_t *)d->p1, (int64_t)d->l1, (const uint8_t *)d->p2,
                                (int64_t)d->l2);
}

/* Host-side twin of the Ring-3 user loops: the same syscall sequence as plain indirect calls. */
static uint64_t run_direct(const KDesc *t, int kind, int64_t n) {
    uint64_t sum = 0;
    for (int64_t i = 0; i < n; ++i) {
        switch (kind) {
        case K_NULL: sum += (uint64_t)kcall(t, 0, i, 0); break;
        case K_CAP: sum += (uint64_t)kcall(t, 1, i, 0); break;
        case K_FRAME: {
            int64_t f = kcall(t, 2, i, 0);
            sum += (uint64_t)f + (uint64_t)kcall(t, 3, f, 0);
            break;
        }
        case K_PTE: sum += (uint64_t)kcall(t, 4, i, i); break;
        case K_IPC:
            sum += (uint64_t)kcall(t, 5, i, 0);
            sum += (uint64_t)kcall(t, 6, i, 0);
            break;
        default:
            sum += (uint64_t)kcall(t, 7, i, 0);
            sum += (uint64_t)kcall(t, 1, i, 0);
            sum += (uint64_t)kcall(t, 8, i, 0);
        }
    }
    return sum;
}

/* ---- AlienOS Typed Alien-S kernel image ---- */
static const char *const aos_names[KNOPS] = {"sys_null",     "sys_cap_check", "sys_frame_alloc",
                                             "sys_frame_free", "sys_pte_map", "sys_ipc_send",
                                             "sys_ipc_recv", "sys_cap_mint",  "sys_cap_revoke"};
enum {
    LF_OBJ_EPOCH,
    LF_OBJ_INIT,
    LF_OBJ_REVOKE,
    LF_CAP_CHECK,
    LF_CAP_MINT,
    LF_CAP_REVOKE,
    LF_IPC_PUSH,
    LF_IPC_POP,
    LF_ALLOC,
    LF_FREE
};
static const char *const aos_leaf_names[KLEAFS] = {
    "obj_get_epoch", "obj_init",     "obj_revoke_all", "cap_check",        "cap_mint",
    "cap_revoke_slot", "ipc_ring_push", "ipc_ring_pop",  "phys_alloc_frame", "phys_free_frame"};
typedef struct {
    uint64_t off[KNOPS];
    uint64_t leaf_off[KLEAFS];
    uint64_t ipra_off;
    int has_leaves;
    uint8_t *bytes;
    size_t size;
} AosImage;
static AosImage aos, aosb; /* current image and the optional baseline ("before") image */

static int elf64_x86(const Elf64_Ehdr *eh) {
    return memcmp(eh->e_ident, ELFMAG, SELFMAG) == 0 && eh->e_ident[EI_CLASS] == ELFCLASS64 &&
           eh->e_ident[EI_DATA] == ELFDATA2LSB && eh->e_ident[EI_VERSION] == EV_CURRENT &&
           eh->e_version == EV_CURRENT && eh->e_machine == EM_X86_64 && eh->e_flags == 0 &&
           eh->e_ehsize == sizeof(*eh) && eh->e_phentsize == sizeof(Elf64_Phdr);
}

static int load_alignment_ok(const Elf64_Phdr *ph) {
    uint64_t diff = ph->p_vaddr ^ ph->p_offset;
    uint64_t a = ph->p_align;
    return a >= G_PAGE && (a & (a - 1)) == 0 && (diff & (a - 1)) == 0;
}

/* R is mandatory; writable and executable may not coexist even in an empty segment. */
static int load_flags_ok(unsigned flags) {
    return flags == PF_R || flags == (PF_R | PF_X) || flags == (PF_R | PF_W);
}

/* Only snapshot bounded regular files. O_NONBLOCK prevents a FIFO from blocking open before fstat. */
static int open_bounded(const char *path, size_t limit, size_t *size) {
    int fd = open(path, O_RDONLY | O_CLOEXEC | O_NONBLOCK);
    if (fd < 0) die(path);
    struct stat st;
    if (fstat(fd, &st)) die(path);
    if (!S_ISREG(st.st_mode) || st.st_size <= 0 || (uint64_t)st.st_size > limit) {
        fprintf(stderr, "kvm_os_bench: expected a bounded regular file: %s\n", path);
        exit(1);
    }
    *size = (size_t)st.st_size;
    return fd;
}

static void read_snapshot(int fd, void *dst, size_t size, const char *path) {
    size_t off = 0;
    while (off < size) {
        ssize_t n = pread(fd, (uint8_t *)dst + off, size - off, (off_t)off);
        if (n < 0 && errno == EINTR) continue;
        if (n <= 0) {
            if (n == 0) errno = EIO;
            die(path);
        }
        off += (size_t)n;
    }
    close(fd);
}

/* Strictly parses "<symbol> <uint64>" without accepting negative numbers, overflow, or trailing junk. */
static int parse_offset_line(const char *line, char *name, size_t ncap, uint64_t *off_out) {
    size_t i = 0;
    while (line[i] && line[i] != ' ' && line[i] != '\t' && line[i] != '\n' && line[i] != '\r') {
        if (i + 1 >= ncap) return -1;
        name[i] = line[i];
        ++i;
    }
    if (i == 0 || line[i] != ' ') return -1;
    name[i] = '\0';
    const char *p = line + i + 1;
    if (*p < '0' || *p > '9') return -1;
    uint64_t v = 0;
    while (*p >= '0' && *p <= '9') {
        uint64_t d = (uint64_t)(*p - '0');
        if (v > (UINT64_MAX - d) / 10) return -1;
        v = v * 10 + d;
        ++p;
    }
    if (*p != '\0') return -1;
    *off_out = v;
    return 0;
}

/* The emitter writes one RX load at offset 0, optionally followed by an empty load. No relocations. */
static int aos_layout(AosImage *img, size_t size, uint64_t *hdr_end, size_t *align) {
    Elf64_Ehdr eh;
    Elf64_Phdr ph[2];
    if (size < sizeof eh) return -1;
    memcpy(&eh, img->bytes, sizeof eh);
    if (!elf64_x86(&eh) || (eh.e_type != ET_EXEC && eh.e_type != ET_DYN) ||
        eh.e_phoff != sizeof eh || eh.e_phnum < 1 || eh.e_phnum > 2)
        return -1;
    size_t phsize = eh.e_phnum * sizeof(*ph);
    *hdr_end = sizeof eh + phsize;
    if (*hdr_end >= size) return -1;
    memcpy(ph, img->bytes + eh.e_phoff, phsize);
    uint64_t base = eh.e_type == ET_EXEC ? AOS_VBASE : 0;
    for (size_t i = 0; i < eh.e_phnum; ++i) {
        if (ph[i].p_type != PT_LOAD || ph[i].p_align > G_PDE_SIZE || !load_alignment_ok(&ph[i]) ||
            !load_flags_ok(ph[i].p_flags) || ph[i].p_offset > size || ph[i].p_filesz > size - ph[i].p_offset ||
            ph[i].p_vaddr < base || ph[i].p_vaddr - base > G_PDE_SIZE ||
            ph[i].p_memsz > G_PDE_SIZE - (ph[i].p_vaddr - base) || ph[i].p_memsz != ph[i].p_filesz)
            return -1;
    }
    if (ph[0].p_offset != 0 || ph[0].p_vaddr != base || ph[0].p_flags != (PF_R | PF_X) ||
        ph[0].p_filesz <= *hdr_end || eh.e_entry < base || eh.e_entry - base < *hdr_end ||
        eh.e_entry - base >= ph[0].p_filesz || (eh.e_phnum == 2 && ph[1].p_memsz != 0))
        return -1;
    img->size = (size_t)ph[0].p_filesz;
    *align = (size_t)ph[0].p_align;
    return 0;
}

/* Sidecar offsets are strictly increasing, with handlers in syscall order and the trap ("end") last. */
static void load_offsets(AosImage *img, const char *path, uint64_t hdr_end, int current) {
    char text[16384 + 1], name[128];
    size_t size;
    int fd = open_bounded(path, sizeof text - 1, &size);
    read_snapshot(fd, text, size, path);
    if (memchr(text, '\0', size)) goto bad;
    text[size] = '\0';
    uint64_t prev = hdr_end - 1;
    unsigned found = 0, leaves = 0;
    int end = 0;
    for (char *line = text; *line;) {
        char *next = strchr(line, '\n');
        if (next) *next++ = '\0';
        else next = text + size;
        uint64_t off;
        if (end || parse_offset_line(line, name, sizeof name, &off) || off <= prev || off >= img->size)
            goto bad;
        prev = off;
        for (int op = 0; op < KNOPS; ++op)
            if (!strcmp(name, aos_names[op])) {
                if (found != (1u << op) - 1) goto bad;
                img->off[op] = off;
                found |= 1u << op;
            }
        for (int lf = 0; lf < KLEAFS; ++lf)
            if (!strcmp(name, aos_leaf_names[lf])) {
                if (leaves & (1u << lf)) goto bad;
                img->leaf_off[lf] = off;
                leaves |= 1u << lf;
            }
        if (!strcmp(name, "os_ipra_mix")) {
            if (img->ipra_off) goto bad;
            img->ipra_off = off;
        }
        end = !strcmp(name, "end");
        line = next;
    }
    if (!end || found != (1u << KNOPS) - 1 || (leaves && leaves != (1u << KLEAFS) - 1) ||
        (current && (!leaves || !img->ipra_off)))
        goto bad;
    img->has_leaves = leaves != 0;
    return;
bad:
    fprintf(stderr, "kvm_os_bench: malformed, unordered, or incomplete offsets: %s\n", path);
    exit(1);
}

/* mmap gives at least 4 KiB alignment. Honor larger validated alignments in the direct arm as well. */
static void seal_aos(AosImage *img, size_t size, size_t align) {
    size_t rounded = (img->size + G_PAGE - 1) & ~(size_t)(G_PAGE - 1);
    if ((uintptr_t)img->bytes & (align - 1)) {
        size_t reserve = rounded + align - G_PAGE;
        uint8_t *raw = mmap(NULL, reserve, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
        if (raw == MAP_FAILED) die("mmap aligned Alien-S snapshot");
        size_t lead = -(uintptr_t)raw & (align - 1), tail = reserve - lead - rounded;
        uint8_t *aligned = raw + lead;
        if (lead && munmap(raw, lead)) die("unmap Alien-S alignment prefix");
        if (tail && munmap(aligned + rounded, tail)) die("unmap Alien-S alignment suffix");
        memcpy(aligned, img->bytes, img->size);
        if (munmap(img->bytes, size)) die("unmap original Alien-S snapshot");
        img->bytes = aligned;
    } else if (rounded < size && munmap(img->bytes + rounded, size - rounded)) {
        die("unmap Alien-S snapshot tail");
    }
    memset(img->bytes + img->size, 0, rounded - img->size);
    if (mprotect(img->bytes, rounded, PROT_READ | PROT_EXEC)) die("mprotect Alien-S snapshot RX");
}

/* Only run trusted emitted kernel code. Validate the anonymous snapshot before it becomes RX. */
static void load_aos(AosImage *img, const char *elf, const char *offsets, int current) {
    size_t size, align;
    int fd = open_bounded(elf, G_PDE_SIZE, &size);
    img->bytes = mmap(NULL, size, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    if (img->bytes == MAP_FAILED) die("mmap Alien-S snapshot");
    read_snapshot(fd, img->bytes, size, elf);
    uint64_t hdr_end;
    if (aos_layout(img, size, &hdr_end, &align)) {
        fprintf(stderr, "kvm_os_bench: bad Alien-S image: %s\n", elf);
        exit(1);
    }
    load_offsets(img, offsets, hdr_end, current);
    seal_aos(img, size, align);
}

/* ---- /dev/kvm guest ---- */
typedef struct {
    int kvm, vm, vcpu;
    uint8_t *mem;
    struct kvm_run *run;
    size_t run_size;
    uint64_t tsc_khz;
} Guest;

static const char *kvm_skip_reason;

static void guest_close(Guest *g) {
    if (g->run && g->run != MAP_FAILED) munmap(g->run, g->run_size);
    if (g->vcpu >= 0) close(g->vcpu);
    if (g->vm >= 0) close(g->vm);
    if (g->mem && g->mem != MAP_FAILED) munmap(g->mem, G_MEM_SIZE);
    if (g->kvm >= 0) close(g->kvm);
    g->kvm = g->vm = g->vcpu = -1;
    g->mem = NULL;
    g->run = NULL;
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
    fprintf(stderr, "kvm_os_bench: KVM_GET_SUPPORTED_CPUID exceeds 4096 entries\n");
    exit(1);
}

static void guest_tables(uint8_t *m) {
    uint64_t *pml4 = (uint64_t *)(m + G_PML4), *pdpt = (uint64_t *)(m + G_PDPT), *pd = (uint64_t *)(m + G_PD);
    uint64_t *pt0 = (uint64_t *)(m + G_PT0);
    memset(pml4, 0, 4096);
    memset(pdpt, 0, 4096);
    memset(pd, 0, 4096);
    pml4[0] = G_PDPT | 7;
    pdpt[0] = G_PD | 7;
    /* PDE 0 (0x000000..0x1fffff): 4 KiB PT unmaps NULL page 0 and marks all supervisor data/tables/stack NX. */
    pt0[0] = 0;
    for (uint64_t i = 1; i < 512; ++i) pt0[i] = (i << 12) | 0x03 | G_PTE_NX; /* P|RW|NX */
    pd[0] = G_PT0 | 0x03;                                                    /* P|RW */
    /* PDE 1 (0x200000..0x3fffff): supervisor exception stack (RW+NX). */
    pd[1] = (UINT64_C(1) << 21) | 0x83 | G_PTE_NX;
    /* PDEs 2..5 point to 4 KiB mappings populated only for validated supervisor image pages. */
    for (uint64_t i = 0; i < 4; ++i) pd[2 + i] = (G_PT_IMG + i * G_PAGE) | G_PTE_P | G_PTE_RW;
    /* Explicitly keep unused gaps unmapped: pd[6..7] and pd[10..15] remain 0 from memset above. */
    /* PDE 8: Ring-3 user code (R+X, read-only); PDE 9: Ring-3 user stack (RW+NX). */
    pd[G_USER_PDE] = ((uint64_t)G_USER_PDE << 21) | 0x85; /* P|U|PS */
    pd[G_USER_STACK_PDE] = ((uint64_t)G_USER_STACK_PDE << 21) | 0x87 | G_PTE_NX; /* P|RW|U|PS|NX */
    uint64_t *gdt = (uint64_t *)(m + G_GDT);
    gdt[0] = 0;
    gdt[1] = UINT64_C(0x00af9b000000ffff); /* 0x08 kernel code64 */
    gdt[2] = UINT64_C(0x00cf93000000ffff); /* 0x10 kernel data */
    gdt[3] = UINT64_C(0x00cffb000000ffff); /* 0x18 user code32 (SYSRET base) */
    gdt[4] = UINT64_C(0x00cff3000000ffff); /* 0x20 user data */
    gdt[5] = UINT64_C(0x00affb000000ffff); /* 0x28 user code64 */
    uint64_t tss = G_TSS, lim = 103;
    gdt[6] = (lim & 0xffff) | ((tss & 0xffffff) << 16) | (UINT64_C(0x89) << 40) | (((tss >> 24) & 0xff) << 56);
    gdt[7] = tss >> 32;
    uint64_t rsp0 = G_EXC_STACK_TOP;
    memcpy(m + G_TSS + 4, &rsp0, 8);
    uint16_t iomap = 104;
    memcpy(m + G_TSS + 102, &iomap, 2);
    if ((uintptr_t)kvm_exc_stubs_end - (uintptr_t)kvm_exc_stubs != 32 * 16) {
        fprintf(stderr, "kvm_os_bench: unexpected IDT exception stub stride\n");
        exit(1);
    }
    uint64_t *idt = (uint64_t *)(m + G_IDT);
    for (uint64_t v = 0; v < 32; ++v) {
        uint64_t h = (uint64_t)(uintptr_t)kvm_exc_stubs + 16 * v;
        idt[2 * v] = (h & 0xffff) | (UINT64_C(0x08) << 16) | (UINT64_C(0x8e) << 40) | (((h >> 16) & 0xffff) << 48);
        idt[2 * v + 1] = h >> 32;
    }
}

static void guest_image_page(uint8_t *m, uint64_t addr, unsigned flags) {
    uint64_t *pt = (uint64_t *)(m + G_PT_IMG);
    pt[(addr - G_IMG_LO) / G_PAGE] = addr | G_PTE_P | ((flags & PF_W) ? G_PTE_RW : 0) |
                                    ((flags & PF_X) ? 0 : G_PTE_NX);
}

/* Copy the already-loaded non-PIE image at its original addresses, with page-level W^X. */
extern const Elf64_Ehdr __ehdr_start;
static int guest_image(uint8_t *m) {
    const Elf64_Ehdr *eh = &__ehdr_start;
    uint64_t phaddr = getauxval(AT_PHDR), phnum = getauxval(AT_PHNUM);
    if ((uintptr_t)eh != G_IMG_LO || !elf64_x86(eh) || eh->e_type != ET_EXEC ||
        getauxval(AT_PHENT) != sizeof(Elf64_Phdr) || phnum == 0 || phnum != eh->e_phnum ||
        phaddr < G_IMG_LO + sizeof(*eh) || phaddr >= G_IMG_HI || eh->e_phoff != phaddr - G_IMG_LO ||
        (phaddr % _Alignof(Elf64_Phdr)) != 0 || phnum > (G_IMG_HI - phaddr) / sizeof(Elf64_Phdr))
        return -1;
    const Elf64_Phdr *ph = (const Elf64_Phdr *)(uintptr_t)phaddr;
    uint8_t flags[(G_IMG_HI - G_IMG_LO) / G_PAGE] = {0};
    uint64_t prev_end = G_IMG_LO, phend = phaddr + phnum * sizeof(*ph);
    int have_headers = 0;
    for (size_t i = 0; i < phnum; ++i) {
        if (ph[i].p_type != PT_LOAD) continue;
        uint64_t addr = ph[i].p_vaddr, len = ph[i].p_memsz;
        unsigned f = ph[i].p_flags;
        if (addr < prev_end || addr > G_IMG_HI || len > G_IMG_HI - addr || ph[i].p_filesz > len ||
            ph[i].p_offset > UINT64_MAX - ph[i].p_filesz || !load_alignment_ok(&ph[i]) || !load_flags_ok(f))
            return -1;
        if (!len) continue;
        if (addr == G_IMG_LO && ph[i].p_offset == 0 && phend - addr <= ph[i].p_filesz) have_headers = 1;
        prev_end = addr + len;
        size_t first = (addr - G_IMG_LO) / G_PAGE, last = (prev_end - 1 - G_IMG_LO) / G_PAGE;
        for (size_t p = first; p <= last; ++p) {
            flags[p] |= f;
            if ((flags[p] & (PF_W | PF_X)) == (PF_W | PF_X)) return -1;
        }
    }
    if (!have_headers) return -1;
    /* Guest RAM is zeroed. Copy initialized bytes, not the host's live BSS. */
    for (size_t i = 0; i < phnum; ++i)
        if (ph[i].p_type == PT_LOAD && ph[i].p_filesz)
            memcpy(m + ph[i].p_vaddr, (const void *)(uintptr_t)ph[i].p_vaddr, ph[i].p_filesz);
    for (size_t p = 0; p < sizeof flags; ++p)
        if (flags[p]) guest_image_page(m, G_IMG_LO + p * G_PAGE, flags[p]);
    return 0;
}

static void guest_aos(uint8_t *m, uint64_t base, const AosImage *img) {
    if (!img->bytes) return;
    memcpy(m + base, img->bytes, img->size);
    for (size_t off = 0; off < img->size; off += G_PAGE) guest_image_page(m, base + off, PF_R | PF_X);
}

static void set_seg(struct kvm_segment *s, uint16_t sel, uint8_t type, uint8_t l, uint64_t base) {
    memset(s, 0, sizeof *s);
    s->base = base;
    s->limit = 0xffffffff;
    s->selector = sel;
    s->type = type;
    s->present = 1;
    s->s = 1;
    s->l = l;
    s->db = !l;
    s->g = 1;
}

static void check_msr(Guest *g, uint32_t idx, uint64_t val, int set) {
    struct { struct kvm_msrs h; struct kvm_msr_entry e; } msrs;
    memset(&msrs, 0, sizeof msrs);
    msrs.h.nmsrs = 1;
    msrs.e.index = idx;
    msrs.e.data = val;
    if (set && ioctl(g->vcpu, KVM_SET_MSRS, &msrs) != 1) {
        fprintf(stderr, "kvm_os_bench: KVM_SET_MSRS failed for %#x\n", idx);
        exit(1);
    }
    msrs.e.data = ~val;
    if (ioctl(g->vcpu, KVM_GET_MSRS, &msrs) != 1 || msrs.e.data != val) {
        fprintf(stderr, "kvm_os_bench: MSR %#x readback failed (expected %#" PRIx64 ")\n", idx, val);
        exit(1);
    }
}

static int guest_open(Guest *g) {
    memset(g, 0, sizeof *g);
    g->kvm = g->vm = g->vcpu = -1;
    if (KVM_SANITIZED) return kvm_skip_reason = "sanitizer build (Ring-0 code cannot call the sanitizer runtime)", -1;
    if (((uintptr_t)kvm_kstart) < G_IMG_LO || ((uintptr_t)kvm_kstart) >= G_IMG_HI)
        return kvm_skip_reason = "executable not linked -no-pie at 0x400000", -1;
    g->kvm = open("/dev/kvm", O_RDWR | O_CLOEXEC);
    if (g->kvm < 0) return kvm_skip_reason = "/dev/kvm not available", -1;
    if (ioctl(g->kvm, KVM_GET_API_VERSION, 0) != 12) {
        kvm_skip_reason = "KVM API version != 12";
        guest_close(g);
        return -1;
    }
    g->vm = ioctl(g->kvm, KVM_CREATE_VM, 0);
    if (g->vm < 0) {
        kvm_skip_reason = "KVM_CREATE_VM failed";
        guest_close(g);
        return -1;
    }
    g->mem = mmap(NULL, G_MEM_SIZE, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS | MAP_POPULATE, -1, 0);
    if (g->mem == MAP_FAILED) die("mmap guest memory");
    struct kvm_userspace_memory_region region = {0, 0, 0, G_MEM_SIZE, (uint64_t)(uintptr_t)g->mem};
    if (ioctl(g->vm, KVM_SET_USER_MEMORY_REGION, &region)) die("KVM_SET_USER_MEMORY_REGION");
    guest_tables(g->mem);
    if (guest_image(g->mem)) {
        fprintf(stderr, "kvm_os_bench: incompatible host PT_LOAD layout for W^X guest mappings\n");
        exit(1);
    }
    if ((uintptr_t)__stop_guest_user <= (uintptr_t)__start_guest_user ||
        (size_t)((uintptr_t)__stop_guest_user - (uintptr_t)__start_guest_user) > (UINT64_C(1) << 21)) {
        kvm_skip_reason = "guest_user section empty or exceeds 2 MiB user code window";
        guest_close(g);
        return -1;
    }
    size_t ulen = (size_t)((uintptr_t)__stop_guest_user - (uintptr_t)__start_guest_user);
    memcpy(g->mem + G_USER, __start_guest_user, ulen);
    guest_aos(g->mem, G_AOS, &aos);
    guest_aos(g->mem, G_AOSB, &aosb);
    g->vcpu = ioctl(g->vm, KVM_CREATE_VCPU, 0);
    if (g->vcpu < 0) die("KVM_CREATE_VCPU");
    int msz = ioctl(g->kvm, KVM_GET_VCPU_MMAP_SIZE, 0);
    if (msz <= 0 || (size_t)msz < sizeof(*g->run)) die("KVM_GET_VCPU_MMAP_SIZE");
    g->run_size = (size_t)msz;
    g->run = mmap(NULL, g->run_size, PROT_READ | PROT_WRITE, MAP_SHARED, g->vcpu, 0);
    if (g->run == MAP_FAILED) die("mmap kvm_run");
    struct kvm_cpuid2 *cpuid = get_supported_cpuid(g->kvm);
    int has_nx = 0, has_smep = 0, has_smap = 0;
    uint64_t xcr0 = 3; /* x87 | SSE, plus supported AVX and AVX-512 state */
    for (uint32_t i = 0; i < cpuid->nent; ++i) {
        const struct kvm_cpuid_entry2 *e = &cpuid->entries[i];
        if (e->function == 0x80000001u && (e->edx & (1u << 20))) has_nx = 1;
        if (e->function == 7 && e->index == 0) {
            has_smep = (e->ebx & (1u << 7)) != 0;
            has_smap = (e->ebx & (1u << 20)) != 0;
        }
        if (e->function == 0xd && e->index == 0) xcr0 |= e->eax & 0xe7;
    }
    if (!has_nx || !has_smep || !has_smap) {
        free(cpuid);
        kvm_skip_reason = !has_nx ? "KVM guest CPUID lacks required NX" :
                          !has_smep ? "KVM guest CPUID lacks required SMEP" : "KVM guest CPUID lacks required SMAP";
        guest_close(g);
        return -1;
    }
    /* KVM_SET_CPUID2 must precede KVM_SET_SREGS so the vCPU advertises NX before setting EFER.NXE. */
    if (ioctl(g->vcpu, KVM_SET_CPUID2, cpuid)) die("KVM_SET_CPUID2");
    free(cpuid);
    struct kvm_sregs sr;
    if (ioctl(g->vcpu, KVM_GET_SREGS, &sr)) die("KVM_GET_SREGS");
    set_seg(&sr.cs, 0x08, 11, 1, 0);
    set_seg(&sr.ds, 0x10, 3, 0, 0);
    sr.es = sr.fs = sr.ss = sr.ds;
    set_seg(&sr.gs, 0x10, 3, 0, G_GSAREA);
    memset(&sr.tr, 0, sizeof sr.tr);
    sr.tr.base = G_TSS;
    sr.tr.limit = 103;
    sr.tr.selector = 0x30;
    sr.tr.type = 11;
    sr.tr.present = 1;
    sr.gdt.base = G_GDT;
    sr.gdt.limit = 8 * 8 - 1;
    sr.idt.base = G_IDT;
    sr.idt.limit = 32 * 16 - 1;
    sr.cr3 = G_PML4;
    sr.cr4 = (1u << 5) | (1u << 9) | (1u << 10) | (1u << 18) | CR4_SMEP | CR4_SMAP;
    sr.cr0 = 0x80040033 | CR0_WP; /* PG, AM, WP, NE, ET, MP, PE */
    sr.efer = (1u << 0) | (1u << 8) | (1u << 10) | EFER_NXE; /* SCE, LME, LMA, NXE */
    if (ioctl(g->vcpu, KVM_SET_SREGS, &sr)) die("KVM_SET_SREGS");
    struct kvm_sregs actual;
    if (ioctl(g->vcpu, KVM_GET_SREGS, &actual)) die("KVM_GET_SREGS readback");
    if (actual.cr3 != sr.cr3 || (actual.cr0 & sr.cr0) != sr.cr0 ||
        (actual.cr4 & sr.cr4) != sr.cr4 || actual.efer != sr.efer) {
        fprintf(stderr, "kvm_os_bench: KVM SREGS did not retain the required paging protections\n");
        exit(1);
    }
    check_msr(g, MSR_EFER, sr.efer, 0);
    struct kvm_xcrs xcrs;
    memset(&xcrs, 0, sizeof xcrs);
    xcrs.nr_xcrs = 1;
    xcrs.xcrs[0].xcr = 0;
    xcrs.xcrs[0].value = xcr0;
    if (ioctl(g->vcpu, KVM_SET_XCRS, &xcrs)) die("KVM_SET_XCRS");
    /* AMD SYSRET copies the base RPL: GDT[3] | 3 gives SS=0x23 (GDT[4]) and CS=0x2b (GDT[5]). */
    check_msr(g, MSR_STAR, (UINT64_C(0x1b) << 48) | (UINT64_C(0x08) << 32), 1);
    check_msr(g, MSR_LSTAR, (uint64_t)(uintptr_t)kvm_syscall_entry, 1);
    check_msr(g, MSR_CSTAR, 0, 1);
    check_msr(g, MSR_SFMASK, 0x47700, 1); /* clear AC among the masked flags for SMAP */
    long khz = ioctl(g->vcpu, KVM_GET_TSC_KHZ, 0);
    g->tsc_khz = khz > 0 ? (uint64_t)khz : 0;
    return 0;
}

typedef struct { uint64_t cycles, sum, wall_ns; } Result;

/* Runs one Ring-3 workload to completion (HLT) and decodes the exit registers. */
/* Handler addresses of one arm, in the guest address space or the host's. */
static void arm_fns(int arm, int guest, uint64_t fns[KNOPS]) {
    int impl = arms[arm].impl;
    for (int op = 0; op < KNOPS; ++op)
        fns[op] = impl == I_AOS    ? (guest ? G_AOS : (uint64_t)(uintptr_t)aos.bytes) + aos.off[op]
                  : impl == I_AOSB ? (guest ? G_AOSB : (uint64_t)(uintptr_t)aosb.bytes) + aosb.off[op]
                  : impl == I_C    ? (uint64_t)(uintptr_t)handlers_inl[op]
                                   : (uint64_t)(uintptr_t)handlers_ipa[op];
}

/* Trap probes corrupt one kernel object or syscall descriptor so the next call must hit an S1 check:
 * P_SLICE shrinks the page-table slice to 8 bytes (pte_map then reads past it),
 * P_U32 invokes ipc_ring_push with src = 2^32 (out-of-range u32 store into IpcDesc.src-dom). */
enum { P_NONE, P_SLICE, P_U32 };
static void prepare(int probe, int arm, int guest, uint8_t *st, KDesc *tab, uint64_t st_addr,
                    const uint64_t fns[KNOPS]) {
    state_init(st);
    build_table(tab, fns, st_addr);
    if (probe == P_SLICE) tab[4].l1 = 8;
    if (probe == P_U32) {
        int impl = arms[arm].impl;
        tab[5].fn = impl == I_AOS    ? (guest ? G_AOS : (uint64_t)(uintptr_t)aos.bytes) + aos.leaf_off[LF_IPC_PUSH]
                    : impl == I_AOSB ? (guest ? G_AOSB : (uint64_t)(uintptr_t)aosb.bytes) + aosb.leaf_off[LF_IPC_PUSH]
                    : impl == I_C    ? (uint64_t)(uintptr_t)ipc_ring_push_inl
                                     : (uint64_t)(uintptr_t)ipc_ring_push_ipa;
        tab[5].p1 = 0;
        tab[5].l1 = UINT64_C(1) << 32; /* out-of-range u32 src argument */
        tab[5].p2 = 2;
        tab[5].l2 = 4096;
    }
}

enum { XK_OK, XK_ALIEN_TRAP, XK_UD, XK_OTHER };
typedef struct { int kind; Result r; } Exit;

/* Runs one Ring-3 workload until the guest halts and classifies how it stopped. */
static Exit guest_exec(Guest *g, int arm, int kind, int64_t n, int probe) {
    uint64_t fns[KNOPS];
    arm_fns(arm, 1, fns);
    prepare(probe, arm, 1, g->mem + G_STATE, (KDesc *)(g->mem + G_KTABLE), G_STATE, fns);
    memset(g->mem + G_EXC, 0xff, 24);
    int floor = arms[arm].impl == I_FLOOR;
    check_msr(g, MSR_LSTAR, (uint64_t)(uintptr_t)(floor ? kvm_raw_entry : kvm_syscall_entry), 1);
    struct kvm_regs r;
    memset(&r, 0, sizeof r);
    r.rip = (uint64_t)(uintptr_t)kvm_kstart;
    r.rflags = 2;
    r.rsi = (uint64_t)n;
    const char *ucode = probe == P_U32 ? ku_probe_u32 : kind_user[kind];
    r.rdx = G_USER + (uint64_t)(ucode - __start_guest_user);
    if (ioctl(g->vcpu, KVM_SET_REGS, &r)) die("KVM_SET_REGS");
    int64_t t0 = now_ns();
    int rc;
    do rc = ioctl(g->vcpu, KVM_RUN, 0);
    while (rc < 0 && errno == EINTR);
    int64_t t1 = now_ns();
    if (rc < 0) die("KVM_RUN");
    /* HLT is the whole protocol. In particular, never read an I/O exit payload or reenter to service it. */
    uint32_t reason = g->run->exit_reason;
    if (reason != KVM_EXIT_HLT) {
        fprintf(stderr, "kvm_os_bench: %s/%s rejected exit_reason=%u%s (HLT-only protocol)\n",
                arms[arm].name, kind_names[kind], reason, reason == KVM_EXIT_IO ? " (KVM_EXIT_IO)" : "");
        exit(1);
    }
    if (ioctl(g->vcpu, KVM_GET_REGS, &r)) die("KVM_GET_REGS");
    uint64_t vec;
    memcpy(&vec, g->mem + G_EXC, sizeof vec);
    Exit x = {XK_OTHER, {r.rdi, fold_state(r.rsi, g->mem + G_STATE), (uint64_t)(t1 - t0)}};
    if (r.rax == OP_EXIT) x.kind = XK_OK;
    else if (r.rax == OP_ALIEN_TRAP && r.rdi == 99) x.kind = XK_ALIEN_TRAP;
    else if (r.rax == OP_FAULT && vec == 6) x.kind = XK_UD;
    if (x.kind == XK_OTHER || (x.kind != XK_OK && probe == P_NONE)) {
        uint64_t exc[3];
        memcpy(exc, g->mem + G_EXC, sizeof exc);
        fprintf(stderr,
                "kvm_os_bench: %s/%s guest stopped: exit_reason=%u rax=%#llx rdi=%#llx rip=%#llx "
                "vector=%#llx word0=%#llx word1=%#llx\n",
                arms[arm].name, kind_names[kind], g->run->exit_reason, (unsigned long long)r.rax,
                (unsigned long long)r.rdi, (unsigned long long)r.rip, (unsigned long long)exc[0],
                (unsigned long long)exc[1], (unsigned long long)exc[2]);
        exit(1);
    }
    return x;
}

static Result guest_run(Guest *g, int arm, int kind, int64_t n) { return guest_exec(g, arm, kind, n, P_NONE).r; }

static _Alignas(64) uint8_t host_state[ST_SIZE];
static KDesc host_table[KNOPS];

/* Shared host-side setup for all direct entry points (direct_run, direct_probe, fuzz_arm).
 * For K_CAP, mints the 8 initial capabilities before timing, matching Ring-3 ku_cap (which mints before RDTSC). */
static void prepare_kind(int probe, int arm, int kind) {
    uint64_t fns[KNOPS];
    arm_fns(arm, 0, fns);
    prepare(probe, arm, 0, host_state, host_table, (uint64_t)(uintptr_t)host_state, fns);
    if (kind == K_CAP)
        for (int64_t s = 0; s < 8; ++s) kcall(host_table, 7, s, 0);
}

static Result direct_run(int arm, int kind, int64_t n) {
    prepare_kind(P_NONE, arm, kind);
    int64_t t0 = now_ns();
    uint64_t c0 = rdtsc_begin();
    uint64_t sum = run_direct(host_table, kind, n);
    uint64_t c1 = rdtsc_end();
    int64_t t1 = now_ns();
    return (Result){c1 - c0, fold_state(sum, host_state), (uint64_t)(t1 - t0)};
}

/* Differential fuzz: one random syscall sequence (numbers 0..8, edge-case arguments) through an arm's
 * handlers; returns the hash of every result and the final kernel state. */
static uint64_t fuzz_arm(int arm, int64_t steps) {
    static const int64_t edge[] = {0, 1, 2, 7, 8, 63, 64, 69, 255, 256, -1, -2, -8, -64, INT32_MAX,
                                   (int64_t)UINT32_MAX, (int64_t)1 << 32, INT64_MAX, INT64_MIN};
    uint64_t x = UINT64_C(0x9e3779b97f4a7c15), h = 0;
    prepare_kind(P_NONE, arm, K_NULL);
    for (int64_t i = 0; i < steps; ++i) {
        int64_t v[3];
        for (int j = 0; j < 3; ++j) {
            x ^= x << 13, x ^= x >> 7, x ^= x << 17;
            v[j] = (x >> 60) < 6 ? edge[(x >> 8) % (sizeof edge / sizeof edge[0])] : (int64_t)(x >> (x & 31));
        }
        int op = (int)((uint64_t)v[2] % KNOPS);
        h = (h ^ (uint64_t)kcall(host_table, op, v[0], v[1])) * UINT64_C(1099511628211);
    }
    return fold_state(h, host_state);
}

static pid_t wait_child(pid_t pid, int *status) {
    pid_t got;
    do got = waitpid(pid, status, 0);
    while (got < 0 && errno == EINTR);
    return got;
}

/* Direct-call trap probe in a child: Alien-S traps exit(99) via rt_prim_oob, C traps raise SIGILL. */
static int direct_probe(int arm, int kind, int probe) {
    fflush(stdout);
    pid_t pid = fork();
    if (pid < 0) die("fork");
    if (pid == 0) {
        prepare_kind(probe, arm, kind);
        if (probe == P_U32) {
            const KDesc *d = &host_table[5];
            ((lf_ipc_push_fn)d->fn)(host_state + ST_RING, LEN_RING, (int64_t)d->p1, d->l1, d->p2, d->l2);
        } else {
            run_direct(host_table, kind, 1);
        }
        _exit(0);
    }
    int status;
    if (wait_child(pid, &status) != pid) die("waitpid");
    if (WIFEXITED(status) && WEXITSTATUS(status) == 99) return XK_ALIEN_TRAP;
    if (WIFSIGNALED(status) && WTERMSIG(status) == SIGILL) return XK_UD;
    return WIFEXITED(status) && WEXITSTATUS(status) == 0 ? XK_OK : XK_OTHER;
}

/* ---- Host Linux syscalls on the same pinned CPU ---- */
static inline long sc1(long nr, long a) {
    long r;
    __asm__ volatile("syscall" : "=a"(r) : "0"(nr), "D"(a) : "rcx", "r11", "memory");
    return r;
}

static inline long sc3(long nr, long a, long b, long c) {
    long r;
    __asm__ volatile("syscall" : "=a"(r) : "0"(nr), "D"(a), "S"(b), "d"(c) : "rcx", "r11", "memory");
    return r;
}

static inline long sc6(long nr, long a, long b, long c, long d, long e, long f) {
    long r;
    register long r10 __asm__("r10") = d, r8 __asm__("r8") = e, r9 __asm__("r9") = f;
    __asm__ volatile("syscall"
                     : "=a"(r)
                     : "0"(nr), "D"(a), "S"(b), "d"(c), "r"(r10), "r"(r8), "r"(r9)
                     : "rcx", "r11", "memory");
    return r;
}

enum { L_GETPID, L_CLOCK_VDSO, L_CLOCK_SYS, L_EVENTFD, L_PIPE8, L_PIPE64, L_MMAP, L_FCNTL, L_MPROTECT, L_COUNT };
static const char *const linux_names[L_COUNT] = {
    "getpid",       "clock_gettime_vdso", "clock_gettime_syscall", "eventfd_write_read", "pipe2_pingpong_8B",
    "pipe2_pingpong_64B", "mmap_munmap_4KiB", "fcntl_getfd",       "mprotect_4KiB"};
static const int linux_div[L_COUNT] = {1, 1, 1, 2, 20, 20, 10, 1, 4};
static const int linux_syscalls[L_COUNT] = {1, 1, 1, 2, 4, 4, 2, 1, 1};

static void xfer(int fd, char *buf, long sz, int wr) {
    for (long done = 0; done < sz;) {
        long r = sc3(wr ? SYS_write : SYS_read, fd, (long)(buf + done), sz - done);
        if (r == -EINTR) continue;
        if (r <= 0) abort();
        done += r;
    }
}

static uint64_t pingpong(int64_t n, long sz) {
    int a[2], b[2];
    if (pipe2(a, O_CLOEXEC) || pipe2(b, O_CLOEXEC)) die("pipe2");
    char buf[64] = {1};
    pid_t parent = getpid();
    fflush(stdout);
    pid_t pid = fork();
    if (pid < 0) die("fork");
    if (pid == 0) {
        if (prctl(PR_SET_PDEATHSIG, SIGKILL) < 0 || getppid() != parent) _exit(1);
        close(a[1]), close(b[0]);
        for (int64_t i = 0; i < n; ++i) {
            xfer(a[0], buf, sz, 0);
            xfer(b[1], buf, sz, 1);
        }
        close(a[0]), close(b[1]);
        _exit(0);
    }
    close(a[0]), close(b[1]);
    uint64_t sum = 0;
    for (int64_t i = 0; i < n; ++i) {
        buf[0] = (char)i;
        xfer(a[1], buf, sz, 1);
        xfer(b[0], buf, sz, 0);
        sum += (uint8_t)buf[0];
    }
    close(a[1]), close(b[0]);
    int status;
    if (wait_child(pid, &status) != pid || !WIFEXITED(status) || WEXITSTATUS(status)) abort();
    return sum;
}

static uint64_t linux_body(int which, int64_t n) {
    uint64_t sum = 0;
    struct timespec ts;
    switch (which) {
    case L_GETPID:
        for (int64_t i = 0; i < n; ++i) sum += (uint64_t)sc1(SYS_getpid, 0);
        return sum;
    case L_CLOCK_VDSO:
        for (int64_t i = 0; i < n; ++i) clock_gettime(CLOCK_MONOTONIC, &ts), sum += (uint64_t)ts.tv_nsec & 1;
        return sum;
    case L_CLOCK_SYS:
        for (int64_t i = 0; i < n; ++i)
            sc3(SYS_clock_gettime, CLOCK_MONOTONIC, (long)&ts, 0), sum += (uint64_t)ts.tv_nsec & 1;
        return sum;
    case L_EVENTFD: {
        int fd = eventfd(0, EFD_CLOEXEC);
        if (fd < 0) die("eventfd");
        uint64_t one = 1, v = 0;
        for (int64_t i = 0; i < n; ++i) {
            xfer(fd, (char *)&one, 8, 1);
            xfer(fd, (char *)&v, 8, 0);
            sum += v;
        }
        close(fd);
        return sum;
    }
    case L_PIPE8: return pingpong(n, 8);
    case L_PIPE64: return pingpong(n, 64);
    case L_MMAP:
        for (int64_t i = 0; i < n; ++i) {
            long p = sc6(SYS_mmap, 0, 4096, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS | MAP_POPULATE, -1, 0);
            if (p < 0 && p > -4096) abort();
            if (sc3(SYS_munmap, p, 4096, 0) != 0) abort();
            sum += 1;
        }
        return sum;
    case L_FCNTL:
        for (int64_t i = 0; i < n; ++i) sum += (uint64_t)sc3(SYS_fcntl, 1, F_GETFD, 0) + 1;
        return sum;
    default: {
        char *p = mmap(NULL, 4096, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS | MAP_POPULATE, -1, 0);
        if (p == MAP_FAILED) die("mmap");
        for (int64_t i = 0; i < n; ++i)
            sum += (uint64_t)sc3(SYS_mprotect, (long)p, 4096, (i & 1) ? PROT_READ | PROT_WRITE : PROT_READ) + 1;
        munmap(p, 4096);
        return sum;
    }
    }
}

static Result linux_run(int which, int64_t n) {
    int64_t t0 = now_ns();
    uint64_t c0 = rdtsc_begin();
    uint64_t sum = linux_body(which, n);
    uint64_t c1 = rdtsc_end();
    int64_t t1 = now_ns();
    return (Result){c1 - c0, sum, (uint64_t)(t1 - t0)};
}

/* ---- Driver ---- */
static int64_t parse(const char *s, int64_t lo, int64_t hi) {
    char *end;
    errno = 0;
    long long v = strtoll(s, &end, 10);
    if (errno || end == s || *end || v < lo || v > hi) {
        fprintf(stderr, "kvm_os_bench: bad numeric argument '%s'\n", s);
        exit(2);
    }
    return v;
}

static uint64_t calibrate_tsc_khz(void) {
    int64_t t0 = now_ns();
    uint64_t c0 = rdtsc_begin();
    while (now_ns() - t0 < 50000000) {}
    uint64_t c1 = rdtsc_end();
    int64_t t1 = now_ns();
    return (uint64_t)((__uint128_t)(c1 - c0) * 1000000 / (uint64_t)(t1 - t0));
}

static void print_meta(int cpu, uint64_t khz, int kvm_ok) {
    struct utsname u;
    if (!uname(&u)) /* release up to the first '-': distribution build suffixes are not recorded */
        printf("META kernel %s %.*s\n", u.sysname, (int)strcspn(u.release, "-"), u.release);
    FILE *f = fopen("/proc/cpuinfo", "r");
    char line[512];
    while (f && fgets(line, sizeof line, f))
        if (!strncmp(line, "model name", 10)) {
            char *c = strchr(line, ':');
            if (c) printf("META cpu_model %s", c + 2);
            break;
        }
    if (f) fclose(f);
    static const char *const vulns[] = {"spectre_v2", "retbleed", "spec_rstack_overflow", "meltdown"};
    for (int i = 0; i < 4; ++i) {
        char path[128];
        snprintf(path, sizeof path, "/sys/devices/system/cpu/vulnerabilities/%s", vulns[i]);
        FILE *v = fopen(path, "r");
        if (v && fgets(line, sizeof line, v)) printf("META vuln_%s %s", vulns[i], line);
        if (v) fclose(v);
    }
    printf("META cpu %d\nMETA tsc_khz %" PRIu64 "\nMETA kvm %d\n", cpu, khz, kvm_ok);
}

static void emit(const char *group, const char *kind, const char *arm, int round, int64_t iters, int syscalls,
                 Result r) {
    printf("SAMPLE %s %s %s %d %" PRId64 " %d %" PRIu64 " %" PRIu64 " %016" PRIx64 "\n", group, kind, arm, round,
           iters, syscalls, r.cycles, r.wall_ns, r.sum);
}

/* Every enabled arm must stop at the S1 check under both probes (Alien-S: rt_prim_oob; C: ud2). */
static int trap_probes(Guest *g, int kvm_ok);

static Result run_arm(Guest *g, int arm, int kind, int64_t n) {
    return arms[arm].kvm ? guest_run(g, arm, kind, n) : direct_run(arm, kind, n);
}

/* An arm runs when its kernel image is present, the guest is up (for KVM arms) and, for the
 * hardware floor, only on the null workload. */
static int arm_enabled(int arm, int kind, int kvm_ok) {
    if (arms[arm].impl == I_FLOOR && kind != K_NULL) return 0;
    if (arms[arm].impl == I_AOSB && !aosb.bytes) return 0;
    return !arms[arm].kvm || kvm_ok;
}

static int trap_probes(Guest *g, int kvm_ok) {
    static const char *const probe_names[] = {"", "slice_bounds", "u32_range"};
    static const int probe_kind[] = {0, K_PTE, K_IPC};
    for (int a = 0; a < A_COUNT; ++a)
        for (int p = P_SLICE; p <= P_U32; ++p) {
            int k = probe_kind[p];
            if (arms[a].impl == I_FLOOR || !arm_enabled(a, k, kvm_ok)) continue;
            if (p == P_U32 && arms[a].impl == I_AOSB && !aosb.has_leaves) {
                printf("SKIP %s u32_range probe: baseline lacks direct leaf offsets\n", arms[a].name);
                continue;
            }
            int want = arms[a].impl == I_AOS || arms[a].impl == I_AOSB ? XK_ALIEN_TRAP : XK_UD;
            int got = arms[a].kvm ? guest_exec(g, a, k, 1, p).kind : direct_probe(a, k, p);
            if (got != want) {
                fprintf(stderr, "kvm_os_bench: trap probe %s/%s did not trap as expected (%d != %d)\n",
                        arms[a].name, probe_names[p], got, want);
                return -1;
            }
            printf("META trap_probe_%s_%s %s\n", arms[a].name, probe_names[p],
                   want == XK_ALIEN_TRAP ? "alien_s_trap" : "ud2_trap");
        }
    return 0;
}

typedef int64_t (*lf_obj_epoch_fn)(const uint8_t *, int64_t, int64_t);
typedef int64_t (*lf_obj_init_fn)(uint8_t *, int64_t, int64_t, uint64_t, uint64_t);
typedef int64_t (*lf_obj_revoke_fn)(uint8_t *, int64_t, int64_t);
typedef int64_t (*lf_cap_check_fn)(const uint8_t *, int64_t, const uint8_t *, int64_t, int64_t, uint64_t);
typedef int64_t (*lf_cap_mint_fn)(uint8_t *, int64_t, const uint8_t *, int64_t, uint64_t, uint64_t);
typedef int64_t (*lf_cap_revoke_fn)(uint8_t *, int64_t, int64_t);
typedef int64_t (*lf_ipc_pop_fn)(uint8_t *, int64_t);
typedef int64_t (*lf_alloc_fn)(uint8_t *, int64_t);
typedef int64_t (*lf_free_fn)(uint8_t *, int64_t, int64_t);

/* A rejected request must not touch the object table, even when its index and length look valid. */
static int verify_lookup_guards(lf_cap_check_fn check, lf_cap_mint_fn mint) {
    uint8_t caps[128] = {0}, objs[16] = {0}, saved[sizeof caps];
    put64_inl(objs, 0, 1);
    if (mint(caps, sizeof caps, objs, sizeof objs, 0, 3) || check(caps, sizeof caps, objs, sizeof objs, 0, 3) != 1)
        return -1;
    const uint8_t *guard = mmap(NULL, G_PAGE, PROT_NONE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    if (guard == MAP_FAILED) die("mmap direct-leaf guard page");
    memcpy(saved, caps, sizeof caps);
    int bad = mint(caps, sizeof caps, guard, sizeof objs, 4, 3) != -1 ||
              mint(caps, sizeof caps, guard, sizeof objs, UINT32_MAX, 3) != -1 ||
              mint(caps, 31, guard, sizeof objs, 0, 3) != -1 ||
              mint(caps, INT64_MIN, guard, sizeof objs, 0, 3) != -1 ||
              mint(caps, sizeof caps, objs, sizeof objs, UINT64_C(1) << 32, 3) != -1 ||
              memcmp(caps, saved, sizeof caps) ||
              check(caps, sizeof caps, guard, sizeof objs, 0, 4) != 0 ||
              check(caps, sizeof caps, guard, sizeof objs, 0, UINT64_C(1) << 32) != 0;
    static const uint64_t invalid[] = {0, UINT64_MAX, UINT64_C(1) << 63};
    for (size_t i = 0; !bad && i < sizeof invalid / sizeof invalid[0]; ++i) {
        put64_inl(caps, 8, invalid[i]);
        bad = check(caps, sizeof caps, guard, sizeof objs, 0, 3) != 0;
    }
    if (munmap((void *)guard, G_PAGE)) die("munmap direct-leaf guard page");
    return bad ? -1 : 0;
}

/* Both epoch counters must stop at their respective limits without reviving an old capability. */
static int verify_revoke_limits(lf_obj_epoch_fn epoch, lf_obj_init_fn init, lf_obj_revoke_fn revoke,
                                lf_cap_check_fn check, lf_cap_mint_fn mint, lf_cap_revoke_fn revoke_slot) {
    uint8_t objs[16] = {0}, caps[32] = {0};
    put64_inl(objs, 0, INT64_MAX - 1);
    put16_inl(objs, 14, 1);
    if (mint(caps, sizeof caps, objs, sizeof objs, 0, 3) != 0 ||
        check(caps, sizeof caps, objs, sizeof objs, 0, 3) != 1 ||
        revoke(objs, sizeof objs, 0) != INT64_MAX || epoch(objs, sizeof objs, 0) != INT64_MAX ||
        check(caps, sizeof caps, objs, sizeof objs, 0, 3) != 0 ||
        mint(caps, sizeof caps, objs, sizeof objs, 0, 3) != 0 ||
        check(caps, sizeof caps, objs, sizeof objs, 0, 3) != 1)
        return -1;
    put32_inl(caps, 20, UINT32_MAX - 1);
    if (revoke_slot(caps, sizeof caps, 0) != 0 || get32_inl(caps, 20) != UINT32_MAX ||
        get16_inl(caps, 26) != 0 || check(caps, sizeof caps, objs, sizeof objs, 0, 3) != 0 ||
        revoke_slot(caps, sizeof caps, 0) != 0 || get32_inl(caps, 20) != UINT32_MAX || get16_inl(caps, 26) != 0 ||
        mint(caps, sizeof caps, objs, sizeof objs, 0, 3) != 0)
        return -1;
    if (revoke(objs, sizeof objs, 0) != -2 || epoch(objs, sizeof objs, 0) != -1 || get16_inl(objs, 14) != 0 ||
        check(caps, sizeof caps, objs, sizeof objs, 0, 3) != 0 ||
        mint(caps, sizeof caps, objs, sizeof objs, 0, 3) != -1 ||
        init(objs, sizeof objs, 0, 1, 1) != -2 || revoke(objs, sizeof objs, 0) != -2 ||
        epoch(objs, sizeof objs, 0) != -1 || get16_inl(objs, 14) != 0)
        return -1;
    return 0;
}

/* The last complete bitmap word is usable; invalid ranges and an idempotent free preserve other bits. */
static int verify_frame_bounds(lf_alloc_fn alloc, lf_free_fn free_frame) {
    uint8_t bm[16];
    memset(bm, 0xff, sizeof bm);
    if (alloc(bm, 8) != -1 || free_frame(bm, 7, 0) != -1 || free_frame(bm, INT64_MIN, 0) != -1 ||
        free_frame(bm, 15, 64) != -1 || free_frame(bm, sizeof bm, 128) != -1 ||
        get64_inl(bm, 0) != UINT64_MAX || get64_inl(bm, 8) != UINT64_MAX)
        return -1;
    if (free_frame(bm, 8, 63) != 0 || free_frame(bm, 8, 63) != 0 || get64_inl(bm, 0) != INT64_MAX ||
        alloc(bm, 8) != 63 || free_frame(bm, sizeof bm, 127) != 0 || free_frame(bm, sizeof bm, 127) != 0 ||
        get64_inl(bm, 0) != UINT64_MAX || get64_inl(bm, 8) != INT64_MAX ||
        alloc(bm, 15) != -1 || alloc(bm, sizeof bm) != 127 || alloc(bm, sizeof bm) != -1)
        return -1;
    return 0;
}

/* Header/descriptor bounds must reject without changing any byte, even at maximal masked indices. */
static int verify_ipc_bounds(lf_ipc_push_fn push, lf_ipc_pop_fn pop) {
    uint8_t ring[64] = {0}, saved[sizeof ring];
    put32_inl(ring, 0, UINT32_MAX - 1);
    put32_inl(ring, 4, UINT32_MAX);
    put32_inl(ring, 8, UINT32_MAX);
    memcpy(saved, ring, sizeof ring);
    if (push(ring, 15, 1, 1, 2, 64) != -1 || pop(ring, INT64_MIN) != -1 ||
        push(ring, 16, 1, 1, 2, 64) != -3 || pop(ring, 16) != -3 ||
        push(ring, sizeof ring, 1, 1, 2, 64) != -3 || pop(ring, sizeof ring) != -3 ||
        memcmp(ring, saved, sizeof ring))
        return -1;
    return 0;
}

/* Direct-leaf hardening checks return the same values and preserve state in the C and Alien-S arms. */
static int verify_leaf_suite(const char *tag, lf_obj_epoch_fn fn_ep, lf_obj_init_fn fn_init,
                             lf_obj_revoke_fn fn_obj_rev, lf_cap_check_fn fn_chk, lf_cap_mint_fn fn_mint,
                             lf_cap_revoke_fn fn_rev, lf_ipc_push_fn fn_push, lf_ipc_pop_fn fn_pop,
                             lf_alloc_fn fn_alloc, lf_free_fn fn_free) {
    uint8_t objs[80], caps[128], ring[128], bm[16];
    memset(objs, 0, sizeof objs);
    memset(caps, 0, sizeof caps);
    memset(ring, 0, sizeof ring);
    memset(bm, 0, sizeof bm);
    /* Monotonic obj_init: fresh slot 0 -> epoch 1, re-init -> epoch 2 invalidating old cap. */
    if (fn_init(objs, sizeof objs, 0, 10, 1) != 0 || fn_ep(objs, sizeof objs, 0) != 1) goto fail;
    if (fn_mint(caps, sizeof caps, objs, sizeof objs, 0, 3) != 0) goto fail;
    if (fn_mint(caps, sizeof caps, objs, sizeof objs, (UINT64_C(1) << 32) | 1, 3) != -1) goto fail;
    if (fn_chk(caps, sizeof caps, objs, sizeof objs, 0, 3) != 1) goto fail;
    if (fn_init(objs, sizeof objs, 0, 11, 1) != 0 || fn_ep(objs, sizeof objs, 0) != 2) goto fail;
    if (fn_chk(caps, sizeof caps, objs, sizeof objs, 0, 1) != 0) goto fail;
    if (fn_mint(caps, sizeof caps, objs, sizeof objs, 0, 3) != 0 ||
        fn_chk(caps, sizeof caps, objs, sizeof objs, 0, 3) != 1)
        goto fail;
    /* Retired object (epoch == -1) and saturated object (INT64_MAX) must never resurrect via obj_init. */
    if (fn_obj_rev(objs, sizeof objs, 3) != -2 || fn_ep(objs, sizeof objs, 3) != -1) goto fail;
    if (fn_init(objs, sizeof objs, 3, 20, 1) != -2 || fn_ep(objs, sizeof objs, 3) != -1) goto fail;
    uint64_t max_ep = (uint64_t)INT64_MAX;
    memcpy(objs + 64, &max_ep, 8);
    if (fn_init(objs, sizeof objs, 4, 21, 1) != -2 || fn_ep(objs, sizeof objs, 4) != -1) goto fail;
    /* Slot/object byte-offset wraparound boundaries must reject without reading or mutating slot 0. */
    static const int64_t bad_idx[] = {-1, INT64_MIN, INT64_MAX, INT64_C(1) << 58, INT64_C(1) << 59,
                                      INT64_C(1) << 60, INT64_C(1) << 61};
    for (size_t i = 0; i < sizeof bad_idx / sizeof bad_idx[0]; ++i) {
        if (fn_ep(objs, sizeof objs, bad_idx[i]) != -1) goto fail;
        if (fn_init(objs, sizeof objs, bad_idx[i], 1, 1) != -1) goto fail;
        if (fn_obj_rev(objs, sizeof objs, bad_idx[i]) != -1) goto fail;
        if (fn_chk(caps, sizeof caps, objs, sizeof objs, bad_idx[i], 1) != 0) goto fail;
        if (fn_rev(caps, sizeof caps, bad_idx[i]) != -1) goto fail;
        if (fn_free(bm, sizeof bm, bad_idx[i]) != -1) goto fail;
    }
    if (fn_ep(objs, -1, 0) != -1 || fn_ep(objs, 15, 0) != -1) goto fail;
    if (fn_chk(caps, -1, objs, sizeof objs, 0, 1) != 0 || fn_rev(caps, 31, 0) != -1) goto fail;
    if (fn_chk(caps, sizeof caps, objs, sizeof objs, 0, 3) != 1) goto fail;
    /* Forged CapSlot with OOB object id and epoch=-1 must never match obj_get_epoch's -1 sentinel. */
    uint64_t bad_oid = 999, neg_ep = UINT64_MAX;
    uint32_t rights = 3;
    uint16_t flags = 1;
    memcpy(caps + 32, &bad_oid, 8);
    memcpy(caps + 40, &neg_ep, 8);
    memcpy(caps + 48, &rights, 4);
    memcpy(caps + 58, &flags, 2);
    if (fn_chk(caps, sizeof caps, objs, sizeof objs, 1, 1) != 0) goto fail;
    /* Uninitialized (epoch=0) and INT64_MIN-epoch objects must fail both cap_mint and cap_check. */
    uint64_t z_oid = 1, z_ep = 0, min_oid = 2, min_ep = (uint64_t)INT64_MIN;
    memcpy(objs + 32, &min_ep, 8);
    if (fn_mint(caps, sizeof caps, objs, sizeof objs, (min_oid << 32) | 2, 3) != -1) goto fail;
    memcpy(caps + 64, &z_oid, 8);
    memcpy(caps + 72, &z_ep, 8);
    memcpy(caps + 80, &rights, 4);
    memcpy(caps + 90, &flags, 2);
    memcpy(caps + 96, &min_oid, 8);
    memcpy(caps + 104, &min_ep, 8);
    memcpy(caps + 112, &rights, 4);
    memcpy(caps + 122, &flags, 2);
    if (fn_chk(caps, sizeof caps, objs, sizeof objs, 2, 1) != 0 ||
        fn_chk(caps, sizeof caps, objs, sizeof objs, 3, 1) != 0)
        goto fail;
    /* 32-bit IPC ring counter wraparound (head=0xffffffff -> tail wraps 0 -> 1, head wraps 0 -> 1). */
    uint32_t h = UINT32_MAX, t = UINT32_MAX, mask = 3, h2 = 0, t2 = 0;
    memcpy(ring, &h, 4);
    memcpy(ring + 4, &t, 4);
    memcpy(ring + 8, &mask, 4);
    if (fn_push(ring, sizeof ring, 501, 1, 2, 64) != 0) goto fail;
    memcpy(&t2, ring + 4, 4);
    if (t2 != 0) goto fail;
    if (fn_push(ring, sizeof ring, 502, 1, 2, 64) != 0) goto fail;
    if (fn_pop(ring, sizeof ring) != 501) goto fail;
    memcpy(&h2, ring, 4);
    if (h2 != 0) goto fail;
    if (fn_pop(ring, sizeof ring) != 502 || fn_pop(ring, sizeof ring) != -1) goto fail;
    /* Full ring (used == mask + 1): push rejects with -2, pop drains. */
    h = 0, t = 4;
    memcpy(ring, &h, 4);
    memcpy(ring + 4, &t, 4);
    if (fn_push(ring, sizeof ring, 503, 1, 2, 64) != -2 || fn_pop(ring, sizeof ring) < 0) goto fail;
    /* Corrupted IPC rings (head > tail and tail - head > mask + 1) must fail closed without mutation. */
    h = 5, t = 2;
    memcpy(ring, &h, 4);
    memcpy(ring + 4, &t, 4);
    if (fn_push(ring, sizeof ring, 42, 1, 2, 64) != -2 || fn_pop(ring, sizeof ring) != -1) goto fail;
    memcpy(&h2, ring, 4);
    memcpy(&t2, ring + 4, 4);
    if (h2 != 5 || t2 != 2) goto fail;
    h = 0, t = 8;
    memcpy(ring, &h, 4);
    memcpy(ring + 4, &t, 4);
    if (fn_push(ring, sizeof ring, 43, 1, 2, 64) != -2 || fn_pop(ring, sizeof ring) != -1) goto fail;
    memcpy(&h2, ring, 4);
    memcpy(&t2, ring + 4, 4);
    if (h2 != 0 || t2 != 8) goto fail;
    /* Short and negative lengths on phys_alloc_frame must return -1 without trapping or UB. */
    if (fn_alloc(bm, 0) != -1 || fn_alloc(bm, 7) != -1 || fn_alloc(bm, -1) != -1 ||
        fn_alloc(bm, INT64_MIN) != -1)
        goto fail;
    const char *check = NULL;
    if (verify_lookup_guards(fn_chk, fn_mint)) check = "capability lookup guards";
    else if (verify_revoke_limits(fn_ep, fn_init, fn_obj_rev, fn_chk, fn_mint, fn_rev)) check = "epoch saturation";
    else if (verify_frame_bounds(fn_alloc, fn_free)) check = "bitmap bounds and idempotent free";
    else if (verify_ipc_bounds(fn_push, fn_pop)) check = "IPC descriptor bounds";
    if (!check) return 0;
    fprintf(stderr, "kvm_os_bench: %s leaf check failed for %s\n", check, tag);
    return -1;
fail:
    fprintf(stderr, "kvm_os_bench: direct-leaf hardening check failed for %s\n", tag);
    return -1;
}

/* Checks sys_frame_alloc across short, partial-word, and multi-word bitmaps. */
static int verify_alloc_handler(khandler_fn alloc) {
    uint64_t bits[3] = {INT64_MAX, UINT64_MAX - 2, UINT64_MAX - 4};
    uint8_t *bm = (uint8_t *)bits;
    if (alloc(0, 0, bm, -1, NULL, 0) != -1 || alloc(0, 0, bm, 7, NULL, 0) != -1 || bits[0] != INT64_MAX)
        return -1;
    if (alloc(0, 0, bm, 8, NULL, 0) != 63 || bits[0] != UINT64_MAX || bits[1] != UINT64_MAX - 2)
        return -1;
    if (alloc(0, 0, bm, 15, NULL, 0) != -1 || bits[1] != UINT64_MAX - 2) return -1;
    if (alloc(0, 0, bm, 16, NULL, 0) != 65 || bits[1] != UINT64_MAX) return -1;
    if (alloc(0, 0, bm, 23, NULL, 0) != -1 || bits[2] != UINT64_MAX - 4) return -1;
    if (alloc(0, 0, bm, sizeof bits, NULL, 0) != 130 || bits[2] != UINT64_MAX) return -1;
    return alloc(0, 0, bm, sizeof bits, NULL, 0) == -1 ? 0 : -1;
}

static int leaf_security_checks(void) {
    if (verify_alloc_handler((khandler_fn)(aos.bytes + aos.off[2])) ||
        verify_alloc_handler(sys_frame_alloc_inl) || verify_alloc_handler(sys_frame_alloc_ipa)) {
        fprintf(stderr, "kvm_os_bench: checked allocation syscall parity failed\n");
        return -1;
    }
    if (verify_leaf_suite("c_inl", obj_get_epoch_inl, obj_init_inl, obj_revoke_all_inl, cap_check_inl,
                          cap_mint_inl, cap_revoke_slot_inl, ipc_ring_push_inl, ipc_ring_pop_inl,
                          phys_alloc_frame_inl, phys_free_frame_inl) ||
        verify_leaf_suite("c_ipa", obj_get_epoch_ipa, obj_init_ipa, obj_revoke_all_ipa, cap_check_ipa,
                          cap_mint_ipa, cap_revoke_slot_ipa, ipc_ring_push_ipa, ipc_ring_pop_ipa,
                          phys_alloc_frame_ipa, phys_free_frame_ipa))
        return -1;
    if (verify_leaf_suite("aos", (lf_obj_epoch_fn)(aos.bytes + aos.leaf_off[LF_OBJ_EPOCH]),
                          (lf_obj_init_fn)(aos.bytes + aos.leaf_off[LF_OBJ_INIT]),
                          (lf_obj_revoke_fn)(aos.bytes + aos.leaf_off[LF_OBJ_REVOKE]),
                          (lf_cap_check_fn)(aos.bytes + aos.leaf_off[LF_CAP_CHECK]),
                          (lf_cap_mint_fn)(aos.bytes + aos.leaf_off[LF_CAP_MINT]),
                          (lf_cap_revoke_fn)(aos.bytes + aos.leaf_off[LF_CAP_REVOKE]),
                          (lf_ipc_push_fn)(aos.bytes + aos.leaf_off[LF_IPC_PUSH]),
                          (lf_ipc_pop_fn)(aos.bytes + aos.leaf_off[LF_IPC_POP]),
                          (lf_alloc_fn)(aos.bytes + aos.leaf_off[LF_ALLOC]),
                          (lf_free_fn)(aos.bytes + aos.leaf_off[LF_FREE])))
        return -1;
    typedef int64_t (*ipra_mix_fn)(int64_t, int64_t);
    int64_t got = ((ipra_mix_fn)(aos.bytes + aos.ipra_off))(8192, 12288);
    if (got != 114701) {
        fprintf(stderr, "kvm_os_bench: os_ipra_mix returned %" PRId64 " instead of 114701\n", got);
        return -1;
    }
    printf("META os_ipra_mix %" PRId64 "\nMETA leaf_security_checks pass\n", got);
    return 0;
}

int main(int argc, char **argv) {
    int no_kvm = argc > 1 && !strcmp(argv[argc - 1], "--no-kvm");
    int npos = argc - 1 - no_kvm;
    if (npos != 5 && npos != 7) {
        fprintf(stderr, "Usage: %s AOS_ELF AOS_OFFSETS ROUNDS ITERS CPU [BEFORE_ELF BEFORE_OFFSETS] [--no-kvm]\n",
                argv[0]);
        return 2;
    }
    int rounds = (int)parse(argv[3], 1, 99);
    int64_t n = parse(argv[4], 1000, 50000000);
    int cpu = (int)parse(argv[5], 0, CPU_SETSIZE - 1);
    cpu_set_t set;
    CPU_ZERO(&set);
    CPU_SET(cpu, &set);
    if (sched_setaffinity(0, sizeof set, &set)) die("sched_setaffinity");
    setvbuf(stdout, NULL, _IOLBF, 0);
    int pers = personality(0xffffffffUL);
    if (pers < 0) die("query personality");
    if (pers & READ_IMPLIES_EXEC) {
        fprintf(stderr, "kvm_os_bench: READ_IMPLIES_EXEC is incompatible with an RW-only snapshot\n");
        return 1;
    }
    load_aos(&aos, argv[1], argv[2], 1);
    if (npos == 7) load_aos(&aosb, argv[6], argv[7], 0);
    /* Alien's x86-64 runtime convention reserves GS for thread state; give direct calls a scratch block. */
    static _Alignas(64) unsigned char gs_area[512];
    if (syscall(SYS_arch_prctl, ARCH_SET_GS, gs_area)) die("arch_prctl");
    Guest g = {-1, -1, -1, NULL, NULL, 0, 0};
    int kvm_ok = !no_kvm && guest_open(&g) == 0;
    if (no_kvm) kvm_skip_reason = "--no-kvm";
    uint64_t khz = kvm_ok && g.tsc_khz ? g.tsc_khz : calibrate_tsc_khz();
    print_meta(cpu, khz, kvm_ok);
    if (kvm_ok) printf("META kvm_protections nxe,wp,smep,smap\n");
    else printf("SKIP %s\n", kvm_skip_reason ? kvm_skip_reason : "/dev/kvm unavailable");
    if (trap_probes(&g, kvm_ok)) return 1;
    if (leaf_security_checks()) return 1;
    uint64_t fz = fuzz_arm(6, 200000); /* c_direct is the oracle */
    for (int a = 0; a < A_COUNT; ++a)
        if (!arms[a].kvm && arm_enabled(a, K_NULL, kvm_ok) && fuzz_arm(a, 200000) != fz) {
            fprintf(stderr, "kvm_os_bench: differential fuzz mismatch for %s\n", arms[a].name);
            return 1;
        }
    printf("META fuzz_steps 200000\nMETA fuzz_hash %016" PRIx64 "\n", fz);
    /* Warm-up and oracle: every arm must agree with c_direct on a short run before timing. */
    uint64_t expect[K_COUNT];
    for (int k = 0; k < K_COUNT; ++k) {
        expect[k] = direct_run(6, k, n).sum; /* c_direct is the oracle */
        for (int a = 0; a < A_COUNT; ++a) {
            if (!arm_enabled(a, k, kvm_ok)) continue;
            Result r = run_arm(&g, a, k, n);
            if (arms[a].impl != I_FLOOR && r.sum != expect[k]) {
                fprintf(stderr, "kvm_os_bench: checksum mismatch %s/%s: %016" PRIx64 " != %016" PRIx64 "\n",
                        arms[a].name, kind_names[k], r.sum, expect[k]);
                return 1;
            }
        }
        printf("META checksum_%s %016" PRIx64 "\n", kind_names[k], expect[k]);
    }
    for (int round = 0; round < rounds; ++round) {
        for (int k = 0; k < K_COUNT; ++k)
            for (int j = 0; j < A_COUNT; ++j) {
                int a = (j + round) % A_COUNT;
                if (!arm_enabled(a, k, kvm_ok)) continue;
                Result r = run_arm(&g, a, k, n);
                if (arms[a].impl != I_FLOOR && r.sum != expect[k]) {
                    fprintf(stderr, "kvm_os_bench: checksum drift %s/%s\n", arms[a].name, kind_names[k]);
                    return 1;
                }
                emit("layer0", kind_names[k], arms[a].name, round, n, kind_syscalls[k], r);
            }
        for (int l = 0; l < L_COUNT; ++l) {
            int64_t ln = n / linux_div[l];
            emit("linux", linux_names[l], "linux_host", round, ln, linux_syscalls[l],
                 linux_run(l, ln));
        }
    }
    if (kvm_ok) guest_close(&g);
    munmap(aos.bytes, aos.size);
    if (aosb.bytes) munmap(aosb.bytes, aosb.size);
    return 0;
}
