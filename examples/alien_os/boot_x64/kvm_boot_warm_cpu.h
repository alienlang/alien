/* Architectural vCPU capture/replay for the single-vCPU, userspace-device boot VM. */
#ifndef ALIEN_OS_KVM_BOOT_WARM_CPU_H
#define ALIEN_OS_KVM_BOOT_WARM_CPU_H

#define WARM_MAX_MSRS 1024u
#define WARM_MSR_TSC 0x10u
#define WARM_MSR_TSC_AUX 0xc0000103u

typedef struct {
    uint32_t nmsrs;
    uint32_t pad;
    struct kvm_msr_entry entries[WARM_MAX_MSRS];
} WarmMsrs;
_Static_assert(offsetof(WarmMsrs, entries) == offsetof(struct kvm_msrs, entries), "KVM MSR ABI");

typedef struct {
    struct kvm_regs regs;
    struct kvm_sregs sregs;
    struct kvm_vcpu_events events;
    struct kvm_debugregs debug;
    struct kvm_xcrs xcrs;
    struct kvm_mp_state mp;
    struct kvm_xsave *xsave;
    size_t xsave_size;
    unsigned long xsave_get;
    uint8_t clean_xmm0;
    uint8_t tsc_direct;
    uint64_t tsc;
    unsigned tsc_khz;
    WarmMsrs msrs;
} WarmCpu;

/* The caller supplies a disposable vCPU: SET probes must never touch a captured VM. */
static int warm_msr_probe(const Vm *probe, WarmMsrs *plan, uint32_t index, int required) {
    for (uint32_t i = 0; i < plan->nmsrs; ++i)
        if (plan->entries[i].index == index) return 0;
    WarmMsrs one = {.nmsrs = 1u, .entries = {{.index = index}}};
    if (ioctl(probe->vcpu_fd, KVM_GET_MSRS, &one) != 1 ||
        ioctl(probe->vcpu_fd, KVM_SET_MSRS, &one) != 1) {
        if (!required) return 0; /* Some advertised indices are read-only or CPUID-dependent. */
        fprintf(stderr, "kvm_boot: required MSR %#x is not restorable\n", index);
        return -1;
    }
    if (plan->nmsrs >= WARM_MAX_MSRS) return -1;
    plan->entries[plan->nmsrs++].index = index;
    return 0;
}

static const uint32_t warm_required_msrs[] = {
    0x1bu,                              /* APICBASE (mirrored by SREGS). */
    0x174u, 0x175u, 0x176u,              /* SYSENTER CS, ESP, EIP */
    0x1a0u, 0x277u, 0xc0000080u,         /* MISC_ENABLE, PAT, EFER */
    0xc0000081u, 0xc0000082u, 0xc0000083u, 0xc0000084u, /* STAR/LSTAR/CSTAR/SFMASK */
    0xc0000102u, WARM_MSR_TSC_AUX,       /* KERNEL_GS_BASE, TSC_AUX */
};
#define WARM_REQUIRED_MSRS ((unsigned)(sizeof warm_required_msrs / sizeof warm_required_msrs[0]))

static int warm_msr_discover(const Vm *probe, WarmMsrs *plan) {
    memset(plan, 0, sizeof *plan);
    for (size_t i = 0; i < WARM_REQUIRED_MSRS; ++i)
        if (warm_msr_probe(probe, plan, warm_required_msrs[i], 1) != 0) return -1;

    struct kvm_msr_list hdr = {0};
    int rc = ioctl(probe->kvm_fd, KVM_GET_MSR_INDEX_LIST, &hdr);
    if ((rc < 0 && errno != E2BIG) || !hdr.nmsrs || hdr.nmsrs > WARM_MAX_MSRS) {
        fprintf(stderr, "kvm_boot: cannot size KVM_GET_MSR_INDEX_LIST (%u indices)\n", hdr.nmsrs);
        return -1;
    }
    struct kvm_msr_list *list = calloc(1u, sizeof *list + hdr.nmsrs * sizeof list->indices[0]);
    if (!list) return -1;
    list->nmsrs = hdr.nmsrs;
    rc = ioctl(probe->kvm_fd, KVM_GET_MSR_INDEX_LIST, list);
    if (rc == 0 && list->nmsrs <= hdr.nmsrs) {
        for (uint32_t i = 0; rc == 0 && i < list->nmsrs; ++i) {
            uint32_t index = list->indices[i];
            if (index == WARM_MSR_TSC || (index >= 0x40000000u && index <= 0x4fffffffu))
                continue; /* TSC is replayed through the offset; PV MSRs are disabled. */
            rc = warm_msr_probe(probe, plan, index, 0);
        }
    } else rc = -1;
    free(list);
    if (rc != 0) fprintf(stderr, "kvm_boot: cannot enumerate restorable KVM MSRs\n");
    return rc;
}

