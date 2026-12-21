/* Architectural vCPU capture/replay header shared with standalone warm_kvm_bench.c.
 * Full warm vCPU/MSR/XSAVE/TSC orchestration for kvm_boot lives in Pure Alien (kvm_boot_warm_cpu.aln). */
#ifndef ALIEN_OS_KVM_BOOT_WARM_CPU_H
#define ALIEN_OS_KVM_BOOT_WARM_CPU_H

#define WARM_MAX_MSRS 1024u
#define WARM_MSR_TSC 0x10u
#define WARM_MSR_TSC_AUX 0xc0000103u

typedef struct {
    uint32_t nmsrs, pad;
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
    uint8_t clean_xmm0, tsc_direct;
    uint64_t tsc;
    unsigned tsc_khz;
    WarmMsrs msrs;
} WarmCpu;

static const uint32_t warm_required_msrs[] = {
    0x1bu,                                              /* APICBASE (mirrored by SREGS). */
    0x174u, 0x175u, 0x176u,                             /* SYSENTER CS, ESP, EIP */
    0x1a0u, 0x277u, 0xc0000080u,                        /* MISC_ENABLE, PAT, EFER */
    0xc0000081u, 0xc0000082u, 0xc0000083u, 0xc0000084u, /* STAR/LSTAR/CSTAR/SFMASK */
    0xc0000102u, WARM_MSR_TSC_AUX,                      /* KERNEL_GS_BASE, TSC_AUX */
};
#define WARM_REQUIRED_MSRS ((unsigned)(sizeof warm_required_msrs / sizeof warm_required_msrs[0]))

static const struct { unsigned long get, set; size_t off, sz; } warm_state_tbl[6] = {
    {KVM_GET_SREGS, KVM_SET_SREGS, offsetof(WarmCpu, sregs), sizeof(struct kvm_sregs)},
    {KVM_GET_REGS, KVM_SET_REGS, offsetof(WarmCpu, regs), sizeof(struct kvm_regs)},
    {KVM_GET_VCPU_EVENTS, KVM_SET_VCPU_EVENTS, offsetof(WarmCpu, events), sizeof(struct kvm_vcpu_events)},
    {KVM_GET_DEBUGREGS, KVM_SET_DEBUGREGS, offsetof(WarmCpu, debug), sizeof(struct kvm_debugregs)},
    {KVM_GET_XCRS, KVM_SET_XCRS, offsetof(WarmCpu, xcrs), sizeof(struct kvm_xcrs)},
    {KVM_GET_MP_STATE, KVM_SET_MP_STATE, offsetof(WarmCpu, mp), sizeof(struct kvm_mp_state)},
};

static int warm_msr1(int fd, unsigned long req, uint32_t idx, uint64_t *val) {
    struct { uint32_t nmsrs, pad; struct kvm_msr_entry entry; } m = {
        .nmsrs = 1u, .entry = {.index = idx, .data = val ? *val : 0u},
    };
    if (ioctl(fd, req, &m) != 1) return -1;
    if (val) *val = m.entry.data;
    return 0;
}

/* The caller supplies a disposable vCPU: SET probes must never touch a captured VM. */
static int warm_msr_probe(const Vm *probe, WarmMsrs *plan, uint32_t index, int required) {
    /* Only the 13 required MSRs can collide with KVM's unique index list (O(13) check). */
    uint32_t scan = plan->nmsrs < WARM_REQUIRED_MSRS ? plan->nmsrs : WARM_REQUIRED_MSRS;
    for (uint32_t i = 0; i < scan; ++i)
        if (plan->entries[i].index == index) return 0;
    uint64_t v = 0;
    /* Some advertised indices are read-only or CPUID-dependent. */
    if (warm_msr1(probe->vcpu_fd, KVM_GET_MSRS, index, &v) != 0 ||
        warm_msr1(probe->vcpu_fd, KVM_SET_MSRS, index, &v) != 0)
        return required ? -1 : 0;
    if (plan->nmsrs >= WARM_MAX_MSRS) return -1;
    plan->entries[plan->nmsrs++].index = index;
    return 0;
}

