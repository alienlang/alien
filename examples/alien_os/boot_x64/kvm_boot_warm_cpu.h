/* Architectural vCPU capture/replay header backed by boot-warm-vmm.bin (boot_warm_leaves.aln +
 * boot_warm_emit.aln). Full warm replay for kvm_boot lives in kvm_boot_warm_cpu.aln. */
#ifndef ALIEN_OS_KVM_BOOT_WARM_CPU_H
#define ALIEN_OS_KVM_BOOT_WARM_CPU_H

#define WARM_MAX_MSRS 1024u
#define WARM_REQUIRED_MSRS 13u

typedef struct {
  uint32_t nmsrs, pad;
  struct kvm_msr_entry entries[WARM_MAX_MSRS];
} WarmMsrs;
_Static_assert(offsetof(WarmMsrs, entries) == offsetof(struct kvm_msrs, entries) &&
                   sizeof(WarmMsrs) == 16392u && sizeof(struct kvm_msr_entry) == 16u,
               "KVM MSR ABI");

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

_Static_assert(sizeof(WarmCpu) == 17488u && offsetof(WarmCpu, regs) == 0u &&
                   offsetof(WarmCpu, sregs) == 144u && offsetof(WarmCpu, events) == 456u &&
                   offsetof(WarmCpu, debug) == 520u && offsetof(WarmCpu, xcrs) == 648u &&
                   offsetof(WarmCpu, mp) == 1040u && offsetof(WarmCpu, xsave) == 1048u &&
                   offsetof(WarmCpu, xsave_size) == 1056u &&
                   offsetof(WarmCpu, xsave_get) == 1064u &&
                   offsetof(WarmCpu, clean_xmm0) == 1072u &&
                   offsetof(WarmCpu, tsc_direct) == 1073u && offsetof(WarmCpu, tsc) == 1080u &&
                   offsetof(WarmCpu, tsc_khz) == 1088u && offsetof(WarmCpu, msrs) == 1096u &&
                   sizeof(struct kvm_device_attr) == 24u &&
                   offsetof(struct kvm_device_attr, addr) == 16u &&
                   sizeof(struct kvm_msr_list) == 4u && sizeof(struct kvm_fpu) == 416u &&
                   offsetof(struct kvm_fpu, xmm) == 152u && KVM_MAX_XCRS == 16u,
               "WarmCpu/KVM ABI layout must match boot_warm_leaves.aln and boot_warm_emit.aln");

static int warm_msr_discover(const Vm *probe, WarmMsrs *plan) {
  return ((int (*)(int, int, WarmMsrs *))boot_warm_fn(4u))(probe->kvm_fd, probe->vcpu_fd, plan);
}
static int warm_cpu_valid(const WarmCpu *cpu) {
  return ((int (*)(const WarmCpu *))boot_warm_fn(5u))(cpu);
}
static int warm_cpu_capture(const Vm *vm, WarmCpu *cpu, const WarmMsrs *plan, int allow_dir) {
  return ((int (*)(int, int, int, WarmCpu *, const WarmMsrs *, int,
                   void *(*)(size_t, size_t)))boot_warm_fn(6u))(vm->kvm_fd, vm->vm_fd, vm->vcpu_fd,
                                                                cpu, plan, allow_dir, calloc);
}
static int warm_cpu_restore(const Vm *vm, const WarmCpu *cpu, uint64_t *tsc_ns) {
  unsigned fm = (warm_fault_is(FAULT_TSC) ? 1u : 0u) | (warm_fault_is(FAULT_DR0) ? 2u : 0u) |
                (warm_fault_is(FAULT_XSAVE) ? 4u : 0u);
  return ((int (*)(int, const WarmCpu *, uint64_t *, unsigned))boot_warm_fn(7u))(vm->vcpu_fd, cpu,
                                                                                 tsc_ns, fm);
}
static int warm_cpu_dirty_witness(const Vm *vm, const WarmCpu *cpu) {
  return ((int (*)(int, const WarmCpu *))boot_warm_fn(8u))(vm->vcpu_fd, cpu);
}
static int warm_cpu_verify(const Vm *vm, const WarmCpu *cpu, uint64_t tsc_ns) {
  return ((int (*)(int, const WarmCpu *, uint64_t))boot_warm_fn(9u))(vm->vcpu_fd, cpu, tsc_ns);
}

#endif /* ALIEN_OS_KVM_BOOT_WARM_CPU_H */