/* The vCPU TSC offset bypasses KVM's per-VM MSR write synchronization heuristic.
 * Its unsigned representation lets offset and counter arithmetic wrap naturally. */
static int warm_tsc_offset(int fd, unsigned long request, uint64_t *offset) {
#ifdef KVM_VCPU_TSC_OFFSET
    struct kvm_device_attr attr = {.group = KVM_VCPU_TSC_CTRL, .attr = KVM_VCPU_TSC_OFFSET,
                                   .addr = (uintptr_t)offset};
    return ioctl(fd, request, &attr);
#else
    (void)fd; (void)request; (void)offset;
    errno = ENOTSUP;
    return -1;
#endif
}

static int warm_read_tsc(int fd, uint64_t *tsc) {
    struct { uint32_t nmsrs, pad; struct kvm_msr_entry entry; } read = {
        .nmsrs = 1u, .entry = {.index = WARM_MSR_TSC},
    };
    if (ioctl(fd, KVM_GET_MSRS, &read) != 1) return -1;
    *tsc = read.entry.data;
    return 0;
}

static inline uint64_t warm_host_rdtsc(void) {
    uint32_t lo, hi;
    __asm__ volatile("lfence; rdtsc" : "=a"(lo), "=d"(hi) :: "memory");
    return ((uint64_t)hi << 32) | lo;
}

static int warm_host_has_invariant_tsc(void) {
    uint32_t eax, ebx, ecx, edx;
    __asm__ volatile("cpuid" : "=a"(eax), "=b"(ebx), "=c"(ecx), "=d"(edx) : "a"(0x80000000u));
    if (eax < 0x80000007u) return 0;
    __asm__ volatile("cpuid" : "=a"(eax), "=b"(ebx), "=c"(ecx), "=d"(edx) : "a"(0x80000007u));
    return (edx & (UINT32_C(1) << 8)) != 0u;
}

static int warm_tsc_matches_host(int fd, uint64_t offset, uint64_t *out_tsc) {
    uint64_t h0 = warm_host_rdtsc();
    uint64_t g = 0;
    if (warm_read_tsc(fd, &g) != 0) return -1;
    uint64_t h1 = warm_host_rdtsc();
    if (out_tsc) *out_tsc = g;
    uint64_t implied = g - offset;
    return (h1 >= h0 && (h1 - h0) < UINT64_C(1000000) && (implied - h0) <= (h1 - h0)) ? 1 : 0;
}

static int warm_rewind_tsc(int fd, const WarmCpu *cpu, uint64_t *start_ns) {
    *start_ns = monotonic_ns();
    if (warm_fault_is(FAULT_TSC)) return 0;
    if (cpu->tsc_direct) {
        uint64_t offset = cpu->tsc - warm_host_rdtsc();
        return warm_tsc_offset(fd, KVM_SET_DEVICE_ATTR, &offset);
    }
    uint64_t offset, now;
    if (warm_tsc_offset(fd, KVM_GET_DEVICE_ATTR, &offset) != 0 || warm_read_tsc(fd, &now) != 0) return -1;
    offset += cpu->tsc - now;
    return warm_tsc_offset(fd, KVM_SET_DEVICE_ATTR, &offset);
}

