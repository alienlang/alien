/* Minimal /dev/kvm VMM C boundary shim for AlienOS SMP + VirtIO-Net (x86-64).
 *
 * Host CLI parsing, pre-KVM ELF64/PVH PT_NOTE parsing, regular-file snapshotting,
 * /dev/kvm VM/vCPU/CPUID/BSP-regs construction, PVH start_info writer, 405-check
 * wire client, and verdict reporting live in Pure Alien (kvm_smp_net_*.aln);
 * thread-safe COM1 UART state machine, CPUID patching, BSP register setup, FNV-1a,
 * and memcmp run in freestanding Typed Alien-S (kvm_vmm_leaves.aln). This file
 * retains only the multi-vCPU/VirtIO-Net pthread loops and formal-anchored checks.
 * Intended for trusted guests only. */
#define _GNU_SOURCE
#include <elf.h>
#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
#include <linux/kvm.h>
#include <poll.h>
#include <pthread.h>
#include <sched.h>
#include <signal.h>
#include <stdatomic.h>
#include <stddef.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>

#include "smp_net.h"
#include "vmm_vnet.h"

extern int64_t vmm_aln_com1_out(void *st, int64_t sn, void *line, int64_t ln, const void *data, int64_t dn);
extern int64_t vmm_aln_com1_in(void *st, int64_t sn, const void *script, int64_t scn, void *data, int64_t dn);

typedef struct {
    uint32_t magic, version, flags, nr_modules;
    uint64_t modlist_paddr, cmdline_paddr, rsdp_paddr, memmap_paddr;
    uint32_t memmap_entries, reserved;
} PvhStartInfo;

typedef struct {
    uint64_t addr, size;
    uint32_t type, reserved;
} PvhMemmapEntry;

#define ELF_MAX_PHDRS 64

_Static_assert(sizeof(PvhStartInfo) == 56u && offsetof(PvhStartInfo, cmdline_paddr) == 24u &&
                   offsetof(PvhStartInfo, memmap_paddr) == 40u && offsetof(PvhStartInfo, memmap_entries) == 48u &&
                   sizeof(PvhMemmapEntry) == 24u && offsetof(PvhMemmapEntry, size) == 8u &&
                   offsetof(PvhMemmapEntry, type) == 16u && G_RAM_SIZE == 67108864ull &&
                   G_PVH_INFO == 24576ull && G_PVH_MEMMAP == 24640ull && G_PVH_CMDLINE == 24832ull &&
                   G_VNET_MMIO == 3489660928ull && MAX_CPUS == 4 && ELF_MAX_PHDRS == 64 &&
                   sizeof(Elf64_Ehdr) == 64u && sizeof(Elf64_Phdr) == 56u && PT_DYNAMIC == 2 && PT_INTERP == 3 &&
                   PT_NOTE == 4 && PT_TLS == 7 && PT_GNU_STACK == 1685382481u && sizeof(struct stat) == 144u &&
                   offsetof(struct stat, st_mode) == 24u && offsetof(struct stat, st_size) == 48u &&
                   S_IFMT == 61440u && S_IFREG == 32768u && S_IFCHR == 8192u &&
                   (O_RDONLY | O_CLOEXEC | O_NONBLOCK) == 526336 &&
                   (O_RDWR | O_CLOEXEC | O_NONBLOCK | O_NOCTTY) == 526594 &&
                   (PROT_READ | PROT_WRITE) == 3 && (MAP_PRIVATE | MAP_ANONYMOUS | MAP_NORESERVE) == 16418 &&
                   MAP_SHARED == 1 && sizeof(struct pollfd) == 8u && offsetof(struct pollfd, events) == 4u &&
                   POLLIN == 1 && CLOCK_MONOTONIC == 1 && sizeof(struct timespec) == 16u &&
                   offsetof(struct timespec, tv_nsec) == 8u && EINTR == 4 && E2BIG == 7,
               "Linux x86-64 UAPI/PVH layout must match kvm_smp_net_{kvm,vmm,wire}.aln");
