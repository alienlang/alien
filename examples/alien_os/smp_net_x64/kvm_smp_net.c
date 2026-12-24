/* Linux header, pthread and socket ABI adapters for the Typed Alien-S VMM. */
#define _GNU_SOURCE
#include <elf.h>
#include <errno.h>
#include <fcntl.h>
#include <linux/kvm.h>
#include <poll.h>
#include <pthread.h>
#include <sched.h>
#include <signal.h>
#include <stddef.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <time.h>

#include "ksn_policy.h"
#include "smp_net.h"
#include "vmm_vnet.h"

#define ELF_MAX_PHDRS 64

typedef struct {
  uint32_t magic, version, flags, nr_modules;
  uint64_t modlist_paddr, cmdline_paddr, rsdp_paddr, memmap_paddr;
  uint32_t memmap_entries, reserved;
} PvhStartInfo;

typedef struct {
  uint64_t addr, size;
  uint32_t type, reserved;
} PvhMemmapEntry;

typedef struct {
  struct kvm_regs r;
  struct kvm_sregs s;
} VcpuRegs;

typedef struct {
  int pin[MAX_CPUS], dev_cpu, wire_cpu, poll_mode, timeout;
} Opts;

typedef struct {
  pthread_mutex_t lock;
  char *script;
  /* [0..7]=COM1 state, [8]=ready_signals, [9]=quit, [10]=stop, [11]=stop_ready, [12]=exit_code */
  _Alignas(64) uint64_t st[16];
  char line[513], inbuf[256];
} Com1;

typedef struct {
  int ncpu, sig_fallback_mask, vcpu[MAX_CPUS];
  struct kvm_run *run[MAX_CPUS];
  size_t run_size;
  uint8_t *ram;
  pthread_t thread[MAX_CPUS];
  pthread_barrier_t start;
  char why[256];
} Vm;

typedef loadspan ElfSpan;

typedef struct {
  uint64_t size, entry;
  int nspans;
  ElfSpan spans[ELF_MAX_PHDRS];
} ElfImage;

_Static_assert(
    sizeof(PvhStartInfo) == 56u && offsetof(PvhStartInfo, cmdline_paddr) == 24u &&
        offsetof(PvhStartInfo, memmap_paddr) == 40u &&
        offsetof(PvhStartInfo, memmap_entries) == 48u && sizeof(PvhMemmapEntry) == 24u &&
        offsetof(PvhMemmapEntry, size) == 8u && offsetof(PvhMemmapEntry, type) == 16u &&
        G_RAM_SIZE == 67108864ull && G_PVH_INFO == 24576ull && G_PVH_END == 28672ull &&
        G_PVH_MEMMAP == 24640ull && G_PVH_CMDLINE == 24832ull && G_VNET_MMIO == 3489660928ull &&
        MAX_CPUS == 4 && ELF_MAX_PHDRS == 64 && sizeof(Elf64_Ehdr) == 64u &&
        sizeof(Elf64_Phdr) == 56u && PT_DYNAMIC == 2 && PT_INTERP == 3 && PT_NOTE == 4 &&
        PT_TLS == 7 && PT_GNU_STACK == 1685382481u && sizeof(struct stat) == 144u &&
        offsetof(struct stat, st_mode) == 24u && offsetof(struct stat, st_size) == 48u &&
        S_IFMT == 61440u && S_IFREG == 32768u && S_IFCHR == 8192u &&
        (O_RDONLY | O_CLOEXEC | O_NONBLOCK) == 526336 &&
        (O_RDWR | O_CLOEXEC | O_NONBLOCK | O_NOCTTY) == 526594 && (PROT_READ | PROT_WRITE) == 3 &&
        (MAP_PRIVATE | MAP_ANONYMOUS | MAP_NORESERVE) == 16418 && MAP_SHARED == 1 &&
        sizeof(struct pollfd) == 8u && offsetof(struct pollfd, events) == 4u && POLLIN == 1 &&
        POLLOUT == 4 && CLOCK_MONOTONIC == 1 && sizeof(struct timespec) == 16u &&
        offsetof(struct timespec, tv_nsec) == 8u && EINTR == 4 && E2BIG == 7 && EAGAIN == 11 &&
        AF_UNIX == 1 && (SOCK_DGRAM | SOCK_CLOEXEC) == 524290 && SOL_SOCKET == 1 &&
        SO_SNDBUF == 7 && SO_RCVBUF == 8 && MSG_DONTWAIT == 64 && sizeof(cpu_set_t) == 128u &&
        sizeof(pthread_t) == 8u && SIG_BLOCK == 0 && SIG_UNBLOCK == 1 && SIG_SETMASK == 2 &&
        SIGUSR1 == 10 && SIGPIPE == 13,
    "Linux x86-64 UAPI/PVH layout must match kvm_smp_net_{main,kvm,vmm,threads,wire}.aln");