static int warm_cpu_capture_fp(const Vm *vm, WarmCpu *cpu) {
    int size = 0;
    unsigned long request = KVM_GET_XSAVE;
#ifdef KVM_GET_XSAVE2
    size = ioctl(vm->vm_fd, KVM_CHECK_EXTENSION, KVM_CAP_XSAVE2);
    if (size < 0) return -1;
    if (size > 0) request = KVM_GET_XSAVE2;
#endif
    if (size == 0 && ioctl(vm->kvm_fd, KVM_CHECK_EXTENSION, KVM_CAP_XSAVE) <= 0) {
        errno = ENOTSUP;
        return -1;
    }
    if (size < (int)sizeof *cpu->xsave) size = (int)sizeof *cpu->xsave;
    cpu->xsave_size = (size_t)size;
    cpu->xsave_get = request;
    cpu->xsave = calloc(1u, cpu->xsave_size);
    struct kvm_fpu fpu = {0};
    if (!cpu->xsave || ioctl(vm->vcpu_fd, cpu->xsave_get, cpu->xsave) != 0 ||
        ioctl(vm->vcpu_fd, KVM_GET_FPU, &fpu) != 0) return -1;
    cpu->clean_xmm0 = fpu.xmm[0][0];
    return 0;
}

/* Reject incomplete or out-of-range ioctl inputs before changing the current VM. */
static int warm_cpu_valid(const WarmCpu *cpu) {
    return cpu->msrs.nmsrs >= WARM_REQUIRED_MSRS && cpu->msrs.nmsrs <= WARM_MAX_MSRS &&
           cpu->xsave != NULL && cpu->xsave_size >= sizeof *cpu->xsave && cpu->tsc_khz > 0u &&
           cpu->tsc_direct <= 1u && cpu->xcrs.nr_xcrs <= KVM_MAX_XCRS;
}

/* Once the I/O exit is drained, capture exclusively with GET ioctls. */
static int warm_cpu_capture(const Vm *vm, WarmCpu *cpu, const WarmMsrs *plan, int allow_tsc_direct) {
    if (plan->nmsrs < WARM_REQUIRED_MSRS || plan->nmsrs > WARM_MAX_MSRS) return -1;
    int fd = vm->vcpu_fd;
    static const int caps[] = {KVM_CAP_VCPU_EVENTS, KVM_CAP_DEBUGREGS, KVM_CAP_XCRS, KVM_CAP_MP_STATE};
    for (size_t i = 0; i < sizeof caps / sizeof caps[0]; ++i) {
        if (ioctl(vm->kvm_fd, KVM_CHECK_EXTENSION, caps[i]) > 0) continue;
        fprintf(stderr, "kvm_boot: required warm vCPU capability %d unavailable\n", caps[i]);
        return -1;
    }
    int khz = ioctl(fd, KVM_GET_TSC_KHZ, 0);
    uint64_t offset;
    if (khz <= 0 || warm_tsc_offset(fd, KVM_GET_DEVICE_ATTR, &offset) != 0) {
        fprintf(stderr, "kvm_boot: warm reset requires a stable KVM TSC rate and writable vCPU offset\n");
        return -1;
    }
    cpu->tsc_khz = (unsigned)khz;
    cpu->msrs = *plan;
    int probe_direct = allow_tsc_direct && warm_host_has_invariant_tsc();
    int tsc_direct_a = probe_direct ? warm_tsc_matches_host(fd, offset, NULL) : 0;
    if (tsc_direct_a < 0) return -1;
    if (ioctl(fd, KVM_GET_REGS, &cpu->regs) != 0 || ioctl(fd, KVM_GET_SREGS, &cpu->sregs) != 0 ||
        ioctl(fd, KVM_GET_VCPU_EVENTS, &cpu->events) != 0 || ioctl(fd, KVM_GET_DEBUGREGS, &cpu->debug) != 0 ||
        ioctl(fd, KVM_GET_XCRS, &cpu->xcrs) != 0 || ioctl(fd, KVM_GET_MP_STATE, &cpu->mp) != 0 ||
        warm_cpu_capture_fp(vm, cpu) != 0) {
        perror("kvm_boot: capture warm vCPU state");
        return -1;
    }
    int tsc_direct_b = probe_direct ? warm_tsc_matches_host(fd, offset, &cpu->tsc) :
                                      (warm_read_tsc(fd, &cpu->tsc) == 0 ? 0 : -1);
    if (tsc_direct_b < 0) {
        perror("kvm_boot: capture warm vCPU TSC");
        return -1;
    }
    cpu->tsc_direct = (uint8_t)(probe_direct && tsc_direct_a == 1 && tsc_direct_b == 1);
    int n = ioctl(fd, KVM_GET_MSRS, &cpu->msrs);
    if (n == (int)plan->nmsrs && warm_cpu_valid(cpu)) return 0;
    fprintf(stderr, "kvm_boot: KVM_GET_MSRS captured %d/%u\n", n, plan->nmsrs);
    return -1;
}