_Static_assert(sizeof(struct kvm_userspace_memory_region) == 32u && sizeof(struct kvm_run) == 2352u &&
                   offsetof(struct kvm_userspace_memory_region, slot) == 0u &&
                   offsetof(struct kvm_userspace_memory_region, flags) == 4u &&
                   offsetof(struct kvm_userspace_memory_region, guest_phys_addr) == 8u &&
                   offsetof(struct kvm_userspace_memory_region, memory_size) == 16u &&
                   offsetof(struct kvm_userspace_memory_region, userspace_addr) == 24u &&
                   KVM_API_VERSION == 12 && KVM_GET_API_VERSION == 44544u && KVM_CREATE_VM == 44545u &&
                   KVM_CHECK_EXTENSION == 44547u && KVM_GET_VCPU_MMAP_SIZE == 44548u &&
                   KVM_CREATE_VCPU == 44609u && KVM_SET_TSS_ADDR == 44615u && KVM_CREATE_IRQCHIP == 44640u &&
                   KVM_GET_TSC_KHZ == 44707u && KVM_CAP_IRQCHIP == 0 &&
                   KVM_SET_USER_MEMORY_REGION == 1075883590u && KVM_GET_SUPPORTED_CPUID == 3221794309u &&
                   KVM_SET_CPUID2 == 1074310800u && KVM_GET_SREGS == 2167975555u &&
                   KVM_SET_SREGS == 1094233732u && KVM_SET_REGS == 1083223682u &&
                   offsetof(struct kvm_cpuid2, nent) == 0u && offsetof(struct kvm_cpuid2, entries) == 8u &&
                   sizeof(struct kvm_cpuid_entry2) == 40u &&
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
                   offsetof(struct kvm_regs, rip) == 128u && offsetof(struct kvm_regs, rflags) == 136u &&
                   EPERM == 1 && ENOENT == 2 && ENXIO == 6 && ENOMEM == 12 && EACCES == 13 && ENODEV == 19 &&
                   ENOTDIR == 20 && EISDIR == 21 && EINVAL == 22 && ENOTTY == 25,
               "KVM ioctl/struct ABI must match kvm_smp_net_kvm.aln and kvm_vmm_leaves.aln");

typedef struct {
    int pin[MAX_CPUS], dev_cpu, wire_cpu, poll_mode, timeout;
} Opts;

typedef struct {
    pthread_mutex_t lock;
    char *script;
    uint64_t st[8]; /* packed regs/flags + llen, spos, slen, eof_ns, reg, off/sz, cnt/now */
    char line[512];
} Com1;

_Static_assert(sizeof(((Com1 *)0)->st) == 64u && sizeof(((Com1 *)0)->line) == 512u,
               "Com1 state buffer sizes must match vmm_aln_com1_{out,in}");

typedef struct {
    int kvm, vm, ncpu, vcpu[MAX_CPUS];
    struct kvm_run *run[MAX_CPUS];
    size_t run_size;
    pthread_t thread[MAX_CPUS];
    pthread_barrier_t start;
    uint8_t *ram;
    uint64_t tsc_khz;
    atomic_int stop, stop_ready, exit_code;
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

typedef struct {
    int ready_signals, quit;
    pthread_mutex_t lock;
    pthread_cond_t cond;
} ReadySync;

static Vm vm;
static Com1 com1;
static Vnet vnet;
static Opts opt;
static ElfImage kimg;
static ReadySync wire_sync;
static pthread_t g_dev_thread, g_wd_thread;
static void ready_on_signal(void), ready_on_quit(void);
static void on_kick(int sig) { (void)sig; }

static uint64_t now_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (uint64_t)ts.tv_sec * 1000000000ull + (uint64_t)ts.tv_nsec;
}

static void vm_finish(int code, const char *why) {
    if (atomic_exchange_explicit(&vm.stop, 1, memory_order_acq_rel)) return;
    atomic_store_explicit(&vm.exit_code, code, memory_order_release);
    snprintf(vm.why, sizeof vm.why, "%s", why);
    for (int i = 0; i < vm.ncpu; ++i)
        if (vm.run[i]) __atomic_store_n(&vm.run[i]->immediate_exit, 1, __ATOMIC_RELEASE);
    for (int i = 0; i < vm.ncpu; ++i)
        if (vm.thread[i]) pthread_kill(vm.thread[i], SIGUSR1);
    ready_on_quit();
    atomic_store_explicit(&vm.stop_ready, 1, memory_order_release);
}

