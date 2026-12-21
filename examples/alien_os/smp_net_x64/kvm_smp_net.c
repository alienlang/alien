/* Minimal /dev/kvm VMM C boundary shim for AlienOS SMP + VirtIO-Net (x86-64).
 *
 * Host CLI, pre-KVM ELF64/PVH notes and non-anchored PT_LOAD checks, /dev/kvm VM/vCPU/CPUID/
 * BSP-regs setup, PVH start_info writer, COM1 I/O, vCPU KVM_RUN loop, VirtIO-Net RX/poll
 * device threads, watchdog thread, 405-check wire client, and verdict reporting live in
 * Pure Alien (kvm_smp_net_*.aln, compiled --lib with per-thread TC). Thread-safe COM1/CPUID/
 * regs/digest/control/VirtIO-MMIO leaves run in dual-arch --strict-unpriv Typed Alien-S
 * (kvm_vmm_leaves.aln + vmm_vnet_leaves.aln). This file retains only the formal-anchored
 * ELF/IO/VirtIO checks, pthread trampoline, thin variadic ioctl/open/atomic shims, and ABI locks. */
#define _GNU_SOURCE
#include <elf.h>
#include <errno.h>
#include <fcntl.h>
#include <linux/kvm.h>
#include <poll.h>
#include <pthread.h>
#include <sched.h>
#include <signal.h>
#include <stdatomic.h>
#include <stddef.h>
#include <stdio.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>

#include "smp_net.h"
#include "vmm_vnet.h"

extern int alien_lib_init(void);
extern void alien_lib_thread_detach(void);
extern void alien_lib_shutdown(void);
extern int ksn_aln_main(int argc, char **argv);
extern void ksn_aln_vm_finish(int code, const char *why);
extern int ksn_aln_com1_io(int port, int out, uint8_t *data, uint32_t size, uint32_t count);
extern int ksn_aln_shutdown_io(const uint8_t *data);
extern void ksn_aln_thr_entry(int64_t tag);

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

typedef struct {
    uint64_t lo, hi, file_hi, pg_lo, pg_hi, off;
    uint32_t flags;
} ElfSpan;

typedef struct {
    uint64_t size, entry;
    int nspans;
    ElfSpan spans[ELF_MAX_PHDRS];
} ElfImage;

_Static_assert(sizeof(PvhStartInfo) == 56u && offsetof(PvhStartInfo, cmdline_paddr) == 24u &&
                   offsetof(PvhStartInfo, memmap_paddr) == 40u && offsetof(PvhStartInfo, memmap_entries) == 48u &&
                   sizeof(PvhMemmapEntry) == 24u && offsetof(PvhMemmapEntry, size) == 8u &&
                   offsetof(PvhMemmapEntry, type) == 16u && G_RAM_SIZE == 67108864ull &&
                   G_PVH_INFO == 24576ull && G_PVH_END == 28672ull && G_PVH_MEMMAP == 24640ull &&
                   G_PVH_CMDLINE == 24832ull && G_VNET_MMIO == 3489660928ull && MAX_CPUS == 4 &&
                   ELF_MAX_PHDRS == 64 && sizeof(Elf64_Ehdr) == 64u && sizeof(Elf64_Phdr) == 56u &&
                   PT_DYNAMIC == 2 && PT_INTERP == 3 && PT_NOTE == 4 && PT_TLS == 7 &&
                   PT_GNU_STACK == 1685382481u && sizeof(struct stat) == 144u &&
                   offsetof(struct stat, st_mode) == 24u && offsetof(struct stat, st_size) == 48u &&
                   S_IFMT == 61440u && S_IFREG == 32768u && S_IFCHR == 8192u &&
                   (O_RDONLY | O_CLOEXEC | O_NONBLOCK) == 526336 &&
                   (O_RDWR | O_CLOEXEC | O_NONBLOCK | O_NOCTTY) == 526594 &&
                   (PROT_READ | PROT_WRITE) == 3 && (MAP_PRIVATE | MAP_ANONYMOUS | MAP_NORESERVE) == 16418 &&
                   MAP_SHARED == 1 && sizeof(struct pollfd) == 8u && offsetof(struct pollfd, events) == 4u &&
                   POLLIN == 1 && POLLOUT == 4 && CLOCK_MONOTONIC == 1 && sizeof(struct timespec) == 16u &&
                   offsetof(struct timespec, tv_nsec) == 8u && EINTR == 4 && E2BIG == 7 && EAGAIN == 11 &&
                   AF_UNIX == 1 && (SOCK_DGRAM | SOCK_CLOEXEC) == 524290 && SOL_SOCKET == 1 &&
                   SO_SNDBUF == 7 && SO_RCVBUF == 8 && MSG_DONTWAIT == 64 && sizeof(cpu_set_t) == 128u &&
                   sizeof(pthread_t) == 8u && SIG_BLOCK == 0 && SIG_UNBLOCK == 1 && SIG_SETMASK == 2 &&
                   SIGUSR1 == 10 && SIGPIPE == 13,
               "Linux x86-64 UAPI/PVH layout must match kvm_smp_net_{main,kvm,vmm,threads,wire}.aln");
