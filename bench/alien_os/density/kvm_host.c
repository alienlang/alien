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
#define EFER_LME      (UINT64_C(1) << 8)
#define EFER_LMA      (UINT64_C(1) << 10)
#define EFER_NXE      (UINT64_C(1) << 11)

enum {
    PT_ENTRIES = 512,
    USER_PML4_SLOT = K4_USER_BASE >> 39,
    READY_BOOT = K4_NDOMAIN,
};
_Static_assert(K4_PAGE == PT_ENTRIES * sizeof(uint64_t), "x86-64 table size");
_Static_assert(K4_USER_BASE == (UINT64_C(1) << 39), "K4 user table indices");
_Static_assert(K4_RAM % PT_LARGE_SIZE == 0 && K4_RAM / PT_LARGE_SIZE <= PT_ENTRIES,
               "boot identity map fits one page directory");

struct guest {
    int kvm, vm, vcpu;
    unsigned char *ram;
    struct kvm_run *run;
    size_t run_size;
    volatile struct k4_shared *shared;
    uint64_t launch_start_ns;
    unsigned int tsc_khz;
};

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

static void guest_memory(struct guest *g, uint64_t mode) {
    const uintptr_t image_start = (uintptr_t)k4_guest_start;
    const uintptr_t image_end = (uintptr_t)k4_guest_end;
    if (image_end <= image_start || image_end - image_start > K4_SAMPLES - K4_ENTRY)
        fatal("guest image empty or overlaps the sample area");

    /* Do not pre-fault this mapping: density measures the working set at READY. */
    g->ram = mmap(NULL, K4_RAM, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    if (g->ram == MAP_FAILED)
        sys_fatal("mmap guest RAM");
    if (madvise(g->ram, K4_RAM, MADV_NOHUGEPAGE) == -1 && errno != EINVAL)
        sys_fatal("MADV_NOHUGEPAGE for guest RAM");

    g->shared = (void *)(g->ram + K4_SHARED);
    g->shared->mode = mode;
    memcpy(g->ram + K4_ENTRY, k4_guest_start, image_end - image_start);

    *(uint64_t *)(g->ram + K4_PML4) = K4_PDPT | PT_PRESENT | PT_WRITE;
    *(uint64_t *)(g->ram + K4_PDPT) = K4_PD | PT_PRESENT | PT_WRITE;
    uint64_t *pd = (void *)(g->ram + K4_PD);
    for (uint64_t addr = 0; addr < K4_RAM; addr += PT_LARGE_SIZE)
        pd[addr / PT_LARGE_SIZE] = addr | PT_PRESENT | PT_WRITE | PT_LARGE;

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
    s.efer = (1u << 8) | (1u << 10) | (1u << 11); /* LME | LMA | NXE */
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

static void guest_close(const struct guest *g) {
    munmap(g->run, g->run_size);
    close(g->vcpu);
    close(g->vm);
    munmap(g->ram, K4_RAM);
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

static void guest_run(const struct guest *g, uint64_t mode, unsigned char expected,
                      uint64_t *stop_ns) {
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
        r->io.data_offset >= g->run_size)
        guest_fatal(g, "malformed guest status I/O");
    const unsigned char status = ((const unsigned char *)r)[r->io.data_offset];
    if (status == K4_FAIL || g->shared->error)
        guest_fatal(g, "guest reported failure");
    if (g->shared->mode != mode)
        guest_fatal(g, "guest changed benchmark mode");
    if (status != expected) {
        char message[96];
        snprintf(message, sizeof(message), "unexpected guest status %u (expected %u)",
                 (unsigned)status, (unsigned)expected);
        guest_fatal(g, message);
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
    ready_expect_entry(walk, "PML4", 0, pml4[0], K4_PDPT | supervisor, PT_ACCESSED);
    ready_empty_tail(walk, "PML4", pml4, 1);
    ready_expect_entry(walk, "PDPT", 0, pdpt[0], K4_PD | supervisor, PT_ACCESSED);
    ready_empty_tail(walk, "PDPT", pdpt, 1);
    for (size_t slot = 0; slot < K4_RAM / PT_LARGE_SIZE; ++slot)
        ready_expect_entry(walk, "PD", slot, pd[slot],
                           slot * PT_LARGE_SIZE | supervisor | PT_LARGE, PT_ACCESSED | PT_DIRTY);
    ready_empty_tail(walk, "PD", pd, K4_RAM / PT_LARGE_SIZE);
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

static void ready_verify_paging(const struct guest *g) {
    /* The single vCPU is stopped at READY; SREGS and tables are one snapshot. */
    const uint64_t cr0_required = CR0_PAGING | CR0_WP;
    const uint64_t efer_required = EFER_LME | EFER_LMA | EFER_NXE;
    struct kvm_sregs s;
    if (ioctl(g->vcpu, KVM_GET_SREGS, &s) == -1)
        sys_fatal("KVM_GET_SREGS at READY");
    if ((s.cr0 & cr0_required) != cr0_required || !(s.cr4 & CR4_PAE) ||
        (s.cr4 & (CR4_LA57 | CR4_PCIDE)) || (s.efer & efer_required) != efer_required ||
        s.cr3 != K4_PML4)
        guest_fatal(g, "unexpected vCPU paging state at READY");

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

static void density(const struct guest *g) {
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
    check_domain_loads(g, 1, "READY");
    ready_verify_paging(g);

    /* Run a full untimed warmup at the same live population. */
    guest_run(g, K4_DENSITY, K4_WARM_DONE, NULL);
    check_domain_loads(g, 2, "WARM");
    const uint64_t ping_start_ns = now_ns();
    guest_run(g, K4_DENSITY, K4_DONE, &done_ns);
    const uint64_t loads = check_domain_loads(g, 3, "DONE");
    printf("%" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64
           " %" PRIu64 " %" PRIu64 "\n", ready_ns - g->launch_start_ns, done_ns - ping_start_ns,
           mem.pss_kib, mem.rss_kib, mem.pss_kib, mem.rss_kib, resident, loads);
}

static int compare_cycles(const void *a, const void *b) {
    const uint64_t x = *(const uint64_t *)a, y = *(const uint64_t *)b;
    return (x > y) - (x < y);
}

static void rpc(const struct guest *g) {
    guest_run(g, K4_RPC, K4_DONE, NULL);
    const uint64_t checksum = g->shared->checksum;
    const uint64_t elapsed_cycles = g->shared->elapsed_cycles;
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

static void storm(const struct guest *g) {
    guest_run(g, K4_STORM, K4_DONE, NULL);
    const uint64_t recovered = g->shared->recovered, healthy = g->shared->healthy;
    const uint64_t cycles = g->shared->elapsed_cycles;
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
