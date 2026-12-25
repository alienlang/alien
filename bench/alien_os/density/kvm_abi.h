#ifndef ALIEN_OS_K4_ABI_H
#define ALIEN_OS_K4_ABI_H

/* Memory layout shared by the Linux launcher and the freestanding guest. */
#define K4_PAGE       4096
#define K4_RAM        (32 * 1024 * 1024)
#define K4_SHARED     0x1000
#define K4_PML4       0x2000
#define K4_PDPT       0x3000
#define K4_PD         0x4000
#define K4_GDT        0x5000
#define K4_DOMAIN_ROOTS 0x6000
#define K4_PT0        0x8000 /* 4 KiB supervisor PT for PDE 0: unmaps NULL page 0 and enforces W^X */
#define K4_ENTRY      0x10000
#define K4_LINK       0x10800 /* image address table, fixed by kvm_guest.ld */
#define K4_USER_CODE_PAGE 0x11000 /* fixed by kvm_guest.ld */
#define K4_SAMPLES    0x200000
#define K4_RESPONSES  0x280000
#define K4_STACK_BYTES 0x10000
#define K4_IRQ_TOP    0x3e0000
#define K4_STACK_TOP  0x400000
#define K4_FIRST_FREE 0x410000
#define K4_CR3_LOADS_OFFSET 64
#define K4_USER_BASE_PFN (1 << 27)
#define K4_USER_STACK_PFN (K4_USER_BASE_PFN + 2)

#define K4_PORT       0xe9
#define K4_READY      1
#define K4_DONE       2
#define K4_FAIL       3
#define K4_WARM_DONE  4
#define K4_MAP_RANGES 5
#define K4_MAX_MAP_RANGES 4
#define K4_NRPC       50000
#define K4_NDOMAIN    1000
#define K4_NFAULT     100
#define K4_DOMAIN_PAGES 6
#define K4_RPC_DOMAINS 4

#ifndef __ASSEMBLER__
#include <stddef.h>
#include <stdint.h>

#define K4_USER_BASE (UINT64_C(1) << 39)
#define K4_MSR_SYSENTER_CS  0x174u
#define K4_MSR_SYSENTER_ESP 0x175u
#define K4_MSR_SYSENTER_EIP 0x176u
#define K4_MSR_STAR         0xC0000081u
#define K4_MSR_LSTAR        0xC0000082u
#define K4_MSR_CSTAR        0xC0000083u
#define K4_MSR_FMASK        0xC0000084u
#define K4_STAR_VALUE       ((UINT64_C(0x0010) << 48) | (UINT64_C(0x0008) << 32))
#define K4_FMASK_VALUE      UINT64_C(0x57700) /* TF|IF|DF|IOPL|NT|RF|AC */
#define K4_CR4_UMIP         (UINT64_C(1) << 11)
#define K4_CR4_SMEP         (UINT64_C(1) << 20)
#define K4_CR4_SMAP         (UINT64_C(1) << 21)
#define K4_FEAT_SMEP        UINT64_C(1)
#define K4_FEAT_SMAP        UINT64_C(2)
#define K4_FEAT_UMIP        UINT64_C(4)
#define K4_LAYOUT_MAGIC UINT64_C(0x4b344c41594f5554) /* "K4LAYOUT" */
#define K4_LAYOUT_VERSION UINT64_C(3)
#define K4_PAGE_ALIGN_UP(x) (((uint64_t)(x) + K4_PAGE - 1) & ~(uint64_t)(K4_PAGE - 1))
#define K4_DOMAIN_ROOTS_BYTES K4_PAGE_ALIGN_UP((uint64_t)K4_NDOMAIN * sizeof(uint64_t))
#define K4_RPC_BUF_BYTES K4_PAGE_ALIGN_UP((uint64_t)K4_NRPC * sizeof(uint64_t))
#define K4_HEAP_MAX_DENSITY_BYTES ((uint64_t)K4_NDOMAIN * K4_DOMAIN_PAGES * K4_PAGE)
#define K4_HEAP_MAX_RPC_BYTES ((uint64_t)K4_RPC_DOMAINS * K4_DOMAIN_PAGES * K4_PAGE)

enum { K4_PROBE, K4_DENSITY, K4_RPC, K4_STORM, K4_WITNESS, K4_IO_TEST };

struct k4_map_range {
    uint64_t gpa, size;
};

/* Host-only build metadata extracted from kvm_guest.elf and embedded in host
 * .rodata so static range validation never trusts guest RAM. */
struct k4_guest_layout {
    uint64_t magic;
    uint64_t version;
    uint64_t entry;
    uint64_t user_page;
    uint64_t user_end;
    uint64_t text_end;
    uint64_t image_end;
    uint64_t bss_start;
    uint64_t bss_end;
    uint64_t bss_page_end;
    uint64_t syscall_entry;
};