_Static_assert(sizeof(struct kvm_userspace_memory_region) == 32u && sizeof(struct kvm_run) == 2352u &&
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
                   KVM_SET_CPUID2 == 1074310800u && KVM_GET_REGS == 2156965505u && KVM_GET_SREGS == 2167975555u &&
                   KVM_SET_SREGS == 1094233732u && KVM_SET_REGS == 1083223682u &&
                   KVM_SET_SIGNAL_MASK == 1074048651u && sizeof(sigset_t) == 128u &&
                   offsetof(struct kvm_signal_mask, sigset) == 4u && offsetof(struct kvm_cpuid2, nent) == 0u &&
                   offsetof(struct kvm_cpuid2, entries) == 8u && sizeof(struct kvm_cpuid_entry2) == 40u &&
                   offsetof(struct kvm_cpuid_entry2, function) == 0u &&
                   offsetof(struct kvm_cpuid_entry2, index) == 4u &&
                   offsetof(struct kvm_cpuid_entry2, ebx) == 16u &&
                   offsetof(struct kvm_cpuid_entry2, ecx) == 20u &&
                   offsetof(struct kvm_cpuid_entry2, edx) == 24u && sizeof(struct kvm_segment) == 24u &&
                   offsetof(struct kvm_segment, limit) == 8u && offsetof(struct kvm_segment, selector) == 12u &&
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
_Static_assert(sizeof(Opts) == 32u && offsetof(Opts, dev_cpu) == 16u && offsetof(Opts, wire_cpu) == 20u &&
                   offsetof(Opts, poll_mode) == 24u && offsetof(Opts, timeout) == 28u &&
                   sizeof(((Com1 *)0)->st) == 128u && sizeof(((Com1 *)0)->line) == 513u &&
                   offsetof(Com1, inbuf) == offsetof(Com1, line) + 513u &&
                   offsetof(Vm, ncpu) == 0u && offsetof(Vm, sig_fallback_mask) == 4u &&
                   offsetof(Vm, vcpu) == 8u && offsetof(Vm, run) == 24u &&
                   offsetof(Vm, run_size) == 56u && offsetof(Vm, ram) == 64u &&
                   sizeof(ElfSpan) == 56u && offsetof(ElfSpan, lo) == 0u &&
                   offsetof(ElfSpan, file_hi) == 16u && offsetof(ElfSpan, off) == 40u &&
                   offsetof(ElfSpan, flags) == 48u && sizeof(((Vnet *)0)->broken) == 4u &&
                   offsetof(Vnet, rx_frames) == offsetof(Vnet, tx_frames) + 8u &&
                   offsetof(Vnet, rx_drops) == offsetof(Vnet, tx_frames) + 16u &&
                   offsetof(Vnet, notifies) == offsetof(Vnet, tx_frames) + 24u &&
                   offsetof(struct kvm_run, immediate_exit) == 1u &&
                   offsetof(struct kvm_run, exit_reason) == 8u &&
                   offsetof(struct kvm_run, mmio.phys_addr) == 32u &&
                   offsetof(struct kvm_run, mmio.len) == 48u &&
                   offsetof(struct kvm_run, mmio.is_write) == 52u &&
                   KVM_EXIT_IO == 2 && KVM_EXIT_MMIO == 6 && KVM_EXIT_SHUTDOWN == 8 && KVM_EXIT_INTR == 10,
               "Vm/Opts/Com1/ElfSpan/Vnet/kvm_run ABI must match kvm_smp_net_*.aln and kvm_vmm_leaves.aln");

static Vm vm;
static Com1 com1 = {.lock = PTHREAD_MUTEX_INITIALIZER};
static Vnet vnet;
static Opts opt;
static ElfImage kimg;
static void on_kick(int sig) { (void)sig; }
static inline void vm_finish(int code, const char *why) { ksn_aln_vm_finish(code, why); }

/* Formal-anchored PT_LOAD permission, RAM/DMA/domain-pool bounds, and 4 KiB page W^X validator. */
static const char *elf_check_load(const Elf64_Phdr *ph, const ElfSpan *spans, int nspans, ElfSpan *s) {
    memset(s, 0, sizeof *s);
    if (!ph->p_memsz) return NULL;
    if (!(ph->p_flags & PF_R)) return "PT_LOAD without PF_R";
    uint64_t a = ph->p_paddr;
    if (a >= G_RAM_SIZE || ph->p_memsz > G_RAM_SIZE - a) return "PT_LOAD out of guest RAM";
    uint64_t end = a + ph->p_memsz;
    if (a < G_NET + NET_LEN && end > G_NET) return "PT_LOAD overlaps the virtio-net DMA region";
    if (end > G_DOM_POOL) return "PT_LOAD beyond the kernel image window (domain pool)";
    s->lo = a;
    s->hi = end;
    s->file_hi = a + ph->p_filesz;
    s->pg_lo = a & ~0xfffull;
    s->pg_hi = (end + 0xfffull) & ~0xfffull;
    s->off = ph->p_offset;
    s->flags = ph->p_flags;
    for (int j = 0; j < nspans; ++j) {
        if (s->pg_lo < spans[j].pg_hi && spans[j].pg_lo < s->pg_hi && ((s->flags ^ spans[j].flags) & (PF_W | PF_X)))
            return "PT_LOAD segments with different W/X permissions share a 4 KiB page";
    }
    return NULL;
}

const char *ksn_elf_validate_loads(const uint8_t *img, uint64_t size, uint64_t entry) {
    ElfImage *k = &kimg;
    k->size = size;
    k->entry = entry;
    k->nspans = 0;
    Elf64_Ehdr eh;
    memcpy(&eh, img, sizeof eh);
    for (int i = 0; i < eh.e_phnum; ++i) {
        Elf64_Phdr ph;
        memcpy(&ph, img + eh.e_phoff + (uint64_t)i * sizeof ph, sizeof ph);
        if (ph.p_offset > k->size || ph.p_filesz > k->size - ph.p_offset) return "phdr file span out of bounds";
        if (ph.p_type != PT_LOAD) continue;
        ElfSpan s;
        const char *bad = elf_check_load(&ph, k->spans, k->nspans, &s);
        if (bad) return bad;
        if (s.hi > s.lo) k->spans[k->nspans++] = s;
    }
    return NULL;
}

/* Formal-anchored KVM_EXIT_IO metadata, bounds, shutdown port, COM1 width, and deny-by-default policy. */
int handle_io(int i) {
    struct kvm_run *run = vm.run[i];
    uint32_t size = run->io.size, count = run->io.count;
    if ((run->io.direction != KVM_EXIT_IO_IN && run->io.direction != KVM_EXIT_IO_OUT) ||
        (size != 1 && size != 2 && size != 4) || count == 0) {
        vm_finish(1, "invalid KVM_EXIT_IO metadata");
        return -1;
    }
    uint64_t total = (uint64_t)size * count;
    if (run->io.data_offset < sizeof *run || run->io.data_offset > vm.run_size ||
        total > vm.run_size - run->io.data_offset) {
        vm_finish(1, "KVM_EXIT_IO data out of kvm_run bounds");
        return -1;
    }
    uint8_t *data = (uint8_t *)run + run->io.data_offset;
    uint16_t port = run->io.port;
    int out = run->io.direction == KVM_EXIT_IO_OUT;
    if (port == G_SHUTDOWN_PORT) {
        if (!out || size != 2 || count != 1) {
            vm_finish(1, "invalid shutdown port access (want one 16-bit OUT)");
            return -1;
        }
        return ksn_aln_shutdown_io(data);
    }
    if (port >= 0x3f8 && port <= 0x3ff) {
        if (size != 1) {
            vm_finish(1, "COM1 access wider than one byte");
            return -1;
        }
        return ksn_aln_com1_io(port, out, data, size, count);
    }
    fprintf(stderr, "kvm_smp_net: vcpu %d %s of unmodeled I/O port %#x (size %u, count %u)\n", i,
            out ? "write" : "read", port, size, count);
    vm_finish(1, "access to an unmodeled I/O port");
    return -1;
}

/* ---- Formal-anchored VirtIO-Net locked operations and atomic/pthread boundary shims ---- */
int ksn_vnet_mmio(int i) {
    struct kvm_run *run = vm.run[i];
    return vnet_mmio(&vnet, run->mmio.phys_addr - G_VNET_MMIO, run->mmio.is_write, run->mmio.data, run->mmio.len);
}
void ksn_vnet_tx_locked(void) {
    pthread_mutex_lock(&vnet.lock);
    vnet_tx_drain(&vnet);
    pthread_mutex_unlock(&vnet.lock);
}
int ksn_vnet_rx_locked(const uint8_t *f, size_t n) {
    pthread_mutex_lock(&vnet.lock);
    int rrc = vnet_rx_deliver(&vnet, f, (size_t)n);
    pthread_mutex_unlock(&vnet.lock);
    return rrc;
}
int ksn_vnet_poll_step(const uint8_t *f, size_t n, int have) {
    pthread_mutex_lock(&vnet.lock);
    int did = 0, consumed = 0;
    if (have) {
        int rrc = vnet_rx_deliver(&vnet, f, (size_t)n);
        if (rrc != 0) {
            consumed = 1;
            if (rrc > 0) did = 1;
        }
    }
    if (vnet_tx_drain(&vnet) > 0) did = 1;
    pthread_mutex_unlock(&vnet.lock);
    return did | (consumed << 1);
}
void ksn_set_imex(int i) {
    if (i >= 0 && i < MAX_CPUS && vm.run[i]) __atomic_store_n(&vm.run[i]->immediate_exit, 1, __ATOMIC_RELEASE);
}
int ksn_vnet_flag(int which) {
    return atomic_load_explicit(which ? &vnet.tx_pending : &vnet.broken, memory_order_acquire);
}
void ksn_pause(void) { __builtin_ia32_pause(); }

static void *ksn_thr_entry(void *a) {
    ksn_aln_thr_entry((int64_t)(intptr_t)a);
    alien_lib_thread_detach();
    return NULL;
}

/* ---- Minimal C-ABI boundary shims called from Pure-Alien kvm_smp_net_*.aln ---- */
void ksn_get_ptrs(uint64_t *out) {
    const uint64_t t[15] = {(uint64_t)(uintptr_t)&vm,         (uint64_t)(uintptr_t)&opt,
                            (uint64_t)(uintptr_t)com1.st,     (uint64_t)(uintptr_t)&com1.script,
                            (uint64_t)(uintptr_t)kimg.spans,  (uint64_t)kimg.nspans,
                            (uint64_t)(uintptr_t)&com1.lock,  (uint64_t)(uintptr_t)com1.line,
                            (uint64_t)(uintptr_t)&vm.start,   (uint64_t)(uintptr_t)vm.thread,
                            (uint64_t)(uintptr_t)vm.why,      (uint64_t)(uintptr_t)&vnet.broken,
                            (uint64_t)(uintptr_t)&vnet.tx_frames, (uint64_t)(uintptr_t)vnet.err,
                            (uint64_t)(uintptr_t)ksn_thr_entry};
    memcpy(out, t, sizeof t);
}
int ksn_open2(const char *path, int flags) { return open(path, flags); }
long ksn_ioctl_u64(int fd, unsigned long req, unsigned long arg) { return ioctl(fd, req, arg); }
long ksn_ioctl_ptr(int fd, unsigned long req, void *arg) { return ioctl(fd, req, arg); }
int ksn_init_signals(void) {
    struct sigaction sa = {.sa_handler = on_kick};
    return sigaction(SIGUSR1, &sa, NULL) == 0 ? 0 : 1;
}
void ksn_init_vnet(const int *sv) {
    _Static_assert(G_NET + NET_LEN <= G_RAM_SIZE, "net DMA aperture must fit guest RAM");
    _Static_assert(NET_DMA_OFF == NET_RXD && NET_DMA_OFF % 4096 == 0, "the DMA aperture starts at the first ring");
    vnet_init_net_region(&vnet, vm.ram + G_NET, G_NET, sv[0], opt.poll_mode);
}

int main(int argc, char **argv) {
    if (alien_lib_init() != 0) return 1;
    int rc = ksn_aln_main(argc, argv);
    alien_lib_shutdown();
    return rc;
}