static int warm_msr_discover(const Vm *probe, WarmMsrs *plan) {
    memset(plan, 0, sizeof *plan);
    for (size_t i = 0; i < WARM_REQUIRED_MSRS; ++i)
        if (warm_msr_probe(probe, plan, warm_required_msrs[i], 1) != 0) return -1;
    struct kvm_msr_list hdr = {0};
    int rc = ioctl(probe->kvm_fd, KVM_GET_MSR_INDEX_LIST, &hdr);
    if ((rc < 0 && errno != E2BIG) || !hdr.nmsrs || hdr.nmsrs > WARM_MAX_MSRS) return -1;
    struct kvm_msr_list *list = calloc(1u, sizeof *list + hdr.nmsrs * sizeof list->indices[0]);
    if (!list) return -1;
    list->nmsrs = hdr.nmsrs;
    rc = ioctl(probe->kvm_fd, KVM_GET_MSR_INDEX_LIST, list);
    if (rc == 0 && list->nmsrs <= hdr.nmsrs) {
        for (uint32_t i = 0; rc == 0 && i < list->nmsrs; ++i) {
            uint32_t idx = list->indices[i];
            /* TSC is replayed through the offset; PV MSRs are disabled. */
            if (idx != WARM_MSR_TSC && (idx < 0x40000000u || idx > 0x4fffffffu))
                rc = warm_msr_probe(probe, plan, idx, 0);
        }
    } else rc = -1;
    free(list);
    return rc;
}

/* The vCPU TSC offset bypasses KVM's per-VM MSR write synchronization heuristic.
 * Its unsigned representation lets offset and counter arithmetic wrap naturally. */
static int warm_tsc_offset(int fd, unsigned long req, uint64_t *offset) {
#ifdef KVM_VCPU_TSC_OFFSET
    struct kvm_device_attr attr = {.group = KVM_VCPU_TSC_CTRL, .attr = KVM_VCPU_TSC_OFFSET,
                                   .addr = (uintptr_t)offset};
    return ioctl(fd, req, &attr);
#else
    (void)fd; (void)req; (void)offset; errno = ENOTSUP; return -1;
#endif
}

static inline uint64_t warm_host_rdtsc(void) {
    uint32_t lo, hi;
    __asm__ volatile("lfence; rdtsc" : "=a"(lo), "=d"(hi) :: "memory");
    return ((uint64_t)hi << 32) | lo;
}

static int warm_tsc_probe(int fd, uint64_t offset, int direct, uint64_t *out_tsc) {
    uint64_t h0 = warm_host_rdtsc(), g = 0;
    if (warm_msr1(fd, KVM_GET_MSRS, WARM_MSR_TSC, &g) != 0) return -1;
    if (out_tsc) *out_tsc = g;
    if (!direct) return 0;
    uint64_t h1 = warm_host_rdtsc();
    return (h1 >= h0 && (h1 - h0) < UINT64_C(1000000) && ((g - offset) - h0) <= (h1 - h0)) ? 1 : 0;
}

/* Reject incomplete or out-of-range ioctl inputs before changing the current VM. */
static int warm_cpu_valid(const WarmCpu *cpu) {
    return cpu->msrs.nmsrs >= WARM_REQUIRED_MSRS && cpu->msrs.nmsrs <= WARM_MAX_MSRS &&
           cpu->xsave != NULL && cpu->xsave_size >= sizeof *cpu->xsave && cpu->tsc_khz > 0u &&
           cpu->tsc_direct <= 1u && cpu->xcrs.nr_xcrs <= KVM_MAX_XCRS;
}

static int warm_state_io(int fd, void *cpu, int lo, int hi, int is_set, int skip_dr0) {
    for (int i = lo; i < hi; ++i) {
        if (skip_dr0 && i == 3) continue;
        if (ioctl(fd, is_set ? warm_state_tbl[i].set : warm_state_tbl[i].get,
                  (uint8_t *)cpu + warm_state_tbl[i].off) != 0)
            return -1;
    }
    return 0;
}