struct k4_shared {
    uint64_t mode, error, detail, allocated_kib;
    uint64_t elapsed_cycles, checksum, recovered, healthy;
    uint64_t cr3_domain_loads;
    uint64_t map_count;
    struct k4_map_range map_ranges[K4_MAX_MAP_RANGES];
    uint64_t io_case;
    uint64_t idt_vectors;
    uint64_t dirty_traps;
    uint64_t flag_leaks;
    uint64_t cr4_features;
    uint64_t umip_gp;
    uint64_t umip_vec;
};
_Static_assert(sizeof(struct k4_guest_layout) == 11 * sizeof(uint64_t), "host guest-layout ABI");
_Static_assert((K4_USER_BASE >> 12) == K4_USER_BASE_PFN, "user code PFN assembly ABI");
_Static_assert(((K4_USER_BASE + 2 * K4_PAGE) >> 12) == K4_USER_STACK_PFN, "user stack PFN assembly ABI");
_Static_assert(((K4_STAR_VALUE >> 32) & 0xffffu) == 0x0008u &&
               (((K4_STAR_VALUE >> 32) & 0xffffu) + 8u) == 0x0010u &&
               (((K4_STAR_VALUE >> 48) & 0xffffu) + 8u) == 0x0018u &&
               (((K4_STAR_VALUE >> 48) & 0xffffu) + 16u) == 0x0020u,
               "IA32_STAR selectors must match GDT Ring-0 CS/SS (0x08/0x10) and Ring-3 SS/CS (0x1b/0x23)");
_Static_assert(offsetof(struct k4_shared, cr3_domain_loads) == K4_CR3_LOADS_OFFSET, "CR3 count assembly ABI");
_Static_assert(K4_PAGE == 4096 && K4_MAX_MAP_RANGES >= 4, "page size and static batch capacity");
_Static_assert((K4_SHARED % K4_PAGE) == 0 && (K4_PML4 % K4_PAGE) == 0 &&
               (K4_PDPT % K4_PAGE) == 0 && (K4_PD % K4_PAGE) == 0 &&
               (K4_GDT % K4_PAGE) == 0 && (K4_DOMAIN_ROOTS % K4_PAGE) == 0 &&
               (K4_PT0 % K4_PAGE) == 0 &&
               (K4_ENTRY % K4_PAGE) == 0 && (K4_USER_CODE_PAGE % K4_PAGE) == 0 &&
               (K4_SAMPLES % K4_PAGE) == 0 && (K4_RESPONSES % K4_PAGE) == 0 &&
               (K4_STACK_BYTES % K4_PAGE) == 0 && (K4_IRQ_TOP % K4_PAGE) == 0 &&
               (K4_STACK_TOP % K4_PAGE) == 0 && (K4_FIRST_FREE % K4_PAGE) == 0 &&
               (K4_RAM % K4_PAGE) == 0, "K4 ABI addresses must be page-aligned");
_Static_assert(K4_SHARED + sizeof(struct k4_shared) <= K4_PML4, "shared page fits");
_Static_assert(K4_GDT + K4_PAGE <= K4_DOMAIN_ROOTS, "GDT precedes domain roots");
_Static_assert(K4_DOMAIN_ROOTS + K4_DOMAIN_ROOTS_BYTES <= K4_PT0 && K4_PT0 + K4_PAGE <= K4_ENTRY,
               "root manifest and boot PT0 fit before entry");
_Static_assert(K4_ENTRY < K4_USER_CODE_PAGE && K4_USER_CODE_PAGE + K4_PAGE <= K4_SAMPLES,
               "entry and user page precede sample area");
_Static_assert(K4_SAMPLES + K4_RPC_BUF_BYTES <= K4_RESPONSES, "RPC buffers do not overlap and stay ascending");
_Static_assert(K4_RESPONSES + K4_RPC_BUF_BYTES <= K4_IRQ_TOP - K4_PAGE,
               "responses precede IRQ stack page");
_Static_assert(K4_RESPONSES + K4_NRPC * sizeof(uint64_t) + K4_STACK_BYTES <= K4_IRQ_TOP - K4_STACK_BYTES,
               "IRQ stack stays 64 KiB beyond RPC buffers");
_Static_assert(K4_IRQ_TOP + K4_STACK_BYTES <= K4_STACK_TOP - K4_STACK_BYTES,
               "stack windows have a 64 KiB gap");
_Static_assert(K4_STACK_TOP + K4_STACK_BYTES <= K4_FIRST_FREE, "supervisor stack stays clear of heap");
_Static_assert(K4_FIRST_FREE + K4_HEAP_MAX_DENSITY_BYTES <= K4_RAM &&
               K4_HEAP_MAX_RPC_BYTES <= K4_HEAP_MAX_DENSITY_BYTES,
               "guest heap fits inside RAM");
#endif
#endif