static void pin_self(int cpu) {
    if (cpu < 0) return;
    cpu_set_t s;
    CPU_ZERO(&s);
    CPU_SET(cpu, &s);
    if (pthread_setaffinity_np(pthread_self(), sizeof s, &s) != 0) {
        fprintf(stderr, "kvm_smp_net: cannot pin to CPU %d\n", cpu);
        exit(1);
    }
}

/* Formal-anchored PT_LOAD permission, alignment, range, and 4 KiB page W^X validator. */
static const char *elf_check_load(const Elf64_Phdr *ph, const ElfSpan *spans, int nspans, ElfSpan *s) {
    memset(s, 0, sizeof *s);
    if (ph->p_filesz > ph->p_memsz) return "PT_LOAD filesz > memsz";
    if (ph->p_flags & ~(uint32_t)(PF_R | PF_W | PF_X)) return "PT_LOAD has unsupported p_flags bits";
    if ((ph->p_flags & (PF_W | PF_X)) == (PF_W | PF_X)) return "W+X PT_LOAD segment";
    if (!ph->p_memsz) return NULL;
    if (!(ph->p_flags & PF_R)) return "PT_LOAD without PF_R";
    if (ph->p_align < 0x1000ull || (ph->p_align & (ph->p_align - 1)))
        return "PT_LOAD p_align is not a power of two >= 4096";
    if ((ph->p_offset ^ ph->p_vaddr) & (ph->p_align - 1))
        return "PT_LOAD p_offset not congruent to p_vaddr modulo p_align";
    uint64_t a = ph->p_paddr;
    if (a < 0x1000ull) return "PT_LOAD below page 0x1000";
    if (ph->p_vaddr != a) return "PT_LOAD not identity-linked (p_vaddr != p_paddr)";
    if (a >= G_RAM_SIZE || ph->p_memsz > G_RAM_SIZE - a) return "PT_LOAD out of guest RAM";
    uint64_t end = a + ph->p_memsz;
    if (a < G_PVH_END && end > G_PVH_INFO) return "PT_LOAD overlaps the PVH start_info page";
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
        if (s->lo < spans[j].hi && spans[j].lo < s->hi) return "overlapping PT_LOAD segments";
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
    if (!k->nspans) return "no loadable PT_LOAD segment";
    for (int j = 0; j < k->nspans; ++j)
        if ((k->spans[j].flags & PF_X) && k->entry >= k->spans[j].lo && k->entry < k->spans[j].file_hi) return NULL;
    return "PVH entry not executable";
}

/* ---- COM1 thin I/O wrapper (state machine runs in vmm_aln_com1_{out,in}) ---- */
static void com1_flush_locked(int with_newline) {
    size_t len = (size_t)com1.st[1];
    if (!((com1.st[0] >> 57) & 1) && (len > 0 || with_newline)) {
        flockfile(stdout);
        if (len > 0) fwrite(com1.line, 1, len, stdout);
        if (with_newline) fputc('\n', stdout);
        fflush(stdout);
        funlockfile(stdout);
    }
    com1.st[1] = 0;
}

static int com1_io(uint16_t port, int out, uint8_t *data, uint32_t size, uint32_t count) {
    unsigned reg = port - 0x3f8u;
    pthread_mutex_lock(&com1.lock);
    if (out) {
        size_t off = 0;
        while (off < count) {
            com1.st[5] = reg;
            com1.st[6] = off;
            com1.st[7] = count;
            int64_t rc = vmm_aln_com1_out(com1.st, sizeof com1.st, com1.line, sizeof com1.line, data, count);
            if (rc < 0) {
                pthread_mutex_unlock(&com1.lock);
                return (int)rc;
            }
            if (rc & 4) ready_on_signal();
            if (rc & 3) com1_flush_locked((rc & 2) != 0);
            off = (size_t)(rc >> 8);
        }
        pthread_mutex_unlock(&com1.lock);
        return 0;
    }
    if (((com1.st[0] >> 56) & 1) && com1.st[2] >= com1.st[3]) {
        com1.st[2] = com1.st[3] = 0;
        struct pollfd p = {STDIN_FILENO, POLLIN, 0};
        if (poll(&p, 1, 0) > 0) {
            char buf[256];
            ssize_t n = read(STDIN_FILENO, buf, sizeof buf);
            if (n > 0) {
                char *s = realloc(com1.script, (size_t)n);
                if (s) {
                    com1.script = s;
                    memcpy(s, buf, (size_t)n);
                    com1.st[3] = (uint64_t)n;
                }
            }
        }
    }
    com1.st[5] = reg;
    com1.st[6] = size;
    com1.st[7] = now_ns();
    int64_t rc = vmm_aln_com1_in(com1.st, sizeof com1.st, com1.script ? com1.script : "", (int64_t)com1.st[3], data, size);
    pthread_mutex_unlock(&com1.lock);
    if (rc < 0) return -1;
    if (rc > 0) usleep(200);
    return 0;
}

