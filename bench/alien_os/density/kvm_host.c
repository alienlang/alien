/* Linux/x86-64 host for the AlienOS K4 density, RPC and fault-storm benchmark. */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
#include <linux/kvm.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <time.h>
#include <unistd.h>

#include "kvm_abi.h"

extern const unsigned char k4_guest_start[], k4_guest_end[];
extern const struct k4_guest_layout k4_guest_layout;
extern const unsigned char k4_guest_layout_end[];

#define PT_PRESENT    (UINT64_C(1) << 0)
#define PT_WRITE      (UINT64_C(1) << 1)
#define PT_USER       (UINT64_C(1) << 2)
#define PT_ACCESSED   (UINT64_C(1) << 5)
#define PT_DIRTY      (UINT64_C(1) << 6)
#define PT_LARGE      (UINT64_C(1) << 7)
#define PT_NX         (UINT64_C(1) << 63)
#define PT_ADDRESS    UINT64_C(0x000ffffffffff000)
#define PT_LARGE_SIZE (UINT64_C(1) << 21)
#define CR0_PAGING    (UINT64_C(1) << 31)
#define CR0_WP        (UINT64_C(1) << 16)
#define CR4_PAE       (UINT64_C(1) << 5)
#define CR4_LA57      (UINT64_C(1) << 12)
#define CR4_PCIDE     (UINT64_C(1) << 17)
#define EFER_SCE      (UINT64_C(1) << 0)
#define EFER_LME      (UINT64_C(1) << 8)
#define EFER_LMA      (UINT64_C(1) << 10)
#define EFER_NXE      (UINT64_C(1) << 11)

enum {
    PT_ENTRIES = 512,
    USER_PML4_SLOT = K4_USER_BASE >> 39,
    READY_BOOT = K4_NDOMAIN,
    PREFAULT_MAX_CONSECUTIVE_STALLS = 64,
    PREFAULT_MAX_TOTAL_STALLS = 256,
};
enum prefault_state {
    PREFAULT_UNSUPPORTED = 0,
    PREFAULT_ON = 1,
    PREFAULT_PARTIAL = 2,
};
_Static_assert(K4_PAGE == PT_ENTRIES * sizeof(uint64_t), "x86-64 table size");
_Static_assert(K4_USER_BASE == (UINT64_C(1) << 39), "K4 user table indices");
_Static_assert(K4_RAM % PT_LARGE_SIZE == 0 && K4_RAM / PT_LARGE_SIZE <= PT_ENTRIES,
               "boot identity map fits one page directory");
_Static_assert(K4_DOMAIN_ROOTS + K4_DOMAIN_ROOTS_BYTES <= K4_ENTRY &&
               K4_ENTRY < K4_USER_CODE_PAGE &&
               K4_USER_CODE_PAGE + K4_PAGE <= K4_SAMPLES &&
               K4_SAMPLES + K4_RPC_BUF_BYTES <= K4_RESPONSES &&
               K4_RESPONSES + K4_RPC_BUF_BYTES <= K4_IRQ_TOP - K4_PAGE &&
               K4_IRQ_TOP < K4_STACK_TOP - K4_PAGE &&
               K4_STACK_TOP <= K4_FIRST_FREE,
               "host static region order must stay strictly ascending");

struct guest {
    int kvm, vm, vcpu;
    unsigned char *ram;
    struct kvm_run *run;
    size_t run_size;
    volatile struct k4_shared *shared;
    uint64_t launch_start_ns;
    uint64_t text_end;
    uint64_t syscall_entry;
    uint64_t bss_start;
    uint64_t bss_size;
    uint64_t heap_mapped_end;
    uint64_t image_pages_end;
    uint64_t prefault_requested_bytes;
    uint64_t prefault_bytes;
    unsigned int tsc_khz;
    enum prefault_state prefault_state;
    bool ram_allocated;
    bool can_prefault;
    bool static_mapped;
    bool heap_mapped;
};

_Static_assert(K4_RAM == 33554432, "K4_RAM must match k4_write_pte physical RAM bound");

static _Noreturn void guest_fatal(const struct guest *g, const char *what);

static _Noreturn void fatal(const char *what) {
    fprintf(stderr, "kvm_host: %s\n", what);
    exit(EXIT_FAILURE);
}

static _Noreturn void sys_fatal(const char *what) {
    const int err = errno;
    fprintf(stderr, "kvm_host: %s: %s\n", what, strerror(err));
    exit(EXIT_FAILURE);
}

static _Noreturn void probe_skip(const char *what) {
    printf("skip: %s\n", what);
    if (fflush(stdout) == EOF)
        sys_fatal("write probe result");
    exit(EXIT_SUCCESS);
}

static uint64_t now_ns(void) {
    struct timespec ts;
    if (clock_gettime(CLOCK_MONOTONIC_RAW, &ts) == -1)
        sys_fatal("CLOCK_MONOTONIC_RAW");
    return (uint64_t)ts.tv_sec * UINT64_C(1000000000) + (uint64_t)ts.tv_nsec;
}

static void guest_cpuid(const struct guest *g) {
    /* Grow only on E2BIG; other failures are not an unavailable accelerator. */
    for (unsigned int n = 128; n <= 4096; n *= 2) {
        struct kvm_cpuid2 *cpuid = calloc(1, sizeof(*cpuid) + n * sizeof(cpuid->entries[0]));
        if (!cpuid)
            sys_fatal("allocating CPUID table");
        cpuid->nent = n;
        if (ioctl(g->kvm, KVM_GET_SUPPORTED_CPUID, cpuid) == 0) {
            if (ioctl(g->vcpu, KVM_SET_CPUID2, cpuid) == -1)
                sys_fatal("KVM_SET_CPUID2");
            free(cpuid);
            return;
        }
        if (errno != E2BIG)
            sys_fatal("KVM_GET_SUPPORTED_CPUID");
        free(cpuid);
    }
    fatal("KVM_GET_SUPPORTED_CPUID: more than 4096 entries");
}

static uint64_t align_up_page(uint64_t value) {
    return (value + K4_PAGE - 1) & ~(uint64_t)(K4_PAGE - 1);
}

static const char *prefault_state_name(enum prefault_state state) {
    switch (state) {
    case PREFAULT_ON: return "on";
    case PREFAULT_UNSUPPORTED: return "unsupported";
    case PREFAULT_PARTIAL: return "partial";
    }
    fatal("invalid prefault state");
}

/* Verify that a freshly backed host range is completely zeroed. Called only on
 * already-populated ranges so it never faults extra pages or alters residency. */
