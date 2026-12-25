/* C reference for the WarmCpu ABI in boot_warm_leaves.aln. No launcher includes it:
 * see kvm_boot_warm_cpu.aln (kvm_boot) and warm_kvm_cpu.aln (warm_kvm_bench). */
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

int bw_msr_discover(int, int, WarmMsrs *);
int bw_cpu_valid(const WarmCpu *);
int bw_cpu_capture(int, int, int, WarmCpu *, const WarmMsrs *, int, void *(*)(size_t, size_t));
int bw_cpu_restore(int, const WarmCpu *, uint64_t *, unsigned);
int bw_cpu_dirty_witness(int, const WarmCpu *);
int bw_cpu_verify(int, const WarmCpu *, uint64_t);
#define warm_cpu_valid bw_cpu_valid
static int warm_msr_discover(const Vm *probe, WarmMsrs *plan) {
  return bw_msr_discover(probe->kvm_fd, probe->vcpu_fd, plan);
}
static int warm_cpu_capture(const Vm *vm, WarmCpu *cpu, const WarmMsrs *plan, int allow_dir) {
  return bw_cpu_capture(vm->kvm_fd, vm->vm_fd, vm->vcpu_fd, cpu, plan, allow_dir, calloc);
}
static int warm_cpu_restore(const Vm *vm, const WarmCpu *cpu, uint64_t *tsc_ns) {
  unsigned fm = (warm_fault_is(FAULT_TSC) ? 1u : 0u) | (warm_fault_is(FAULT_DR0) ? 2u : 0u) |
                (warm_fault_is(FAULT_XSAVE) ? 4u : 0u);
  return bw_cpu_restore(vm->vcpu_fd, cpu, tsc_ns, fm);
}
static int warm_cpu_dirty_witness(const Vm *vm, const WarmCpu *cpu) {
  return bw_cpu_dirty_witness(vm->vcpu_fd, cpu);
}
static int warm_cpu_verify(const Vm *vm, const WarmCpu *cpu, uint64_t tsc_ns) {
  return bw_cpu_verify(vm->vcpu_fd, cpu, tsc_ns);
}

#endif /* ALIEN_OS_KVM_BOOT_WARM_CPU_H */