/* ---- vCPU threads ---- */
static void dump_vcpu(int i, const char *why) {
    struct kvm_regs r = {0};
    struct kvm_sregs s = {0};
    ioctl(vm.vcpu[i], KVM_GET_REGS, &r);
    ioctl(vm.vcpu[i], KVM_GET_SREGS, &s);
    fprintf(stderr, "kvm_smp_net: vcpu %d %s rip=%#llx rsp=%#llx cr0=%#llx cr3=%#llx efer=%#llx\n", i, why,
            (unsigned long long)r.rip, (unsigned long long)r.rsp, (unsigned long long)s.cr0,
            (unsigned long long)s.cr3, (unsigned long long)s.efer);
}

static int handle_io(int i) {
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
        uint16_t v;
        memcpy(&v, data, 2);
        if (v == 0x2000) vm_finish(0, "guest poweroff");
        else vm_finish(1, v == G_SHUTDOWN_NMI ? "guest halted on NMI" : "guest reported failure");
        return 0;
    }
    if (port >= 0x3f8 && port <= 0x3ff) {
        if (size != 1) {
            vm_finish(1, "COM1 access wider than one byte");
            return -1;
        }
        unsigned reg = port - 0x3f8u;
        if (!out && count != 1) {
            vm_finish(1, "COM1 string input (count != 1)");
            return -1;
        }
        if (out && count != 1 && (reg != 0 || count > 16)) {
            vm_finish(1, "COM1 string output outside THR or beyond 16 bytes");
            return -1;
        }
        if (out && (reg == 5 || reg == 6)) {
            vm_finish(1, "write to a read-only COM1 register");
            return -1;
        }
        int crc = com1_io(port, out, data, size, count);
        if (crc == -2) {
            vm_finish(1, "COM1 string output with DLAB set");
            return -1;
        }
        if (crc != 0) {
            vm_finish(1, "script ended while the guest waited for input");
            return -1;
        }
        return 0;
    }
    fprintf(stderr, "kvm_smp_net: vcpu %d %s of unmodeled I/O port %#x (size %u, count %u)\n", i,
            out ? "write" : "read", port, size, count);
    vm_finish(1, "access to an unmodeled I/O port");
    return -1;
}