_Static_assert(
    sizeof(struct kvm_userspace_memory_region) == 32u && sizeof(struct kvm_run) == 2352u &&
        offsetof(struct kvm_userspace_memory_region, slot) == 0u &&
        offsetof(struct kvm_userspace_memory_region, flags) == 4u &&
        offsetof(struct kvm_userspace_memory_region, guest_phys_addr) == 8u &&
        offsetof(struct kvm_userspace_memory_region, memory_size) == 16u &&
        offsetof(struct kvm_userspace_memory_region, userspace_addr) == 24u &&
        KVM_API_VERSION == 12 && KVM_GET_API_VERSION == 44544u && KVM_CREATE_VM == 44545u &&
        KVM_CHECK_EXTENSION == 44547u && KVM_GET_VCPU_MMAP_SIZE == 44548u &&
        KVM_CREATE_VCPU == 44609u && KVM_SET_TSS_ADDR == 44615u && KVM_CREATE_IRQCHIP == 44640u &&
        KVM_RUN == 44672u && KVM_GET_TSC_KHZ == 44707u && KVM_CAP_IRQCHIP == 0 &&
        KVM_SET_USER_MEMORY_REGION == 1075883590u && KVM_GET_SUPPORTED_CPUID == 3221794309u &&
        KVM_SET_CPUID2 == 1074310800u && KVM_GET_REGS == 2156965505u &&
        KVM_GET_SREGS == 2167975555u && KVM_SET_SREGS == 1094233732u &&
        KVM_SET_REGS == 1083223682u && KVM_SET_SIGNAL_MASK == 1074048651u &&
        sizeof(sigset_t) == 128u && offsetof(struct kvm_signal_mask, sigset) == 4u &&
        offsetof(struct kvm_cpuid2, nent) == 0u && offsetof(struct kvm_cpuid2, entries) == 8u &&
        sizeof(struct kvm_cpuid_entry2) == 40u &&
        offsetof(struct kvm_cpuid_entry2, function) == 0u &&
        offsetof(struct kvm_cpuid_entry2, index) == 4u &&
        offsetof(struct kvm_cpuid_entry2, ebx) == 16u &&
        offsetof(struct kvm_cpuid_entry2, ecx) == 20u &&
        offsetof(struct kvm_cpuid_entry2, edx) == 24u && sizeof(struct kvm_segment) == 24u &&
        offsetof(struct kvm_segment, limit) == 8u &&
        offsetof(struct kvm_segment, selector) == 12u &&
        offsetof(struct kvm_segment, type) == 14u && offsetof(struct kvm_segment, present) == 15u &&
        offsetof(struct kvm_segment, db) == 17u && offsetof(struct kvm_segment, s) == 18u &&
        offsetof(struct kvm_segment, g) == 20u && sizeof(struct kvm_sregs) == 312u &&
        offsetof(struct kvm_sregs, cs) == 0u && offsetof(struct kvm_sregs, ds) == 24u &&
        offsetof(struct kvm_sregs, ss) == 120u && offsetof(struct kvm_sregs, tr) == 144u &&
        offsetof(struct kvm_sregs, cr0) == 224u && offsetof(struct kvm_sregs, cr3) == 240u &&
        offsetof(struct kvm_sregs, cr4) == 248u && offsetof(struct kvm_sregs, efer) == 264u &&
        sizeof(struct kvm_regs) == 144u && offsetof(struct kvm_regs, rbx) == 8u &&
        offsetof(struct kvm_regs, rsp) == 48u && offsetof(struct kvm_regs, rip) == 128u &&
        offsetof(struct kvm_regs, rflags) == 136u && sizeof(VcpuRegs) == 456u &&
        offsetof(VcpuRegs, r.rsp) == 48u && offsetof(VcpuRegs, r.rip) == 128u &&
        offsetof(VcpuRegs, s.cr0) == 368u && offsetof(VcpuRegs, s.cr3) == 384u &&
        offsetof(VcpuRegs, s.efer) == 408u && EPERM == 1 && ENOENT == 2 && ENXIO == 6 &&
        ENOMEM == 12 && EACCES == 13 && ENODEV == 19 && ENOTDIR == 20 && EISDIR == 21 &&
        EINVAL == 22 && ENOTTY == 25,
    "KVM ioctl/struct ABI must match kvm_smp_net_{kvm,threads}.aln and kvm_vmm_leaves.aln");