/* Once the I/O exit is drained, capture exclusively with GET ioctls. */
static int warm_cpu_capture(const Vm *vm, WarmCpu *cpu, const WarmMsrs *plan, int allow_tsc_direct) {
    static const int caps[4] = {KVM_CAP_VCPU_EVENTS, KVM_CAP_DEBUGREGS, KVM_CAP_XCRS, KVM_CAP_MP_STATE};
    if (plan->nmsrs < WARM_REQUIRED_MSRS || plan->nmsrs > WARM_MAX_MSRS) return -1;
    for (int i = 0; i < 4; ++i)
        if (ioctl(vm->kvm_fd, KVM_CHECK_EXTENSION, caps[i]) <= 0) return -1;
    int fd = vm->vcpu_fd, khz = ioctl(fd, KVM_GET_TSC_KHZ, 0), xsz = 0;
    uint64_t offset;
    if (khz <= 0 || warm_tsc_offset(fd, KVM_GET_DEVICE_ATTR, &offset) != 0) return -1;
    uint32_t a = 0, b = 0, c = 0, d = 0;
    __asm__ volatile("cpuid" : "=a"(a), "=b"(b), "=c"(c), "=d"(d) : "a"(0x80000000u));
    if (a >= 0x80000007u) __asm__ volatile("cpuid" : "=a"(a), "=b"(b), "=c"(c), "=d"(d) : "a"(0x80000007u));
    int pdir = allow_tsc_direct && a >= 0x80000007u && (d & (UINT32_C(1) << 8)) != 0u;
    int tda = pdir ? warm_tsc_probe(fd, offset, 1, NULL) : 0, tdb;
    unsigned long xreq = KVM_GET_XSAVE;
#ifdef KVM_GET_XSAVE2
    if ((xsz = ioctl(vm->vm_fd, KVM_CHECK_EXTENSION, KVM_CAP_XSAVE2)) < 0) return -1;
    if (xsz > 0) xreq = KVM_GET_XSAVE2;
#endif
    if (tda < 0 || (xsz == 0 && ioctl(vm->kvm_fd, KVM_CHECK_EXTENSION, KVM_CAP_XSAVE) <= 0)) return -1;
    cpu->tsc_khz = (unsigned)khz;
    cpu->msrs = *plan;
    cpu->xsave_size = (size_t)(xsz < (int)sizeof *cpu->xsave ? (int)sizeof *cpu->xsave : xsz);
    cpu->xsave_get = xreq;
    struct kvm_fpu fpu = {0};
    if (!(cpu->xsave = calloc(1u, cpu->xsave_size)) || warm_state_io(fd, cpu, 0, 6, 0, 0) != 0 ||
        ioctl(fd, xreq, cpu->xsave) != 0 || ioctl(fd, KVM_GET_FPU, &fpu) != 0 ||
        (tdb = warm_tsc_probe(fd, offset, pdir, &cpu->tsc)) < 0)
        return -1;
    cpu->clean_xmm0 = fpu.xmm[0][0];
    cpu->tsc_direct = (uint8_t)(pdir && tda == 1 && tdb == 1);
    return ioctl(fd, KVM_GET_MSRS, &cpu->msrs) == (int)plan->nmsrs && warm_cpu_valid(cpu) ? 0 : -1;
}

static int warm_cpu_restore(const Vm *vm, const WarmCpu *cpu, uint64_t *tsc_start_ns) {
    int fd = vm->vcpu_fd;
    /* Rewind guest TSC offset before KVM_SET_MSRS (future-proof for TSC_DEADLINE;
     * no in-kernel irqchip/LAPIC is created), establish mode before EFER/APICBASE
     * MSRs, and restore XSS before XSAVE. */
    if (warm_state_io(fd, (void *)cpu, 0, 2, 1, 0) != 0) return -1;
    *tsc_start_ns = monotonic_ns();
    if (!warm_fault_is(FAULT_TSC)) {
        uint64_t off = 0, now = 0;
        if (cpu->tsc_direct) off = cpu->tsc - warm_host_rdtsc();
        else {
            if (warm_tsc_offset(fd, KVM_GET_DEVICE_ATTR, &off) != 0 ||
                warm_msr1(fd, KVM_GET_MSRS, WARM_MSR_TSC, &now) != 0)
                return -1;
            off += cpu->tsc - now;
        }
        if (warm_tsc_offset(fd, KVM_SET_DEVICE_ATTR, &off) != 0) return -1;
    }
    if (ioctl(fd, KVM_SET_MSRS, &cpu->msrs) != (int)cpu->msrs.nmsrs ||
        warm_state_io(fd, (void *)cpu, 2, 5, 1, warm_fault_is(FAULT_DR0)) != 0 ||
        (!warm_fault_is(FAULT_XSAVE) && ioctl(fd, KVM_SET_XSAVE, cpu->xsave) != 0))
        return -1;
    return ioctl(fd, KVM_SET_MP_STATE, &cpu->mp);
}