static void *vcpu_main(void *arg) {
    int i = (int)(intptr_t)arg;
    pin_self(opt.pin[i]);
    sigset_t kicks, cur;
    sigemptyset(&kicks);
    sigaddset(&kicks, SIGUSR1);
    int mask_err = pthread_sigmask(SIG_SETMASK, NULL, &cur);
    if (mask_err) {
        fprintf(stderr, "kvm_smp_net: cannot query signal mask: %s\n", strerror(mask_err));
        exit(1);
    }
    sigdelset(&cur, SIGUSR1);
    _Static_assert(sizeof(sigset_t) >= 8, "sigset_t >= 8 bytes");
    union {
        struct kvm_signal_mask sm;
        uint8_t raw[sizeof(struct kvm_signal_mask) + 8];
    } smbuf = {0};
    smbuf.sm.len = 8;
    memcpy(smbuf.sm.sigset, &cur, 8);
    if (ioctl(vm.vcpu[i], KVM_SET_SIGNAL_MASK, &smbuf.sm) != 0) {
        fprintf(stderr, "kvm_smp_net: vcpu %d KVM_SET_SIGNAL_MASK failed (%s); falling back to SIG_UNBLOCK\n",
                i, strerror(errno));
        if ((mask_err = pthread_sigmask(SIG_UNBLOCK, &kicks, NULL)) != 0) {
            fprintf(stderr, "kvm_smp_net: cannot unblock vCPU kick: %s\n", strerror(mask_err));
            exit(1);
        }
    }
    /* No vCPU runs (and so none can call vm_finish, which signals thread[]) until main created them all. */
    pthread_barrier_wait(&vm.start);
    while (!atomic_load_explicit(&vm.stop, memory_order_acquire)) {
        int rc = ioctl(vm.vcpu[i], KVM_RUN, 0);
        if (rc < 0) {
            /* A vCPU still waiting for INIT/SIPI returns EAGAIN when it wakes without a startup IPI. */
            if (errno == EINTR || errno == EAGAIN) {
                if (errno == EINTR && !atomic_load_explicit(&vm.stop, memory_order_acquire)) {
                    struct timespec zero = {0, 0};
                    (void)sigtimedwait(&kicks, NULL, &zero);
                }
                continue;
            }
            fprintf(stderr, "kvm_smp_net: vcpu %d KVM_RUN: %s\n", i, strerror(errno));
            vm_finish(1, "KVM_RUN failed");
            break;
        }
        struct kvm_run *run = vm.run[i];
        switch (run->exit_reason) {
        case KVM_EXIT_IO:
            handle_io(i);
            break;
        case KVM_EXIT_MMIO: {
            uint64_t a = run->mmio.phys_addr;
            if (run->mmio.is_write <= 1 && a >= G_VNET_MMIO && a < G_VNET_MMIO + G_VNET_MMIO_SIZE &&
                vnet_mmio(&vnet, a - G_VNET_MMIO, run->mmio.is_write, run->mmio.data, run->mmio.len) == 0)
                break;
            dump_vcpu(i, "bad MMIO access");
            fprintf(stderr, "kvm_smp_net: MMIO %s at %#llx len=%u\n", run->mmio.is_write ? "write" : "read",
                    (unsigned long long)a, run->mmio.len);
            vm_finish(1, "unhandled or invalid MMIO access");
            break;
        }
        case KVM_EXIT_INTR: break;
        case KVM_EXIT_SHUTDOWN:
            dump_vcpu(i, "triple fault");
            vm_finish(1, "guest triple fault");
            break;
        default:
            dump_vcpu(i, "unexpected exit");
            fprintf(stderr, "kvm_smp_net: exit reason %u\n", run->exit_reason);
            vm_finish(1, "unexpected KVM exit");
            break;
        }
    }
    return NULL;
}

/* ---- Device and watchdog threads ---- */
static void *rx_thread(void *arg) {
    (void)arg;
    pin_self(opt.dev_cpu);
    uint8_t f[2048];
    while (!atomic_load(&vm.stop)) {
        int want_tx = atomic_load_explicit(&vnet.tx_pending, memory_order_acquire);
        struct pollfd p = {vnet.fd, (short)(POLLIN | (want_tx ? POLLOUT : 0)), 0};
        if (poll(&p, 1, 10) <= 0) continue;
        if (p.revents & POLLOUT) {
            pthread_mutex_lock(&vnet.lock);
            vnet_tx_drain(&vnet);
            pthread_mutex_unlock(&vnet.lock);
            if (atomic_load_explicit(&vnet.broken, memory_order_acquire)) {
                vm_finish(1, vnet.err);
                break;
            }
        }
        if (!(p.revents & POLLIN)) continue;
        ssize_t n = recv(vnet.fd, f, sizeof f, MSG_DONTWAIT);
        if (n < 0) continue;
        if (n == 0 || (size_t)n > VNET_FRAME_MAX) {
            __atomic_fetch_add(&vnet.rx_drops, 1, __ATOMIC_RELAXED);
            continue;
        }
        uint64_t t0 = now_ns();
        for (;;) {
            pthread_mutex_lock(&vnet.lock);
            int rrc = vnet_rx_deliver(&vnet, f, (size_t)n);
            pthread_mutex_unlock(&vnet.lock);
            if (rrc != 0 || atomic_load(&vm.stop)) break;
            if (now_ns() - t0 > 2000000000ull) {
                __atomic_fetch_add(&vnet.rx_drops, 1, __ATOMIC_RELAXED);
                break;
            }
            sched_yield();
        }
    }
    return NULL;
}