_Static_assert(
    sizeof(Opts) == 32u && offsetof(Opts, dev_cpu) == 16u && offsetof(Opts, wire_cpu) == 20u &&
        offsetof(Opts, poll_mode) == 24u && offsetof(Opts, timeout) == 28u &&
        offsetof(Com1, script) == 40u && offsetof(Com1, st) == 64u &&
        sizeof(((Com1 *)0)->st) == 128u && offsetof(Com1, line) == 192u &&
        sizeof(((Com1 *)0)->line) == 513u && offsetof(Com1, inbuf) == offsetof(Com1, line) + 513u &&
        offsetof(Vm, ncpu) == 0u && offsetof(Vm, sig_fallback_mask) == 4u &&
        offsetof(Vm, vcpu) == 8u && offsetof(Vm, run) == 24u && offsetof(Vm, run_size) == 56u &&
        offsetof(Vm, ram) == 64u && offsetof(Vm, thread) == 72u && offsetof(Vm, start) == 104u &&
        offsetof(Vm, why) == 136u && offsetof(ElfImage, nspans) == 16u &&
        offsetof(ElfImage, spans) == 24u && sizeof(ElfSpan) == 56u && offsetof(ElfSpan, lo) == 0u &&
        offsetof(ElfSpan, file_hi) == 16u && offsetof(ElfSpan, off) == 40u &&
        offsetof(ElfSpan, flags) == 48u && sizeof(((Vnet *)0)->broken) == 4u &&
        offsetof(Vnet, err) == 204u && sizeof(struct sigaction) == 152u &&
        offsetof(struct sigaction, sa_handler) == 0u &&
        offsetof(Vnet, rx_frames) == offsetof(Vnet, tx_frames) + 8u &&
        offsetof(Vnet, rx_drops) == offsetof(Vnet, tx_frames) + 16u &&
        offsetof(Vnet, notifies) == offsetof(Vnet, tx_frames) + 24u &&
        offsetof(struct kvm_run, immediate_exit) == 1u &&
        offsetof(struct kvm_run, exit_reason) == 8u &&
        offsetof(struct kvm_run, mmio.phys_addr) == 32u &&
        offsetof(struct kvm_run, mmio.data) == 40u && offsetof(struct kvm_run, mmio.len) == 48u &&
        offsetof(struct kvm_run, mmio.is_write) == 52u && KVM_EXIT_IO == 2 && KVM_EXIT_MMIO == 6 &&
        KVM_EXIT_SHUTDOWN == 8 && KVM_EXIT_INTR == 10,
    "Vm/Opts/Com1/ElfSpan/Vnet/kvm_run ABI must match kvm_smp_net_*.aln and smp_host_emit.aln");

_Static_assert(sizeof(Vm) == 392 && sizeof(Com1) == 1024 && sizeof(ElfImage) == 3608 &&
                   offsetof(struct kvm_run, io.direction) == 32 &&
                   offsetof(struct kvm_run, io.size) == 33 && offsetof(struct kvm_run, io.port) == 34 &&
                   offsetof(struct kvm_run, io.count) == 36 &&
                   offsetof(struct kvm_run, io.data_offset) == 40 && KVM_EXIT_IO_IN == 0 &&
                   KVM_EXIT_IO_OUT == 1 && PT_LOAD == 1 && PF_R == 4 && (PF_W | PF_X) == 3,
               "VMM storage and input policy must match Linux x86-64");
_Static_assert(G_NET + NET_LEN <= G_RAM_SIZE, "net DMA aperture must fit guest RAM");
_Static_assert(NET_DMA_OFF == NET_RXD && NET_DMA_OFF % 4096 == 0,
               "the DMA aperture starts at the first ring");