static int warm_cpu_restore(const Vm *vm, const WarmCpu *cpu, uint64_t *tsc_start_ns) {
    int fd = vm->vcpu_fd;
    /* Rewind guest TSC offset before KVM_SET_MSRS (future-proof for TSC_DEADLINE;
     * no in-kernel irqchip/LAPIC is created), establish mode before EFER/APICBASE
     * MSRs, and restore XSS before XSAVE. */
    if (ioctl(fd, KVM_SET_SREGS, &cpu->sregs) != 0 || ioctl(fd, KVM_SET_REGS, &cpu->regs) != 0 ||
        warm_rewind_tsc(fd, cpu, tsc_start_ns) != 0)
        goto fail;
    int n = ioctl(fd, KVM_SET_MSRS, &cpu->msrs);
    if (n != (int)cpu->msrs.nmsrs) {
        fprintf(stderr, "kvm_boot: KVM_SET_MSRS restored %d/%u (first failure %#x)\n",
                n, cpu->msrs.nmsrs, n >= 0 && (uint32_t)n < cpu->msrs.nmsrs ? cpu->msrs.entries[n].index : 0u);
        return -1;
    }
    if (ioctl(fd, KVM_SET_VCPU_EVENTS, &cpu->events) != 0 ||
        (!warm_fault_is(FAULT_DR0) && ioctl(fd, KVM_SET_DEBUGREGS, &cpu->debug) != 0) ||
        ioctl(fd, KVM_SET_XCRS, &cpu->xcrs) != 0 ||
        (!warm_fault_is(FAULT_XSAVE) && ioctl(fd, KVM_SET_XSAVE, cpu->xsave) != 0) ||
        ioctl(fd, KVM_SET_MP_STATE, &cpu->mp) != 0)
        goto fail;
    return 0;
fail:
    perror("kvm_boot: restore warm vCPU state");
    return -1;
}

/* Dirty XMM0 via the legacy FPU KVM ABI, independently of the XSAVE replay ABI. */
static int warm_cpu_dirty_xmm(int fd, uint8_t clean_xmm0) {
    struct kvm_fpu fpu = {0};
    if (ioctl(fd, KVM_GET_FPU, &fpu) != 0) return -1;
    fpu.xmm[0][0] = clean_xmm0 ^ 0x5a;
    return ioctl(fd, KVM_SET_FPU, &fpu);
}

/* Dirty DR0, clock offset, TSC_AUX and XMM0 even for the integer-only guest. */
static int warm_cpu_dirty_witness(const Vm *vm, const WarmCpu *cpu) {
    int fd = vm->vcpu_fd;
    struct kvm_debugregs debug = {0};
    uint64_t offset;
    if (warm_cpu_dirty_xmm(fd, cpu->clean_xmm0) != 0) return -1;
    if (ioctl(fd, KVM_GET_DEBUGREGS, &debug) != 0 || warm_tsc_offset(fd, KVM_GET_DEVICE_ATTR, &offset) != 0)
        return -1;
    debug.db[0] = cpu->debug.db[0] ^ UINT64_C(0x34560); /* DR7 stays unchanged. */
    offset += UINT64_C(2000) * cpu->tsc_khz; /* Inject a two-second clock difference. */
    if (ioctl(fd, KVM_SET_DEBUGREGS, &debug) != 0 || warm_tsc_offset(fd, KVM_SET_DEVICE_ATTR, &offset) != 0)
        return -1;
    for (uint32_t i = 0; i < cpu->msrs.nmsrs; ++i) {
        if (cpu->msrs.entries[i].index != WARM_MSR_TSC_AUX) continue;
        WarmMsrs one = {.nmsrs = 1u, .entries = {cpu->msrs.entries[i]}};
        one.entries[0].data ^= UINT64_C(0x34560);
        return ioctl(fd, KVM_SET_MSRS, &one) == 1 ? 0 : -1;
    }
    return -1; /* This MSR is mandatory for warm replay. */
}