/* Dirty DR0, clock offset, TSC_AUX and XMM0 (via legacy FPU ABI) even for the integer-only guest. */
static int warm_cpu_dirty_witness(const Vm *vm, const WarmCpu *cpu) {
    int fd = vm->vcpu_fd;
    struct kvm_fpu fpu = {0};
    struct kvm_debugregs dbg = {0};
    uint64_t offset;
    if (ioctl(fd, KVM_GET_FPU, &fpu) != 0 || ioctl(fd, KVM_GET_DEBUGREGS, &dbg) != 0 ||
        warm_tsc_offset(fd, KVM_GET_DEVICE_ATTR, &offset) != 0)
        return -1;
    fpu.xmm[0][0] = cpu->clean_xmm0 ^ 0x5a;
    dbg.db[0] = cpu->debug.db[0] ^ UINT64_C(0x34560); /* DR7 stays unchanged. */
    offset += UINT64_C(2000) * cpu->tsc_khz;          /* Inject a two-second clock difference. */
    if (ioctl(fd, KVM_SET_FPU, &fpu) != 0 || ioctl(fd, KVM_SET_DEBUGREGS, &dbg) != 0 ||
        warm_tsc_offset(fd, KVM_SET_DEVICE_ATTR, &offset) != 0)
        return -1;
    for (uint32_t i = 0; i < cpu->msrs.nmsrs; ++i) {
        if (cpu->msrs.entries[i].index != WARM_MSR_TSC_AUX) continue;
        uint64_t v = cpu->msrs.entries[i].data ^ UINT64_C(0x34560);
        return warm_msr1(fd, KVM_SET_MSRS, WARM_MSR_TSC_AUX, &v);
    }
    return -1; /* This MSR is mandatory for warm replay. */
}

static int warm_cpu_verify(const Vm *vm, const WarmCpu *cpu, uint64_t tsc_start_ns) {
    uint64_t tsc = 0;
    if (warm_msr1(vm->vcpu_fd, KVM_GET_MSRS, WARM_MSR_TSC, &tsc) != 0) return -1;
    uint64_t elapsed_us = (monotonic_ns() - tsc_start_ns) / 1000u;
    /* Permit time spent in ioctls or preempted; reserve 100 us for clock-rate skew.
     * Unsigned subtraction rejects an observed clock behind the checkpoint too. */
    if (elapsed_us > UINT64_C(1000000) || tsc - cpu->tsc > (elapsed_us + 100u) * cpu->tsc_khz / 1000u)
        return -1;
    WarmMsrs now = cpu->msrs;
    for (uint32_t i = 0; i < now.nmsrs; ++i) now.entries[i].data = ~cpu->msrs.entries[i].data;
    if (ioctl(vm->vcpu_fd, KVM_GET_MSRS, &now) != (int)now.nmsrs) return -1;
    for (uint32_t i = 0; i < now.nmsrs; ++i)
        if (now.entries[i].data != cpu->msrs.entries[i].data) return -1;
    for (int i = 0; i < 7; ++i) {
        unsigned long req = i < 6 ? warm_state_tbl[i].get : cpu->xsave_get;
        const void *ref = i < 6 ? (const uint8_t *)cpu + warm_state_tbl[i].off : (const void *)cpu->xsave;
        size_t sz = i < 6 ? warm_state_tbl[i].sz : cpu->xsave_size;
        void *tmp = calloc(1u, sz);
        int ok = tmp && ioctl(vm->vcpu_fd, req, tmp) == 0 && memcmp(tmp, ref, sz) == 0;
        free(tmp);
        if (!ok) return -1;
    }
    return 0;
}

#endif /* ALIEN_OS_KVM_BOOT_WARM_CPU_H */