extern int64_t vnet_aln_tx_next(Vnet *, size_t, uint8_t *, size_t, VnetTx *, size_t);
extern int64_t vnet_aln_rx(Vnet *, size_t, uint8_t *, size_t, const uint8_t *, size_t);
extern int64_t vnet_aln_write(Vnet *, size_t, uint8_t *, size_t, uint64_t, uint64_t);

#ifdef ALIEN_OS_VNET_EXPORT
static const uint8_t *vnet_b;
void vnet_abi_bind(const uint8_t *b) { vnet_b = b; }
#define vnet_ext_call                                                                              \
  ((int64_t (*)(Vnet *, uint64_t, uint64_t, uint64_t, uint64_t, uint64_t))(uintptr_t)(vnet_b + 24u))
#else
extern int64_t vnet_ext_call(Vnet *, uint64_t, uint64_t, uint64_t, uint64_t, uint64_t);
#endif

void vnet_init_dev(Vnet *v, uint8_t *dma, uint64_t dma_base, uint64_t dma_size, int fd,
                   int poll_mode) {
  pthread_mutex_init(&v->lock, NULL);
  vnet_ext_call(v, 5, (uintptr_t)dma, dma_base, dma_size,
                ((uint64_t)(uint32_t)poll_mode << 32) | (uint32_t)fd);
}

void vnet_init_net_region(Vnet *v, uint8_t *net, uint64_t net_gpa, int fd, int poll_mode) {
  vnet_init_dev(v, net + NET_DMA_OFF, net_gpa + NET_DMA_OFF, NET_LEN - NET_DMA_OFF, fd, poll_mode);
}

/* Alien-S cannot call the external send bridge. Resume only after it publishes completion. */
int vnet_tx_drain(Vnet *v) {
  VnetTx tx;
  tx.left = UINT16_MAX;
  for (int sent = 0;; ++sent) {
    int64_t n = vnet_aln_tx_next(v, sizeof *v, v->dma, v->dma_size, &tx, sizeof tx);
    if (n <= 0 || vnet_ext_call(v, 6, (uintptr_t)tx.data, n, tx.head, 0) != 0)
      return sent;
  }
}

int vnet_rx_deliver(Vnet *v, const uint8_t *frame, size_t n) {
  return (int)vnet_aln_rx(v, sizeof *v, v->dma, v->dma_size, frame, n);
}

int vnet_write_reg(Vnet *v, uint64_t off, uint32_t val) {
  int rc = (int)vnet_aln_write(v, sizeof *v, v->dma, v->dma_size, off, val);
  if (rc == 1) {
    vnet_tx_drain(v);
    return 0;
  }
  return rc;
}

#ifdef ALIEN_OS_VNET_EXPORT
_Static_assert(NET_RXD == 0x1000ULL && NET_RXA == 0x1400ULL && NET_RXU == 0x1800ULL &&
                   NET_TXD == 0x2000ULL && NET_TXA == 0x2400ULL && NET_TXU == 0x2800ULL &&
                   0x4000ULL >= NET_DMA_OFF && 0x8000ULL >= NET_DMA_OFF &&
                   NET_DMA_OFF == 0x1000ULL && NET_TXB == 0x23000ULL && NET_LEN == 0x43000ULL &&
                   G_NET == 0x1800000ULL,
               "unit-test rings use the guest's net-region layout");
extern uintptr_t vnet_aln_gpa(Vnet *, size_t, uint64_t, uint64_t);
uint8_t *vnet_gpa(Vnet *v, uint64_t a, uint64_t n) {
  return (uint8_t *)vnet_aln_gpa(v, sizeof *v, a, n);
}
int vnet_abi_tx_drain(Vnet *v) { return vnet_tx_drain(v); }
uint32_t vnet_abi_rd(Vnet *v, uint64_t off) { return (uint32_t)vnet_ext_call(v, 2, off, 0, 0, 0); }
#endif

/* Snapshot the anonymous Linux UAPI record once for both policy and dispatch. */
int64_t handle_io(const struct kvm_run *run, int64_t extent, void *snapshot) {
  _Static_assert(sizeof(run->io) == 16, "vCPU I/O snapshot size");
  const __typeof__(run->io) io = run->io;
  __builtin_memcpy(snapshot, &io, sizeof io);
  return ksn_io_policy(io.direction, io.size, io.port, io.count, io.data_offset, extent);
}