static int warm_cpu_verify_extended(int fd, const WarmCpu *cpu) {
    struct kvm_vcpu_events events = {0};
    struct kvm_debugregs debug = {0};
    struct kvm_xcrs xcrs = {0};
    struct kvm_mp_state mp = {0};
    if (ioctl(fd, KVM_GET_VCPU_EVENTS, &events) != 0 || memcmp(&events, &cpu->events, sizeof events) != 0 ||
        ioctl(fd, KVM_GET_XCRS, &xcrs) != 0 || memcmp(&xcrs, &cpu->xcrs, sizeof xcrs) != 0 ||
        ioctl(fd, KVM_GET_MP_STATE, &mp) != 0 || memcmp(&mp, &cpu->mp, sizeof mp) != 0) return -1;
    if (ioctl(fd, KVM_GET_DEBUGREGS, &debug) != 0 || memcmp(&debug, &cpu->debug, sizeof debug) != 0) {
        fprintf(stderr, "kvm_boot: warm debug registers differ from checkpoint\n");
        return -1;
    }
    struct kvm_xsave *xsave = calloc(1u, cpu->xsave_size);
    if (!xsave) return -1;
    int ok = ioctl(fd, cpu->xsave_get, xsave) == 0 && memcmp(xsave, cpu->xsave, cpu->xsave_size) == 0;
    free(xsave);
    if (!ok) fprintf(stderr, "kvm_boot: warm XSAVE state differs from checkpoint\n");
    return ok ? 0 : -1;
}

static int warm_cpu_verify(const Vm *vm, const WarmCpu *cpu, uint64_t tsc_start_ns) {
    uint64_t tsc;
    if (warm_read_tsc(vm->vcpu_fd, &tsc) != 0) return -1;
    uint64_t elapsed_us = (monotonic_ns() - tsc_start_ns) / 1000u;
    /* Permit time spent in ioctls or preempted; reserve 100 us for clock-rate skew.
     * Unsigned subtraction rejects an observed clock behind the checkpoint too. */
    if (elapsed_us > UINT64_C(1000000) ||
        tsc - cpu->tsc > (elapsed_us + 100u) * cpu->tsc_khz / 1000u) {
        fprintf(stderr, "kvm_boot: warm TSC did not rewind to checkpoint\n");
        return -1;
    }
    struct kvm_regs regs = {0};
    struct kvm_sregs sregs = {0};
    WarmMsrs now = cpu->msrs;
    for (uint32_t i = 0; i < now.nmsrs; ++i) now.entries[i].data = ~cpu->msrs.entries[i].data;
    if (ioctl(vm->vcpu_fd, KVM_GET_REGS, &regs) != 0 ||
        ioctl(vm->vcpu_fd, KVM_GET_SREGS, &sregs) != 0 ||
        ioctl(vm->vcpu_fd, KVM_GET_MSRS, &now) != (int)now.nmsrs ||
        memcmp(&regs, &cpu->regs, sizeof regs) != 0 || memcmp(&sregs, &cpu->sregs, sizeof sregs) != 0) {
        fprintf(stderr, "kvm_boot: warm vCPU register readback differs from checkpoint\n");
        return -1;
    }
    for (uint32_t i = 0; i < now.nmsrs; ++i) {
        if (now.entries[i].data != cpu->msrs.entries[i].data) {
            fprintf(stderr, "kvm_boot: warm MSR %#x differs from checkpoint\n", now.entries[i].index);
            return -1;
        }
    }
    if (warm_cpu_verify_extended(vm->vcpu_fd, cpu) != 0) {
        fprintf(stderr, "kvm_boot: extended warm vCPU state differs from checkpoint\n");
        return -1;
    }
    return 0;
}

#endif /* ALIEN_OS_KVM_BOOT_WARM_CPU_H */