static void host_verify_zero_range(const struct guest *g, uint64_t gpa, uint64_t size) {
    if (!size || (gpa % K4_PAGE) || (size % K4_PAGE) || gpa > K4_RAM || size > K4_RAM - gpa)
        fatal("invalid range for host zero validation");
    const uint64_t *p = (const void *)(g->ram + gpa);
    __asm__ volatile("" : "+r"(p) :: "memory");
    const size_t nwords = (size_t)(size / sizeof(*p));
    uint64_t acc = 0;
    for (size_t i = 0; i < nwords; i += 4)
        acc |= p[i] | p[i + 1] | p[i + 2] | p[i + 3];
    if (acc != 0)
        fatal("fresh anonymous guest memory failed zero invariant");
}

/* Centralize the single-use MAP_PRIVATE|MAP_ANONYMOUS guest RAM allocation.
 * Linux guarantees fresh private anonymous pages start zeroed on first backing;
 * single-use enforcement ensures guest RAM is never shared or reused across VMs. */
static void guest_alloc_fresh_ram(struct guest *g) {
    if (g->ram != NULL || g->ram_allocated)
        fatal("guest RAM allocation violates single-use invariant");

    /* Do not pre-fault this mapping: density measures the working set at READY. */
    void *mem = mmap(NULL, K4_RAM, PROT_READ | PROT_WRITE,
                     MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    if (mem == MAP_FAILED)
        sys_fatal("mmap guest RAM");
    if (madvise(mem, K4_RAM, MADV_NOHUGEPAGE) == -1 && errno != EINVAL)
        sys_fatal("MADV_NOHUGEPAGE for guest RAM");

    g->ram = mem;
    g->ram_allocated = true;
}

static void guest_validate_layout(struct guest *g) {
    const uintptr_t image_start = (uintptr_t)k4_guest_start;
    const uintptr_t image_end = (uintptr_t)k4_guest_end;
    if (image_end <= image_start || image_end - image_start > K4_SAMPLES - K4_ENTRY)
        fatal("guest image empty or overlaps the sample area");

    const uintptr_t layout_start = (uintptr_t)&k4_guest_layout;
    const uintptr_t layout_end = (uintptr_t)k4_guest_layout_end;
    if (layout_end <= layout_start ||
        layout_end - layout_start != sizeof(struct k4_guest_layout))
        fatal("embedded guest layout metadata size mismatch");

    const struct k4_guest_layout *l = &k4_guest_layout;
    const uint64_t image_size = (uint64_t)(image_end - image_start);
    const uint64_t image_pages_end = K4_ENTRY + align_up_page(image_size);
    if (l->magic != K4_LAYOUT_MAGIC || l->version != K4_LAYOUT_VERSION)
        fatal("invalid embedded guest layout metadata header");
    if (l->entry != K4_ENTRY || l->user_page != K4_USER_CODE_PAGE)
        fatal("embedded guest entry or user page mismatch");
    if (l->user_end <= l->user_page || l->user_end - l->user_page > K4_PAGE ||
        l->user_page < K4_ENTRY || l->user_page - K4_ENTRY + K4_PAGE > image_size)
        fatal("embedded guest user code page out of bounds");
    if ((l->text_end % K4_PAGE) != 0 || l->text_end < l->user_page + K4_PAGE ||
        l->text_end >= l->image_end || l->text_end > K4_ENTRY + image_size)
        fatal("embedded guest W^X text boundary invalid or misaligned");
    if (l->image_end != K4_ENTRY + image_size)
        fatal("embedded guest binary length does not match linker image end");
    if ((l->bss_start % K4_PAGE) != 0 || l->bss_start != image_pages_end ||
        l->bss_end <= l->bss_start || (l->bss_page_end % K4_PAGE) != 0 ||
        l->bss_page_end != align_up_page(l->bss_end))
        fatal("embedded guest BSS metadata invalid or misaligned");

    /* Host-side assertion for strict ascending static region order:
     * domains -> pt0 -> entry -> user -> text_end -> bss -> samples -> responses -> irq -> stack -> heap. */
    if (!(K4_GDT + K4_PAGE <= K4_DOMAIN_ROOTS &&
          K4_DOMAIN_ROOTS + K4_DOMAIN_ROOTS_BYTES <= K4_PT0 &&
          K4_PT0 + K4_PAGE <= l->entry &&
          l->entry < l->user_page &&
          l->user_page + K4_PAGE <= l->text_end &&
          l->text_end < l->bss_start &&
          l->bss_start < l->bss_page_end &&
          l->bss_page_end <= K4_SAMPLES &&
          K4_SAMPLES + K4_RPC_BUF_BYTES <= K4_RESPONSES &&
          K4_RESPONSES + K4_RPC_BUF_BYTES <= K4_IRQ_TOP - K4_PAGE &&
          K4_IRQ_TOP <= K4_STACK_TOP - K4_STACK_BYTES &&
          K4_STACK_TOP <= K4_FIRST_FREE &&
          K4_FIRST_FREE + K4_HEAP_MAX_DENSITY_BYTES <= K4_RAM))
        fatal("guest layout violates ascending region order");

    if (l->syscall_entry < l->user_page + K4_PAGE || l->syscall_entry >= l->text_end)
        fatal("embedded guest SYSCALL entry outside verified supervisor text");

    g->text_end = l->text_end;
    g->syscall_entry = l->syscall_entry;
    g->image_pages_end = image_pages_end;
    g->bss_start = l->bss_start;
    g->bss_size = l->bss_page_end - l->bss_start;
}

static void guest_probe_prefault(struct guest *g) {
    g->can_prefault = false;
    g->prefault_state = PREFAULT_UNSUPPORTED;
#if defined(KVM_CAP_PRE_FAULT_MEMORY) && defined(KVM_PRE_FAULT_MEMORY)
    int ext_fd = g->kvm;
#ifdef KVM_CAP_CHECK_EXTENSION_VM
    int vm_ext = ioctl(g->kvm, KVM_CHECK_EXTENSION, KVM_CAP_CHECK_EXTENSION_VM);
    if (vm_ext == -1)
        sys_fatal("KVM_CHECK_EXTENSION(KVM_CAP_CHECK_EXTENSION_VM)");
    if (vm_ext < 0)
        fatal("KVM_CHECK_EXTENSION(KVM_CAP_CHECK_EXTENSION_VM): negative return");
    if (vm_ext > 0)
        ext_fd = g->vm;
#endif
    int cap = ioctl(ext_fd, KVM_CHECK_EXTENSION, KVM_CAP_PRE_FAULT_MEMORY);
    if (cap == -1) {
        if (errno == ENOSYS || errno == EOPNOTSUPP)
            return;
        sys_fatal("KVM_CHECK_EXTENSION(KVM_CAP_PRE_FAULT_MEMORY)");
    }
    if (cap < 0)
        fatal("KVM_CHECK_EXTENSION(KVM_CAP_PRE_FAULT_MEMORY): negative return");
    if (cap > 0) {
        g->can_prefault = true;
        g->prefault_state = PREFAULT_ON;
    }
#endif
}

static void guest_verify_prefault_accounting(const struct guest *g) {
    if (g->prefault_state == PREFAULT_ON) {
        if (g->prefault_requested_bytes == 0 ||
            g->prefault_bytes != g->prefault_requested_bytes)
            fatal("prefault state on does not match prefaulted byte count");
    } else if (g->prefault_state == PREFAULT_UNSUPPORTED) {
        if (g->prefault_bytes != 0)
            fatal("prefault state unsupported recorded prefaulted bytes");
    } else if (g->prefault_state == PREFAULT_PARTIAL) {
        if (g->prefault_bytes >= g->prefault_requested_bytes)
            fatal("prefault state partial recorded complete prefault coverage");
    } else {
        fatal("invalid prefault provenance state");
    }
}

static void guest_prefault_npt(struct guest *g, uint64_t gpa, uint64_t size) {
    if (!size)
        return;
    if ((gpa % K4_PAGE) || (size % K4_PAGE) || gpa > K4_RAM || size > K4_RAM - gpa)
        fatal("KVM_PRE_FAULT_MEMORY: invalid guest range");
    g->prefault_requested_bytes += size;
#if defined(KVM_CAP_PRE_FAULT_MEMORY) && defined(KVM_PRE_FAULT_MEMORY)
    if (!g->can_prefault)
        return;

    struct kvm_pre_fault_memory pf = { .gpa = gpa, .size = size, .flags = 0 };
    const uint64_t max_progress_steps = size / K4_PAGE;
    uint64_t progress_steps = 0;
    unsigned consecutive_stalls = 0;
    unsigned total_stalls = 0;

    while (pf.size > 0) {
        const uint64_t before_size = pf.size;
        const uint64_t before_gpa = pf.gpa;
        errno = 0;
        const int rc = ioctl(g->vcpu, KVM_PRE_FAULT_MEMORY, &pf);
        const int err = errno;

        if (rc != 0 && rc != -1)
            fatal("KVM_PRE_FAULT_MEMORY: unexpected ioctl return value");
        if (pf.flags != 0 ||
            (pf.padding[0] | pf.padding[1] | pf.padding[2] | pf.padding[3] | pf.padding[4]) != 0)
            fatal("KVM_PRE_FAULT_MEMORY: malformed flags or padding update");
        if (pf.size > before_size || pf.gpa < before_gpa ||
            pf.gpa - before_gpa != before_size - pf.size ||
            (pf.gpa % K4_PAGE) != 0 || (pf.size % K4_PAGE) != 0)
            fatal("KVM_PRE_FAULT_MEMORY: malformed progress update");

        const uint64_t advanced = before_size - pf.size;
        if (rc == 0) {
            if (advanced == 0)
                fatal("KVM_PRE_FAULT_MEMORY: zero progress on success");
            g->prefault_bytes += advanced;
            consecutive_stalls = 0;
            if (++progress_steps > max_progress_steps)
                fatal("KVM_PRE_FAULT_MEMORY: progress step bound exceeded");
            continue;
        }

        if (err == ENOSYS || err == EOPNOTSUPP) {
            if (advanced != 0)
                fatal("KVM_PRE_FAULT_MEMORY: progress reported with unsupported error");
            g->can_prefault = false;
            g->prefault_state =
                (g->prefault_bytes > 0 || g->prefault_state == PREFAULT_PARTIAL)
                    ? PREFAULT_PARTIAL
                    : PREFAULT_UNSUPPORTED;
            return;
        }
        if (err == EINTR || err == EAGAIN) {
            if (advanced > 0) {
                g->prefault_bytes += advanced;
                consecutive_stalls = 0;
                if (++progress_steps > max_progress_steps)
                    fatal("KVM_PRE_FAULT_MEMORY: progress step bound exceeded");
            } else if (++consecutive_stalls >= PREFAULT_MAX_CONSECUTIVE_STALLS ||
                       ++total_stalls >= PREFAULT_MAX_TOTAL_STALLS) {
                g->prefault_state = PREFAULT_PARTIAL;
                return;
            }
            continue;
        }

        if (err == 0)
            fatal("KVM_PRE_FAULT_MEMORY: ioctl failed with errno=0");
        errno = err;
        sys_fatal("KVM_PRE_FAULT_MEMORY");
    }
#endif
}

static void guest_populate_range(struct guest *g, uint64_t gpa, uint64_t size) {
    if (!size || (gpa % K4_PAGE) || (size % K4_PAGE) || gpa > K4_RAM || size > K4_RAM - gpa)
        fatal("invalid guest populate range");
    bool backed = false;
#ifdef MADV_POPULATE_WRITE
    int rc;
    do {
        rc = madvise(g->ram + gpa, size, MADV_POPULATE_WRITE);
    } while (rc == -1 && errno == EINTR);
    if (rc == 0)
        backed = true;
    else if (errno != EINVAL && errno != ENOSYS)
        sys_fatal("MADV_POPULATE_WRITE");
#endif
    if (!backed) {
        for (uint64_t off = 0; off < size; off += K4_PAGE)
            ((volatile unsigned char *)g->ram)[gpa + off] |= 0;
    }
    guest_prefault_npt(g, gpa, size);
}

static void guest_validate_map_ranges(const struct guest *g, uint64_t mode,
                                      const struct k4_map_range *ranges, uint64_t count,
                                      bool *out_is_heap, uint64_t *out_expected_heap) {
    if (mode != K4_DENSITY && mode != K4_RPC && mode != K4_STORM)
        guest_fatal(g, "mode must not request range mapping");
    if (!count || count > K4_MAX_MAP_RANGES)
        guest_fatal(g, "invalid guest range mapping count");

    const bool is_heap = ranges[0].gpa >= K4_FIRST_FREE;
    if (!is_heap && g->static_mapped)
        guest_fatal(g, "repeated static guest mapping request");
    if (is_heap && g->heap_mapped)
        guest_fatal(g, "repeated heap guest mapping request");

    const uint64_t max_heap_end = K4_FIRST_FREE +
        (mode == K4_RPC ? K4_HEAP_MAX_RPC_BYTES : K4_HEAP_MAX_DENSITY_BYTES);
    uint64_t prev_end = 0;
    uint64_t expected_heap = g->heap_mapped_end;
    for (uint64_t i = 0; i < count; ++i) {
        const uint64_t gpa = ranges[i].gpa;
        const uint64_t size = ranges[i].size;
        if (!size || (gpa % K4_PAGE) || (size % K4_PAGE) || gpa > K4_RAM ||
            size > K4_RAM - gpa || (i > 0 && gpa < prev_end))
            guest_fatal(g, "invalid or overlapping guest mapping range");
        if ((gpa >= K4_FIRST_FREE) != is_heap)
            guest_fatal(g, "mixed static and heap guest mapping request");

        const uint64_t end = gpa + size;
        if (is_heap) {
            if (gpa != expected_heap || end > max_heap_end)
                guest_fatal(g, "invalid or out-of-bounds guest heap mapping request");
            expected_heap = end;
        } else {
            const bool ok =
                (gpa == g->bss_start && size == g->bss_size) ||
                (gpa == K4_IRQ_TOP - K4_PAGE && size == K4_PAGE) ||
                (mode == K4_DENSITY && gpa == K4_DOMAIN_ROOTS && size == K4_DOMAIN_ROOTS_BYTES) ||
                (mode == K4_RPC &&
                 ((gpa == K4_SAMPLES && size == K4_RPC_BUF_BYTES) ||
                  (gpa == K4_RESPONSES && size == K4_RPC_BUF_BYTES)));
            if (!ok)
                guest_fatal(g, "disallowed static guest mapping range");
        }
        prev_end = end;
    }

    *out_is_heap = is_heap;
    *out_expected_heap = expected_heap;
}

static void guest_map_ranges(struct guest *g, uint64_t mode) {
    const uint64_t count = g->shared->map_count;
    if (!count || count > K4_MAX_MAP_RANGES)
        guest_fatal(g, "invalid guest range mapping count");

    struct k4_map_range ranges[K4_MAX_MAP_RANGES];
    for (uint64_t i = 0; i < count; ++i) {
        ranges[i].gpa = g->shared->map_ranges[i].gpa;
        ranges[i].size = g->shared->map_ranges[i].size;
    }

    bool is_heap = false;
    uint64_t expected_heap = g->heap_mapped_end;
    guest_validate_map_ranges(g, mode, ranges, count, &is_heap, &expected_heap);

    for (uint64_t i = 0; i < count; ++i)
        guest_populate_range(g, ranges[i].gpa, ranges[i].size);

    if (is_heap) {
        g->heap_mapped_end = expected_heap;
        g->heap_mapped = true;
    } else {
        g->static_mapped = true;
    }
    g->shared->map_count = 0;
}

static void guest_memory(struct guest *g, uint64_t mode) {
    guest_validate_layout(g);
    guest_alloc_fresh_ram(g);

    const uint64_t boot_len = K4_GDT + K4_PAGE - K4_SHARED;
    host_verify_zero_range(g, K4_SHARED, boot_len);
    host_verify_zero_range(g, K4_PT0, K4_PAGE);

    const uintptr_t image_start = (uintptr_t)k4_guest_start;
    const uintptr_t image_end = (uintptr_t)k4_guest_end;
    g->shared = (void *)(g->ram + K4_SHARED);
    g->shared->mode = mode;
    memcpy(g->ram + K4_ENTRY, k4_guest_start, image_end - image_start);

    *(uint64_t *)(g->ram + K4_PML4) = K4_PDPT | PT_PRESENT | PT_WRITE;
    *(uint64_t *)(g->ram + K4_PDPT) = K4_PD | PT_PRESENT | PT_WRITE;
    uint64_t *pt0 = (void *)(g->ram + K4_PT0);
    /* PDE 0 (0x000000..0x1fffff): unmap NULL page 0, map code/rodata R+X, and data/tables/bss R+W+NX. */
    pt0[0] = 0;
    for (size_t slot = 1; slot < PT_ENTRIES; ++slot) {
        const uint64_t addr = (uint64_t)slot * K4_PAGE;
        const bool is_code = (addr >= K4_ENTRY && addr < g->text_end);
        pt0[slot] = addr | PT_PRESENT | (is_code ? 0 : (PT_WRITE | PT_NX));
    }
    uint64_t *pd = (void *)(g->ram + K4_PD);
    pd[0] = K4_PT0 | PT_PRESENT | PT_WRITE;
    /* PDE 1..15 (0x200000..K4_RAM): RPC buffers, stacks, and 24 MiB domain heap are strictly NX. */
    for (uint64_t addr = PT_LARGE_SIZE; addr < K4_RAM; addr += PT_LARGE_SIZE)
        pd[addr / PT_LARGE_SIZE] = addr | PT_PRESENT | PT_WRITE | PT_LARGE | PT_NX;

    const uint64_t gdt[] = {
        0, UINT64_C(0x00af9b000000ffff), UINT64_C(0x00cf93000000ffff),
        UINT64_C(0x00cff3000000ffff), UINT64_C(0x00affb000000ffff), 0, 0,
    };
    memcpy(g->ram + K4_GDT, gdt, sizeof(gdt));

    struct kvm_userspace_memory_region region = {
        .slot = 0, .guest_phys_addr = 0, .memory_size = K4_RAM,
        .userspace_addr = (uintptr_t)g->ram,
    };
    if (ioctl(g->vm, KVM_SET_USER_MEMORY_REGION, &region) == -1)
        sys_fatal("KVM_SET_USER_MEMORY_REGION");
}

static void guest_long_mode(const struct guest *g) {
    struct kvm_sregs s;
    if (ioctl(g->vcpu, KVM_GET_SREGS, &s) == -1)
        sys_fatal("KVM_GET_SREGS");

    s.cs = (struct kvm_segment){
        .limit = UINT32_MAX, .selector = 0x08, .type = 11,
        .present = 1, .s = 1, .l = 1, .g = 1,
    };
    s.ds = (struct kvm_segment){
        .limit = UINT32_MAX, .selector = 0x10, .type = 3,
        .present = 1, .db = 1, .s = 1, .g = 1,
    };
    s.es = s.fs = s.gs = s.ss = s.ds;
    s.gdt.base = K4_GDT;
    s.gdt.limit = 7 * sizeof(uint64_t) - 1; /* The guest fills TSS slots 5 and 6. */
    s.idt.base = 0;
    s.idt.limit = 0;
    s.cr0 = 0x80010033u; /* PG | WP | NE | ET | MP | PE */
    s.cr3 = K4_PML4;
    s.cr4 = (1u << 5) | (1u << 9) | (1u << 10); /* PAE | OSFXSR | OSXMMEXCPT */
    s.efer = EFER_SCE | EFER_LME | EFER_LMA | EFER_NXE;
    if (ioctl(g->vcpu, KVM_SET_SREGS, &s) == -1)
        sys_fatal("KVM_SET_SREGS");

    struct kvm_regs regs = { .rip = K4_ENTRY, .rsp = K4_STACK_TOP, .rflags = 2 };
    if (ioctl(g->vcpu, KVM_SET_REGS, &regs) == -1)
        sys_fatal("KVM_SET_REGS");
}

static void guest_open(struct guest *g, uint64_t mode) {
    if (mode == K4_DENSITY)
        g->launch_start_ns = now_ns();
    g->kvm = open("/dev/kvm", O_RDWR | O_CLOEXEC);
    if (g->kvm == -1) {
        if (mode == K4_PROBE && (errno == ENOENT || errno == ENODEV || errno == ENXIO ||
                                 errno == EACCES || errno == EPERM))
            probe_skip("/dev/kvm unavailable");
        sys_fatal("open /dev/kvm");
    }
    int api = ioctl(g->kvm, KVM_GET_API_VERSION, 0);
    if (api == -1)
        sys_fatal("KVM_GET_API_VERSION");
    if (api != KVM_API_VERSION)
        fatal("KVM API version mismatch");

    g->vm = ioctl(g->kvm, KVM_CREATE_VM, 0);
    if (g->vm == -1) {
        if (mode == K4_PROBE && (errno == ENODEV || errno == ENXIO || errno == EOPNOTSUPP ||
                                 errno == EBUSY || errno == EACCES || errno == EPERM))
            probe_skip("KVM_CREATE_VM unavailable");
        sys_fatal("KVM_CREATE_VM");
    }
    int tss_cap = ioctl(g->kvm, KVM_CHECK_EXTENSION, KVM_CAP_SET_TSS_ADDR);
    if (tss_cap == -1)
        sys_fatal("KVM_CHECK_EXTENSION(KVM_CAP_SET_TSS_ADDR)");
    /* VMX reserves three pages outside the guest RAM, after its default identity-map page. */
    if (tss_cap && ioctl(g->vm, KVM_SET_TSS_ADDR, 0xfffbd000UL) == -1)
        sys_fatal("KVM_SET_TSS_ADDR");

    guest_memory(g, mode);
    g->vcpu = ioctl(g->vm, KVM_CREATE_VCPU, 0);
    if (g->vcpu == -1)
        sys_fatal("KVM_CREATE_VCPU");
    int run_size = ioctl(g->kvm, KVM_GET_VCPU_MMAP_SIZE, 0);
    if (run_size == -1)
        sys_fatal("KVM_GET_VCPU_MMAP_SIZE");
    if (run_size < 0 || (size_t)run_size < sizeof(*g->run))
        fatal("KVM_GET_VCPU_MMAP_SIZE: kvm_run mapping too small");
    g->run_size = (size_t)run_size;
    g->run = mmap(NULL, g->run_size, PROT_READ | PROT_WRITE, MAP_SHARED, g->vcpu, 0);
    if (g->run == MAP_FAILED)
        sys_fatal("mmap kvm_run");

    guest_cpuid(g);
    guest_long_mode(g);
    g->heap_mapped_end = K4_FIRST_FREE;
    guest_probe_prefault(g);
    /* Populate NPT only for pages guest_memory already wrote plus the initial stack page. */
    guest_prefault_npt(g, K4_SHARED, K4_GDT + K4_PAGE - K4_SHARED);
    guest_prefault_npt(g, K4_PT0, K4_PAGE);
    guest_prefault_npt(g, K4_ENTRY, g->image_pages_end - K4_ENTRY);
    guest_populate_range(g, K4_STACK_TOP - K4_PAGE, K4_PAGE);
    host_verify_zero_range(g, K4_STACK_TOP - K4_PAGE, K4_PAGE);
}

static unsigned int guest_tsc_khz(const struct guest *g, uint64_t mode) {
    int cap = ioctl(g->kvm, KVM_CHECK_EXTENSION, KVM_CAP_GET_TSC_KHZ);
    if (cap == -1)
        sys_fatal("KVM_CHECK_EXTENSION(KVM_CAP_GET_TSC_KHZ)");
    if (!cap) {
        if (mode == K4_PROBE)
            probe_skip("KVM guest TSC frequency query unavailable");
        fatal("KVM guest TSC frequency query unavailable");
    }
    int khz = ioctl(g->vcpu, KVM_GET_TSC_KHZ, 0);
    if (khz == -1) {
        /* Documented by KVM_GET_TSC_KHZ: the host TSC is unstable. */
        if (errno == EIO && mode == K4_PROBE)
            probe_skip("KVM host TSC is unstable");
        sys_fatal("KVM_GET_TSC_KHZ");
    }
    if (khz <= 0)
        fatal("KVM_GET_TSC_KHZ: nonpositive guest frequency");
    return (unsigned int)khz;
}

static void guest_close(struct guest *g) {
    munmap(g->run, g->run_size);
    g->run = NULL;
    close(g->vcpu);
    close(g->vm);
    munmap(g->ram, K4_RAM);
    g->ram = NULL;
    close(g->kvm);
}

static _Noreturn void guest_fatal(const struct guest *g, const char *what) {
    const struct kvm_run *r = g->run;
    fprintf(stderr, "kvm_host: %s (KVM exit=%" PRIu32 ", guest error=%" PRIu64
                    ", detail=%#" PRIx64,
            what, r->exit_reason, g->shared->error, g->shared->detail);
    struct kvm_regs regs;
    if (ioctl(g->vcpu, KVM_GET_REGS, &regs) == 0)
        fprintf(stderr, ", rip=%#" PRIx64, (uint64_t)regs.rip);
    if (r->exit_reason == KVM_EXIT_FAIL_ENTRY)
        fprintf(stderr, ", hardware_reason=%#" PRIx64,
                (uint64_t)r->fail_entry.hardware_entry_failure_reason);
    else if (r->exit_reason == KVM_EXIT_INTERNAL_ERROR)
        fprintf(stderr, ", suberror=%" PRIu32, r->internal.suberror);
    else if (r->exit_reason == KVM_EXIT_MMIO)
        fprintf(stderr, ", mmio_addr=%#" PRIx64, (uint64_t)r->mmio.phys_addr);
    else if (r->exit_reason == KVM_EXIT_IO)
        fprintf(stderr, ", port=%#x, direction=%u, size=%u, count=%" PRIu32,
                (unsigned)r->io.port, (unsigned)r->io.direction,
                (unsigned)r->io.size, r->io.count);
    fputs(")\n", stderr);
    exit(EXIT_FAILURE);
}

static void guest_run(struct guest *g, uint64_t mode, unsigned char expected,
                      uint64_t *stop_ns) {
    for (;;) {
        int rc;
        do {
            rc = ioctl(g->vcpu, KVM_RUN, 0);
        } while (rc == -1 && errno == EINTR);
        if (rc == -1)
            sys_fatal("KVM_RUN");
        if (stop_ns)
            *stop_ns = now_ns();

        const struct kvm_run *r = g->run;
        if (r->exit_reason != KVM_EXIT_IO)
            guest_fatal(g, "expected guest status I/O");
        if (r->io.direction != KVM_EXIT_IO_OUT || r->io.port != K4_PORT ||
            r->io.size != 1 || r->io.count != 1 || r->io.data_offset < sizeof(*r) ||
            r->io.data_offset >= g->run_size ||
            (uint64_t)r->io.size * r->io.count > g->run_size - r->io.data_offset)
            guest_fatal(g, "malformed guest status I/O");
        const unsigned char status = ((const unsigned char *)r)[r->io.data_offset];
        if (status == K4_FAIL || g->shared->error)
            guest_fatal(g, "guest reported failure");
        if (g->shared->mode != mode)
            guest_fatal(g, "guest changed benchmark mode");
        if (status == K4_MAP_RANGES && mode != K4_PROBE &&
            (mode != K4_DENSITY || expected == K4_READY)) {
            guest_map_ranges(g, mode);
            continue;
        }
        if (status != expected) {
            char message[96];
            snprintf(message, sizeof(message), "unexpected guest status %u (expected %u)",
                     (unsigned)status, (unsigned)expected);
            guest_fatal(g, message);
        }
        break;
    }
}

struct memory_rollup { uint64_t pss_kib, rss_kib; };

static struct memory_rollup memory_rollup(void) {
    FILE *file = fopen("/proc/self/smaps_rollup", "re");
    if (!file)
        sys_fatal("open /proc/self/smaps_rollup");
    struct memory_rollup result = {0};
    bool have_pss = false, have_rss = false;
    char line[256], unit[4];
    while (fgets(line, sizeof(line), file)) {
        if (sscanf(line, "Pss: %" SCNu64 " %3s", &result.pss_kib, unit) == 2)
            have_pss = strcmp(unit, "kB") == 0;
        else if (sscanf(line, "Rss: %" SCNu64 " %3s", &result.rss_kib, unit) == 2)
            have_rss = strcmp(unit, "kB") == 0;
    }
    if (ferror(file))
        sys_fatal("read /proc/self/smaps_rollup");
    if (fclose(file) == EOF)
        sys_fatal("close /proc/self/smaps_rollup");
    if (!have_pss || !have_rss || !result.pss_kib || result.pss_kib > result.rss_kib)
        fatal("/proc/self/smaps_rollup: invalid PSS/RSS");
    return result;
}

static uint64_t guest_resident_kib(const struct guest *g) {
    unsigned char resident[K4_RAM / K4_PAGE];
    if (mincore(g->ram, K4_RAM, resident) == -1)
        sys_fatal("mincore guest memory at READY");
    uint64_t pages = 0;
    for (size_t i = 0; i < sizeof(resident); ++i)
        pages += resident[i] & 1u;
    return pages * (K4_PAGE / 1024);
}

static uint64_t cycles_to_ns(const struct guest *g, uint64_t cycles) {
    /* Use the guest TSC frequency, not the host's nominal CPU frequency. */
    const __uint128_t ns = (__uint128_t)cycles * 1000000u / g->tsc_khz;
    if (ns > UINT64_MAX)
        guest_fatal(g, "guest time overflows nanosecond output");
    return (uint64_t)ns;
}

_Static_assert(K4_DOMAIN_ROOTS % sizeof(uint64_t) == 0 &&
               K4_DOMAIN_ROOTS + K4_NDOMAIN * sizeof(uint64_t) <= K4_ENTRY &&
               K4_ENTRY < K4_RAM, "root manifest fits before the guest image");
_Static_assert(K4_DOMAIN_PAGES == 6, "four page tables and two private leaves per domain");

struct ready_walk {
    const struct guest *g;
    unsigned domain;
    bool seen[K4_RAM / K4_PAGE];
};

static _Noreturn void ready_mapping_error(const struct ready_walk *walk, const char *table,
                                          size_t slot, uint64_t value, const char *reason) {
    char message[160];
    if (walk->domain == READY_BOOT)
        snprintf(message, sizeof(message), "READY boot %s[%zu]=%#" PRIx64 ": %s",
                 table, slot, value, reason);
    else
        snprintf(message, sizeof(message), "READY domain %u %s[%zu]=%#" PRIx64 ": %s",
                 walk->domain, table, slot, value, reason);
    guest_fatal(walk->g, message);
}

static void ready_expect_entry(const struct ready_walk *walk, const char *table,
                               size_t slot, uint64_t entry, uint64_t expected, uint64_t hw) {
    /* Match every other bit too: no software, cache, global, PAT or reserved bits. */
    if ((entry & ~hw) != expected)
        ready_mapping_error(walk, table, slot, entry, "unexpected mapping or flags");
}

static void ready_empty_tail(const struct ready_walk *walk, const char *name,
                             const uint64_t *table, size_t first_unused) {
    for (size_t slot = first_unused; slot < PT_ENTRIES; ++slot)
        ready_expect_entry(walk, name, slot, table[slot], 0, 0);
}

static const uint64_t *ready_table(const struct guest *g, uint64_t addr) {
    if (addr % K4_PAGE || addr > K4_RAM - K4_PAGE)
        guest_fatal(g, "READY page table outside aligned guest RAM");
    return (const void *)(g->ram + addr);
}

static uint64_t ready_claim_frame(struct ready_walk *walk, const char *table,
                                  size_t slot, uint64_t addr) {
    if (addr % K4_PAGE || addr < K4_FIRST_FREE || addr > K4_RAM - K4_PAGE)
        ready_mapping_error(walk, table, slot, addr, "private frame outside aligned guest heap");
    const size_t page = addr / K4_PAGE;
    if (walk->seen[page])
        ready_mapping_error(walk, table, slot, addr, "aliased private frame");
    walk->seen[page] = true;
    return addr;
}

static uint64_t ready_private_entry(struct ready_walk *walk, const char *table,
                                    size_t slot, uint64_t entry, uint64_t flags, uint64_t hw) {
    const uint64_t addr = entry & PT_ADDRESS;
    ready_expect_entry(walk, table, slot, entry, addr | flags, hw);
    return ready_claim_frame(walk, table, slot, addr);
}

static void ready_supervisor_map(const struct ready_walk *walk) {
    const uint64_t supervisor = PT_PRESENT | PT_WRITE;
    const uint64_t *pml4 = ready_table(walk->g, K4_PML4);
    const uint64_t *pdpt = ready_table(walk->g, K4_PDPT);
    const uint64_t *pd = ready_table(walk->g, K4_PD);
    const uint64_t *pt0 = ready_table(walk->g, K4_PT0);
    ready_expect_entry(walk, "PML4", 0, pml4[0], K4_PDPT | supervisor, PT_ACCESSED);
    ready_empty_tail(walk, "PML4", pml4, 1);
    ready_expect_entry(walk, "PDPT", 0, pdpt[0], K4_PD | supervisor, PT_ACCESSED);
    ready_empty_tail(walk, "PDPT", pdpt, 1);
    ready_expect_entry(walk, "PD", 0, pd[0], K4_PT0 | supervisor, PT_ACCESSED);
    ready_expect_entry(walk, "PT0", 0, pt0[0], 0, 0); /* NULL page must stay unmapped */
    for (size_t slot = 1; slot < PT_ENTRIES; ++slot) {
        const uint64_t addr = (uint64_t)slot * K4_PAGE;
        const bool is_code = (addr >= K4_ENTRY && addr < walk->g->text_end);
        const uint64_t want = addr | PT_PRESENT | (is_code ? 0 : (PT_WRITE | PT_NX));
        const uint64_t hw = is_code ? PT_ACCESSED : (PT_ACCESSED | PT_DIRTY);
        ready_expect_entry(walk, "PT0", slot, pt0[slot], want, hw);
    }
    for (size_t slot = 1; slot < K4_RAM / PT_LARGE_SIZE; ++slot)
        ready_expect_entry(walk, "PD", slot, pd[slot],
                           slot * PT_LARGE_SIZE | supervisor | PT_LARGE | PT_NX, PT_ACCESSED | PT_DIRTY);
    ready_empty_tail(walk, "PD", pd, K4_RAM / PT_LARGE_SIZE);
    if (memcmp(walk->g->ram + K4_ENTRY, k4_guest_start, walk->g->text_end - K4_ENTRY) != 0)
        guest_fatal(walk->g, "READY guest code/rodata modified in guest RAM");
}

static void ready_domain_map(struct ready_walk *walk, uint64_t root, uint64_t code_page) {
    const uint64_t supervisor = PT_PRESENT | PT_WRITE;
    const uint64_t user = PT_PRESENT | PT_USER;
    const uint64_t branch = user | PT_WRITE;
    const uint64_t data = branch | PT_NX, data_hw = PT_ACCESSED | PT_DIRTY;

    const uint64_t *pml4 = ready_table(walk->g, ready_claim_frame(walk, "roots", walk->domain, root));
    ready_expect_entry(walk, "PML4", 0, pml4[0], K4_PDPT | supervisor, PT_ACCESSED);
    const uint64_t pdpt_addr = ready_private_entry(walk, "PML4", USER_PML4_SLOT,
                                                   pml4[USER_PML4_SLOT], branch, PT_ACCESSED);
    ready_empty_tail(walk, "PML4", pml4, USER_PML4_SLOT + 1);

    const uint64_t *pdpt = ready_table(walk->g, pdpt_addr);
    const uint64_t pd_addr = ready_private_entry(walk, "PDPT", 0, pdpt[0], branch, PT_ACCESSED);
    ready_empty_tail(walk, "PDPT", pdpt, 1);

    const uint64_t *pd = ready_table(walk->g, pd_addr);
    const uint64_t pt_addr = ready_private_entry(walk, "PD", 0, pd[0], branch, PT_ACCESSED);
    ready_empty_tail(walk, "PD", pd, 1);

    const uint64_t *pt = ready_table(walk->g, pt_addr);
    ready_expect_entry(walk, "PT", 0, pt[0], code_page | user, PT_ACCESSED);
    ready_private_entry(walk, "PT", 1, pt[1], data, data_hw);
    ready_private_entry(walk, "PT", 2, pt[2], data, data_hw);
    ready_empty_tail(walk, "PT", pt, 3);
}

static void ready_verify_syscall_msrs(const struct guest *g) {
    static const uint32_t indices[7] = {
        K4_MSR_STAR, K4_MSR_LSTAR, K4_MSR_CSTAR, K4_MSR_FMASK,
        K4_MSR_SYSENTER_CS, K4_MSR_SYSENTER_ESP, K4_MSR_SYSENTER_EIP,
    };
    struct {
        struct kvm_msrs hdr;
        struct kvm_msr_entry entries[7];
    } req;
    memset(&req, 0, sizeof(req));
    req.hdr.nmsrs = 7;
    for (unsigned i = 0; i < 7; ++i) {
        req.entries[i].index = indices[i];
        req.entries[i].data = ~UINT64_C(0); /* poison before readback */
    }
    int n = ioctl(g->vcpu, KVM_GET_MSRS, &req.hdr);
    if (n == -1)
        sys_fatal("KVM_GET_MSRS for SYSCALL/SYSENTER attestation");
    if (n != 7)
        guest_fatal(g, "KVM_GET_MSRS returned incomplete SYSCALL/SYSENTER MSR set");
    if (req.entries[0].data != K4_STAR_VALUE)
        guest_fatal(g, "IA32_STAR mismatch at READY/PROBE");
    if (req.entries[1].data != g->syscall_entry)
        guest_fatal(g, "IA32_LSTAR mismatch at READY/PROBE");
    if (req.entries[2].data != 0)
        guest_fatal(g, "IA32_CSTAR must remain zero");
    if (req.entries[3].data != K4_FMASK_VALUE)
        guest_fatal(g, "IA32_FMASK mismatch at READY/PROBE");
    if (req.entries[4].data != 0 || req.entries[5].data != 0 || req.entries[6].data != 0)
        guest_fatal(g, "IA32_SYSENTER MSRs must remain zero");
}

static void ready_verify_paging(const struct guest *g) {
    /* The single vCPU is stopped at READY; SREGS and tables are one snapshot. */
    const uint64_t cr0_required = CR0_PAGING | CR0_WP;
    const uint64_t efer_required = EFER_SCE | EFER_LME | EFER_LMA | EFER_NXE;
    struct kvm_sregs s;
    if (ioctl(g->vcpu, KVM_GET_SREGS, &s) == -1)
        sys_fatal("KVM_GET_SREGS at READY");
    if ((s.cr0 & cr0_required) != cr0_required || !(s.cr4 & CR4_PAE) ||
        (s.cr4 & (CR4_LA57 | CR4_PCIDE)) || (s.efer & efer_required) != efer_required ||
        s.cr3 != K4_PML4 || s.cs.selector != 0x08 || s.ss.selector != 0x10)
        guest_fatal(g, "unexpected vCPU paging state at READY");
    ready_verify_syscall_msrs(g);

    const uint64_t code = K4_USER_CODE_PAGE;
    const uint64_t image_size = (uintptr_t)k4_guest_end - (uintptr_t)k4_guest_start;
    if (code - K4_ENTRY + K4_PAGE > image_size)
        guest_fatal(g, "linked user code frame is outside the embedded guest image");

    struct ready_walk walk = { .g = g, .domain = READY_BOOT };
    ready_supervisor_map(&walk);
    const uint64_t *roots = (const void *)(g->ram + K4_DOMAIN_ROOTS);
    for (unsigned i = 0; i < K4_NDOMAIN; ++i) {
        walk.domain = i;
        ready_domain_map(&walk, roots[i], code);
    }
}

static uint64_t check_domain_loads(const struct guest *g, unsigned sweeps, const char *phase) {
    const uint64_t loads = g->shared->cr3_domain_loads;
    /* Aggregate check: one protection probe plus one load per domain per sweep. */
    const uint64_t expected = 1 + (uint64_t)K4_NDOMAIN * sweeps;
    if (loads != expected) {
        char message[128];
        snprintf(message, sizeof(message), "%s CR3 domain loads: got %" PRIu64 ", expected %" PRIu64,
                 phase, loads, expected);
        guest_fatal(g, message);
    }
    return loads;
}

static void density(struct guest *g) {
    uint64_t ready_ns, done_ns;
    guest_run(g, K4_DENSITY, K4_READY, &ready_ns);
    /* Measure first so the verification walk cannot fault in guest pages
       or add to the measured READY working set. */
    const struct memory_rollup mem = memory_rollup();
    const uint64_t resident = guest_resident_kib(g);
    const uint64_t allocated = g->shared->allocated_kib;
    const uint64_t expected_kib = K4_NDOMAIN * K4_DOMAIN_PAGES * (K4_PAGE / 1024);
    if (allocated != expected_kib || allocated > resident)
        guest_fatal(g, "invalid guest allocation count at READY");
    if (!g->static_mapped || !g->heap_mapped ||
        g->heap_mapped_end != K4_FIRST_FREE + expected_kib * 1024)
        guest_fatal(g, "guest heap mapping mismatch at READY");
    guest_verify_prefault_accounting(g);
    check_domain_loads(g, 1, "READY");
    ready_verify_paging(g);

    /* Run a full untimed warmup at the same live population. */
    guest_run(g, K4_DENSITY, K4_WARM_DONE, NULL);
    check_domain_loads(g, 2, "WARM");
    const uint64_t ping_start_ns = now_ns();
    guest_run(g, K4_DENSITY, K4_DONE, &done_ns);
    const uint64_t loads = check_domain_loads(g, 3, "DONE");
    printf("%" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64
           " %" PRIu64 " %" PRIu64 " %s\n", ready_ns - g->launch_start_ns, done_ns - ping_start_ns,
           mem.pss_kib, mem.rss_kib, mem.pss_kib, mem.rss_kib, resident, loads,
           prefault_state_name(g->prefault_state));
}

static int compare_cycles(const void *a, const void *b) {
    const uint64_t x = *(const uint64_t *)a, y = *(const uint64_t *)b;
    return (x > y) - (x < y);
}

static void rpc(struct guest *g) {
    guest_run(g, K4_RPC, K4_DONE, NULL);
    if (!g->static_mapped || !g->heap_mapped ||
        g->heap_mapped_end != K4_FIRST_FREE + K4_HEAP_MAX_RPC_BYTES)
        guest_fatal(g, "guest range mapping mismatch in rpc_pipeline");
    guest_verify_prefault_accounting(g);
    const uint64_t checksum = g->shared->checksum;
    const uint64_t elapsed_cycles = g->shared->elapsed_cycles;
    const uint64_t expected_loads = 1 + K4_RPC_DOMAINS + 3 + (uint64_t)K4_NRPC * 5;
    if (g->shared->cr3_domain_loads != expected_loads)
        guest_fatal(g, "unexpected CR3 domain load count in rpc_pipeline");
    if (checksum != UINT64_C(27347974960210088))
        guest_fatal(g, "unexpected 50,000-request RPC checksum");

    /* Sort after the VM exits, so percentile calculation cannot perturb the guest. */
    uint64_t *samples = (void *)(g->ram + K4_SAMPLES);
    __uint128_t total = 0;
    for (size_t i = 0; i < K4_NRPC; ++i) {
        if (!samples[i])
            guest_fatal(g, "zero or missing RPC latency sample");
        total += samples[i];
    }
    if (total > elapsed_cycles)
        guest_fatal(g, "sum of RPC latencies exceeds the enclosing elapsed time");
    qsort(samples, K4_NRPC, sizeof(*samples), compare_cycles);
    const uint64_t p50 = samples[(50 * K4_NRPC + 99) / 100 - 1];
    const uint64_t p99 = samples[(99 * K4_NRPC + 99) / 100 - 1];
    printf("%" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 "\n",
           cycles_to_ns(g, elapsed_cycles), cycles_to_ns(g, p50), cycles_to_ns(g, p99), checksum);
}

static void storm(struct guest *g) {
    guest_run(g, K4_STORM, K4_DONE, NULL);
    if (!g->static_mapped || !g->heap_mapped ||
        g->heap_mapped_end != K4_FIRST_FREE + K4_HEAP_MAX_DENSITY_BYTES)
        guest_fatal(g, "guest range mapping mismatch in fault_storm_100");
    guest_verify_prefault_accounting(g);
    const uint64_t recovered = g->shared->recovered, healthy = g->shared->healthy;
    const uint64_t cycles = g->shared->elapsed_cycles;
    const uint64_t expected_loads = 1 + (uint64_t)K4_NDOMAIN * 2 + (uint64_t)K4_NFAULT +
        (K4_NDOMAIN - K4_NFAULT) + (uint64_t)K4_NFAULT * 2;
    if (g->shared->cr3_domain_loads != expected_loads)
        guest_fatal(g, "unexpected CR3 domain load count in fault_storm_100");
    if (recovered != K4_NFAULT || healthy != K4_NDOMAIN - K4_NFAULT || !cycles)
        guest_fatal(g, "invalid fault-storm result");
    printf("%" PRIu64 " %" PRIu64 " %" PRIu64 "\n", cycles_to_ns(g, cycles), recovered, healthy);
}

int main(int argc, char **argv) {
    static const char *const names[] = {
        [K4_PROBE] = "probe", [K4_DENSITY] = "density_1000",
        [K4_RPC] = "rpc_pipeline", [K4_STORM] = "fault_storm_100",
    };
    unsigned mode = 0;
    if (argc == 2) {
        while (mode < sizeof(names) / sizeof(names[0]) && strcmp(argv[1], names[mode]) != 0)
            ++mode;
    }
    if (argc != 2 || mode == sizeof(names) / sizeof(names[0])) {
        fprintf(stderr, "usage: %s probe|density_1000|rpc_pipeline|fault_storm_100\n", argv[0]);
        return 2;
    }

    struct guest g = {0};
    guest_open(&g, mode);
    switch (mode) {
    case K4_PROBE:
        guest_run(&g, K4_PROBE, K4_DONE, NULL);
        if (g.static_mapped || g.heap_mapped || g.heap_mapped_end != K4_FIRST_FREE)
            guest_fatal(&g, "probe mode must not map guest ranges");
        guest_verify_prefault_accounting(&g);
        ready_verify_syscall_msrs(&g);
        (void)guest_tsc_khz(&g, mode);
        puts("ok");
        break;
    case K4_DENSITY:
        density(&g);
        break;
    case K4_RPC:
        g.tsc_khz = guest_tsc_khz(&g, mode);
        rpc(&g);
        break;
    case K4_STORM:
        g.tsc_khz = guest_tsc_khz(&g, mode);
        storm(&g);
        break;
    }
    guest_close(&g);
    if (fflush(stdout) == EOF)
        sys_fatal("write benchmark result");
    return EXIT_SUCCESS;
}