static void *poll_thread(void *arg) {
    (void)arg;
    pin_self(opt.dev_cpu);
    uint8_t f[2048];
    int have = 0;
    ssize_t n = 0;
    while (!atomic_load(&vm.stop)) {
        if (!have) {
            n = recv(vnet.fd, f, sizeof f, MSG_DONTWAIT);
            if (n >= 0) {
                if (n >= 1 && (size_t)n <= VNET_FRAME_MAX) have = 1;
                else __atomic_fetch_add(&vnet.rx_drops, 1, __ATOMIC_RELAXED);
            }
        }
        pthread_mutex_lock(&vnet.lock);
        int did = 0;
        if (have) {
            int rrc = vnet_rx_deliver(&vnet, f, (size_t)n);
            if (rrc != 0) {
                have = 0;
                if (rrc > 0) did = 1;
            }
        }
        if (vnet_tx_drain(&vnet) > 0) did = 1;
        pthread_mutex_unlock(&vnet.lock);
        if (!did) __builtin_ia32_pause();
    }
    return NULL;
}

static void *watchdog_thread(void *arg) {
    (void)arg;
    uint64_t t0 = now_ns();
    while (!atomic_load_explicit(&vm.stop_ready, memory_order_acquire)) {
        usleep(2000);
        if (atomic_load_explicit(&vnet.broken, memory_order_acquire)) vm_finish(1, vnet.err);
        if (now_ns() - t0 > (uint64_t)opt.timeout * 1000000000ull) vm_finish(1, "timeout");
    }
    return NULL;
}

/* ---- C-ABI boundary shims called from Pure-Alien kvm_smp_net_{main,kvm,vmm,wire}.aln ---- */
static void ready_on_signal(void) {
    pthread_mutex_lock(&wire_sync.lock);
    ++wire_sync.ready_signals;
    pthread_cond_signal(&wire_sync.cond);
    pthread_mutex_unlock(&wire_sync.lock);
}

static void ready_on_quit(void) {
    pthread_mutex_lock(&wire_sync.lock);
    wire_sync.quit = 1;
    pthread_cond_broadcast(&wire_sync.cond);
    pthread_mutex_unlock(&wire_sync.lock);
}

void ksn_wire_pin(void) { pin_self(opt.wire_cpu); }

void ksn_stdout_print_line(const char *s) {
    flockfile(stdout);
    fputs(s, stdout);
    fputc('\n', stdout);
    fflush(stdout);
    funlockfile(stdout);
}

int ksn_wire_wait_ready(int phase_idx) {
    pthread_mutex_lock(&wire_sync.lock);
    while (wire_sync.ready_signals <= phase_idx && !wire_sync.quit)
        pthread_cond_wait(&wire_sync.cond, &wire_sync.lock);
    int ok = !wire_sync.quit;
    pthread_mutex_unlock(&wire_sync.lock);
    return ok;
}

/* Non-variadic C wrappers for variadic libc open(2) and ioctl(2) called via Alien extern-c FFI. */
int ksn_open2(const char *path, int flags) { return open(path, flags); }
long ksn_ioctl_u64(int fd, unsigned long req, unsigned long arg) { return ioctl(fd, req, arg); }
long ksn_ioctl_ptr(int fd, unsigned long req, void *arg) { return ioctl(fd, req, arg); }

int ksn_init_com1(void *script_buf, uint64_t script_len, int interactive, int quiet) {
    setvbuf(stdout, NULL, _IOLBF, 0);
    struct sigaction sa = {.sa_handler = on_kick};
    if (sigaction(SIGUSR1, &sa, NULL) != 0) {
        perror("sigaction SIGUSR1");
        return 1;
    }
    signal(SIGPIPE, SIG_IGN);
    sigset_t kicks;
    sigemptyset(&kicks);
    sigaddset(&kicks, SIGUSR1);
    if (pthread_sigmask(SIG_BLOCK, &kicks, NULL) != 0) {
        perror("pthread_sigmask");
        return 1;
    }
    pthread_mutex_init(&com1.lock, NULL);
    com1.script = (char *)script_buf;
    com1.st[0] = ((uint64_t)((interactive ? 1u : 0u) | (quiet ? 2u : 0u))) << 56;
    com1.st[3] = script_len;
    return 0;
}

int ksn_attach_vm(const uint8_t *info, const uint8_t *elf_img) {
    const uint64_t *u = (const uint64_t *)info;
    const int32_t *o = (const int32_t *)(info + 112);
    if (u[2] > (uint64_t)MAX_CPUS) return -1;
    int ncpu = (int)u[2];
    if (ncpu <= 0 || ncpu > MAX_CPUS) return -1;
    vm.kvm = (int)u[0];
    vm.vm = (int)u[1];
    vm.ncpu = ncpu;
    vm.run_size = (size_t)u[3];
    vm.ram = (uint8_t *)(uintptr_t)u[4];
    for (int i = 0; i < vm.ncpu; ++i) {
        vm.vcpu[i] = (int)u[5 + i];
        vm.run[i] = (struct kvm_run *)(uintptr_t)u[9 + i];
    }
    vm.tsc_khz = u[13];
    opt = (Opts){{o[0], o[1], o[2], o[3]}, o[4], o[5], o[6], o[7]};
    for (int j = 0; j < kimg.nspans; ++j)
        if (kimg.spans[j].file_hi > kimg.spans[j].lo)
            memcpy(vm.ram + kimg.spans[j].lo, elf_img + kimg.spans[j].off,
                   (size_t)(kimg.spans[j].file_hi - kimg.spans[j].lo));
    return 0;
}

int ksn_launch_threads(void) {
    int sv[2];
    if (socketpair(AF_UNIX, SOCK_DGRAM | SOCK_CLOEXEC, 0, sv) != 0) {
        perror("socketpair");
        return -1;
    }
    int buf = 4 << 20;
    for (int k = 0; k < 2; ++k) {
        setsockopt(sv[k], SOL_SOCKET, SO_SNDBUF, &buf, sizeof buf);
        setsockopt(sv[k], SOL_SOCKET, SO_RCVBUF, &buf, sizeof buf);
    }
    _Static_assert(G_NET + NET_LEN <= G_RAM_SIZE, "net DMA aperture must fit guest RAM");
    _Static_assert(NET_DMA_OFF == NET_RXD && NET_DMA_OFF % 4096 == 0, "the DMA aperture starts at the first ring");
    vnet_init_net_region(&vnet, vm.ram + G_NET, G_NET, sv[0], opt.poll_mode);
    memset(&wire_sync, 0, sizeof wire_sync);
    pthread_mutex_init(&wire_sync.lock, NULL);
    pthread_cond_init(&wire_sync.cond, NULL);
    if (pthread_create(&g_dev_thread, NULL, opt.poll_mode ? poll_thread : rx_thread, NULL) != 0) {
        perror("pthread_create");
        return -1;
    }
    if (pthread_barrier_init(&vm.start, NULL, (unsigned)vm.ncpu + 1) != 0) {
        perror("pthread_barrier_init");
        return -1;
    }
    for (int i = 0; i < vm.ncpu; ++i) {
        if (pthread_create(&vm.thread[i], NULL, vcpu_main, (void *)(intptr_t)i) != 0) {
            perror("vcpu thread");
            return -1;
        }
    }
    pthread_barrier_wait(&vm.start);
    if (pthread_create(&g_wd_thread, NULL, watchdog_thread, NULL) != 0) {
        perror("watchdog thread");
        return -1;
    }
    return sv[1];
}

int ksn_join_vm(uint64_t *out_stats, char *why_buf, char *vnet_err_buf) {
    pthread_join(g_wd_thread, NULL);
    for (int i = 0; i < vm.ncpu; ++i) pthread_join(vm.thread[i], NULL);
    pthread_mutex_lock(&com1.lock);
    com1_flush_locked(0);
    pthread_mutex_unlock(&com1.lock);
    pthread_join(g_dev_thread, NULL);
    out_stats[0] = (uint64_t)atomic_load_explicit(&vnet.broken, memory_order_acquire);
    out_stats[1] = vnet.tx_frames;
    out_stats[2] = vnet.rx_frames;
    out_stats[3] = __atomic_load_n(&vnet.rx_drops, __ATOMIC_RELAXED);
    out_stats[4] = vnet.notifies;
    snprintf(why_buf, 256u, "%s", vm.why);
    snprintf(vnet_err_buf, 256u, "%s", vnet.err);
    return atomic_load(&vm.exit_code);
}
