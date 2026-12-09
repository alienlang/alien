/* kvm_smp_net: rootless multi-vCPU /dev/kvm VMM for the AlienOS SMP + VirtIO-Net guest (Linux + C11 only).
 *
 * Machine: 64 MiB of RAM, 1..4 vCPUs (one host thread each) on the in-kernel irqchip (KVM_CREATE_IRQCHIP:
 * LAPICs, IOAPIC, PIC), so the guest's own INIT-SIPI-SIPI starts the APs in real mode at its trampoline and
 * its LAPIC timers and IPIs are delivered by KVM. The BSP enters through Xen PVH (flat 32-bit protected mode,
 * EBX = hvm_start_info with a "cpus=N tsc_khz=K" command line). Devices: polled COM1, ACPI-style shutdown on
 * port 0x604, and a virtio-mmio v2 network device at 0xd0000000 (vmm_vnet.h) whose wire is a Unix
 * socketpair(AF_UNIX, SOCK_DGRAM); the host end is driven by the scripted test/benchmark client in
 * vmm_wire.h. Intended for trusted guests only.
 *
 * Usage: kvm_smp_net --kernel ELF [--cpus N] [--pin C0,..] [--dev-cpu C] [--wire-cpu C] [--script F | --script-text T]
 *        [--net-test | --bench-net ITERS] [--net-mode notify|poll] [--timeout SEC] [--quiet] [--kvm-dev PATH]
 *        [--nosmap] [--noumip]. Exit 0 after a clean poweroff (and every wire phase passing), 1 on any failure (the
 *        ELF and script are O_NONBLOCK regular files validated before the KVM device opens), 2 with Usage: on a bad,
 *        repeated or conflicting option, 77 when the KVM device is missing, denied or not a KVM device. */
#define _GNU_SOURCE
#include <elf.h>
#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
#include <linux/kvm.h>
#include <pthread.h>
#include <sched.h>
#include <signal.h>
#include <stdatomic.h>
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
#include "vmm_wire.h"

#define EXIT_NO_KVM 77
#define PVH_MAGIC 0x336ec578u

struct hvm_start_info {
    uint32_t magic, version, flags, nr_modules;
    uint64_t modlist_paddr, cmdline_paddr, rsdp_paddr, memmap_paddr;
    uint32_t memmap_entries, reserved;
};
struct hvm_memmap_entry {
    uint64_t addr, size;
    uint32_t type, reserved;
};

typedef struct {
    int cpus, pin[MAX_CPUS], dev_cpu, wire_cpu, net_test, bench_iters, poll_mode, timeout, quiet, mask_smap, mask_umip;
    const char *kernel, *script_path, *script_text, *kvm_dev;
} Opts;
typedef struct {
    pthread_mutex_t lock;
    char *script;
    size_t script_len, script_pos;
    int interactive;
    uint8_t lcr, dll, dlm, ier, scr;
    uint64_t eof_since_ns;
    char line[512];
    size_t line_len;
    int quiet;
    size_t ready_match; /* chars of COM1_READY matched so far on the current line */
    int ready_seen;     /* the current line contained COM1_READY (even across a long-line flush) */
} Com1;

#define COM1_READY "net: ready"

typedef struct {
    int kvm, vm, ncpu;
    int vcpu[MAX_CPUS];
    struct kvm_run *run[MAX_CPUS];
    size_t run_size;
    pthread_t thread[MAX_CPUS];
    pthread_barrier_t start; /* every vCPU thread and main: thread[] is complete before any KVM_RUN */
    uint8_t *ram;
    uint64_t tsc_khz;
    atomic_int stop;
    atomic_int stop_ready; /* published after vm_finish completes all pthread_kill calls */
    atomic_int exit_code;
    char why[256];
} Vm;

static Vm vm;
static Com1 com1;
static Vnet vnet;
static Wire wire;
static Opts opt;

static void on_kick(int sig) { (void)sig; }

static uint64_t now_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (uint64_t)ts.tv_sec * 1000000000ull + (uint64_t)ts.tv_nsec;
}

/* Records the first failure, stops every vCPU thread and kicks them out of KVM_RUN. */
static void vm_finish(int code, const char *why) {
    if (atomic_exchange_explicit(&vm.stop, 1, memory_order_acq_rel)) return;
    atomic_store_explicit(&vm.exit_code, code, memory_order_release);
    snprintf(vm.why, sizeof vm.why, "%s", why);
    for (int i = 0; i < vm.ncpu; ++i)
        if (vm.run[i]) __atomic_store_n(&vm.run[i]->immediate_exit, 1, __ATOMIC_RELEASE);
    for (int i = 0; i < vm.ncpu; ++i)
        if (vm.thread[i]) pthread_kill(vm.thread[i], SIGUSR1);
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

/* ---- ELF64 loader: PT_LOAD by physical address, PVH entry from the Xen note ----
 * The image is read into host memory once (no file mapping a concurrent truncation could fault), every header,
 * note and segment is validated, and only then are the segments copied into guest RAM, so a rejected image never
 * writes a byte of the guest. The bar matches the boot_x64 loader: ELF64 LSB x86-64 ET_EXEC, filesz <= memsz,
 * overflow-safe file and memory spans, R/W/X-only p_flags with PF_R and no W+X, power-of-two p_align >= 4096 with
 * p_offset congruent to p_vaddr, identity-linked segments, no PA 0, PVH start_info or virtio-net DMA overlap, no
 * byte overlap, and no 4 KiB page shared by segments whose W or X permissions differ. */
#define ELF_MAX_PHDRS 64
#define ELF_MAX_BYTES (G_RAM_SIZE + 0x100000ull) /* a valid image is never larger than guest RAM plus headers */
#define XEN_ELFNOTE_PHYS32_ENTRY 18u

typedef struct {
    uint64_t lo, hi, file_hi, pg_lo, pg_hi; /* guest-physical memory span, file-backed end, 4 KiB page span */
    uint64_t off;                            /* file offset of the segment bytes */
    uint32_t flags;
} ElfSpan;

typedef struct {
    uint8_t *img;
    uint64_t size, entry;
    int nspans;
    ElfSpan spans[ELF_MAX_PHDRS];
} ElfImage;

static ElfImage kimg;

/* Reads the whole regular file at `path` (at most ELF_MAX_BYTES) into k->img; NULL or the reason it failed.
 * O_NONBLOCK lets a FIFO reach the regular-file check instead of blocking open() until a writer appears. */
static const char *elf_read(const char *path, ElfImage *k) {
    int fd = open(path, O_RDONLY | O_CLOEXEC | O_NONBLOCK);
    struct stat st;
    if (fd < 0) return "cannot open the kernel image";
    if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size < (off_t)sizeof(Elf64_Ehdr) ||
        (uint64_t)st.st_size > ELF_MAX_BYTES) {
        close(fd);
        return "kernel image is not a regular file of a plausible size";
    }
    k->size = (uint64_t)st.st_size;
    k->img = malloc((size_t)k->size);
    size_t done = 0;
    while (k->img && done < k->size) {
        ssize_t n = read(fd, k->img + done, (size_t)k->size - done);
        if (n < 0 && errno == EINTR) continue;
        if (n <= 0) break;
        done += (size_t)n;
    }
    close(fd);
    return k->img && done == k->size ? NULL : "short read of the kernel image";
}

/* Scans one PT_NOTE span for the Xen XEN_ELFNOTE_PHYS32_ENTRY note; conflicting or malformed notes fail. */
static const char *elf_scan_notes(ElfImage *k, uint64_t off, uint64_t n, uint64_t al, int *found) {
    const uint8_t *img = k->img;
    uint64_t end = off + n; /* off + n <= k->size was checked by the caller */
    for (uint64_t p = off; p < end;) {
        if (end - p < 12) return "truncated ELF note header";
        uint32_t nsz, dsz, type;
        memcpy(&nsz, img + p, 4);
        memcpy(&dsz, img + p + 4, 4);
        memcpy(&type, img + p + 8, 4);
        uint64_t name = p + 12, nspan = ((uint64_t)nsz + al - 1) & ~(al - 1);
        uint64_t dspan = ((uint64_t)dsz + al - 1) & ~(al - 1);
        if (nspan > end - name || dspan > end - name - nspan) return "truncated ELF note payload";
        uint64_t desc = name + nspan;
        if (nsz == 4 && !memcmp(img + name, "Xen", 4) && type == XEN_ELFNOTE_PHYS32_ENTRY) {
            uint32_t e;
            if (dsz != sizeof e) return "invalid PVH entry size";
            memcpy(&e, img + desc, sizeof e);
            if (*found && k->entry != e) return "conflicting PVH entries";
            k->entry = e;
            *found = 1;
        }
        p = desc + dspan;
    }
    return NULL;
}

/* Validates one PT_LOAD against the bar above and the spans accepted so far; fills *s (s->hi == s->lo when the
 * segment loads nothing). NULL or the reason it failed. */
static const char *elf_check_load(const Elf64_Phdr *ph, const ElfSpan *spans, int nspans, ElfSpan *s) {
    memset(s, 0, sizeof *s);
    if (ph->p_filesz > ph->p_memsz) return "PT_LOAD filesz > memsz";
    if (ph->p_flags & ~(uint32_t)(PF_R | PF_W | PF_X)) return "PT_LOAD has unsupported p_flags bits";
    if ((ph->p_flags & (PF_W | PF_X)) == (PF_W | PF_X)) return "W+X PT_LOAD segment";
    if (!ph->p_memsz) return NULL; /* loads nothing (the C twin's empty leaves segment) */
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

/* Validates the ELF64 header, every program header and the PVH entry; NULL or the reason the image is rejected. */
static const char *elf_validate(ElfImage *k) {
    Elf64_Ehdr eh;
    memcpy(&eh, k->img, sizeof eh);
    if (memcmp(eh.e_ident, ELFMAG, SELFMAG) || eh.e_ident[EI_CLASS] != ELFCLASS64 ||
        eh.e_ident[EI_DATA] != ELFDATA2LSB || eh.e_ident[EI_VERSION] != EV_CURRENT || eh.e_version != EV_CURRENT ||
        eh.e_type != ET_EXEC ||
        eh.e_machine != EM_X86_64 || eh.e_ehsize != sizeof(Elf64_Ehdr) || eh.e_phentsize != sizeof(Elf64_Phdr))
        return "invalid ELF64 header (want ELF64 LSB x86-64 ET_EXEC)";
    if (eh.e_phnum == 0 || eh.e_phnum > ELF_MAX_PHDRS) return "bad program header count";
    if (eh.e_phoff < sizeof eh || eh.e_phoff > k->size ||
        (uint64_t)eh.e_phnum * sizeof(Elf64_Phdr) > k->size - eh.e_phoff)
        return "program header table out of bounds";
    int found = 0;
    k->entry = 0;
    k->nspans = 0;
    for (int i = 0; i < eh.e_phnum; ++i) {
        Elf64_Phdr ph;
        memcpy(&ph, k->img + eh.e_phoff + (uint64_t)i * sizeof ph, sizeof ph);
        if (ph.p_offset > k->size || ph.p_filesz > k->size - ph.p_offset) return "phdr file span out of bounds";
        if (ph.p_type == PT_INTERP || ph.p_type == PT_DYNAMIC || ph.p_type == PT_TLS)
            return "unexpected PT_INTERP/PT_DYNAMIC/PT_TLS";
        const char *bad = ph.p_type == PT_GNU_STACK && (ph.p_flags & PF_X) ? "executable PT_GNU_STACK" : NULL;
        if (ph.p_type == PT_NOTE) bad = elf_scan_notes(k, ph.p_offset, ph.p_filesz, ph.p_align == 8 ? 8 : 4, &found);
        else if (ph.p_type == PT_LOAD) {
            ElfSpan s;
            bad = elf_check_load(&ph, k->spans, k->nspans, &s);
            if (!bad && s.hi > s.lo) k->spans[k->nspans++] = s;
        }
        if (bad) return bad;
    }
    if (!found) return "missing PVH entry note";
    if (!k->nspans) return "no loadable PT_LOAD segment";
    if (eh.e_entry != k->entry) return "e_entry does not match the PVH entry note";
    for (int j = 0; j < k->nspans; ++j)
        if ((k->spans[j].flags & PF_X) && k->entry >= k->spans[j].lo && k->entry < k->spans[j].file_hi) return NULL;
    return "PVH entry not executable";
}

/* Reads and validates the kernel before /dev/kvm is opened; prints the reason and returns -1 on rejection. */
static int elf_prepare(const char *path, ElfImage *k) {
    const char *bad = elf_read(path, k);
    if (!bad) bad = elf_validate(k);
    if (!bad) return 0;
    fprintf(stderr, "kvm_smp_net: bad ELF: %s\n", bad);
    fprintf(stderr, "kvm_smp_net: cannot load PVH ELF kernel %s\n", path);
    free(k->img);
    k->img = NULL;
    return -1;
}

/* Copies every validated segment into zero-filled guest RAM (bytes past p_filesz stay zero) and frees the image. */
static void elf_copy(ElfImage *k, uint8_t *ram) {
    for (int j = 0; j < k->nspans; ++j)
        if (k->spans[j].file_hi > k->spans[j].lo)
            memcpy(ram + k->spans[j].lo, k->img + k->spans[j].off, (size_t)(k->spans[j].file_hi - k->spans[j].lo));
    free(k->img);
    k->img = NULL;
}

static void write_start_info(int cpus) {
    struct hvm_memmap_entry map[3] = {{0, G_RAM_SIZE, 1, 0},
                                      {G_VNET_MMIO, 0x1000, 2, 0},
                                      {0xfec00000ull, 0x1400000ull, 2, 0}};
    struct hvm_start_info si;
    memset(&si, 0, sizeof si);
    si.magic = PVH_MAGIC;
    si.version = 1;
    si.memmap_paddr = G_PVH_MEMMAP;
    si.memmap_entries = 3;
    si.cmdline_paddr = G_PVH_CMDLINE;
    memcpy(vm.ram + G_PVH_MEMMAP, map, sizeof map);
    snprintf((char *)vm.ram + G_PVH_CMDLINE, 256, "cpus=%d tsc_khz=%" PRIu64, cpus, vm.tsc_khz);
    memcpy(vm.ram + G_PVH_INFO, &si, sizeof si);
}

/* ---- COM1 ---- */
static void com1_flush_locked(int with_newline) {
    if (!com1.quiet && (com1.line_len > 0 || with_newline)) {
        flockfile(stdout);
        if (com1.line_len > 0) fwrite(com1.line, 1, com1.line_len, stdout);
        if (with_newline) fputc('\n', stdout);
        fflush(stdout);
        funlockfile(stdout);
    }
    com1.line_len = 0;
}
/* Matches COM1_READY one character at a time, so a line flushed in 511-byte chunks still starts its wire phase.
 * Restarting at 0 or 1 on a mismatch is exact because 'n' occurs only at the start of the pattern. */
static void com1_track_ready(uint8_t ch) {
    if (ch == (uint8_t)COM1_READY[com1.ready_match]) {
        if (++com1.ready_match == sizeof COM1_READY - 1) {
            com1.ready_seen = 1;
            com1.ready_match = 0;
        }
    } else com1.ready_match = ch == (uint8_t)COM1_READY[0];
}
static void com1_out(uint8_t ch) {
    if (ch == '\n') {
        if (com1.ready_seen) wire_on_ready(&wire);
        com1.ready_seen = 0;
        com1.ready_match = 0;
        com1_flush_locked(1);
    } else {
        com1_track_ready(ch);
        if (com1.line_len + 1 >= sizeof com1.line) com1_flush_locked(0);
        com1.line[com1.line_len++] = (char)ch;
        if (com1.interactive && com1.line_len == 4 && !memcmp(com1.line, "os> ", 4)) com1_flush_locked(0);
    }
}
static int com1_rx_ready(void) {
    if (com1.interactive) {
        struct pollfd p = {STDIN_FILENO, POLLIN, 0};
        if (com1.script_pos < com1.script_len) return 1;
        com1.script_pos = com1.script_len = 0; /* everything was consumed: reuse the buffer from its start */
        if (poll(&p, 1, 0) > 0) {
            char buf[256];
            ssize_t n = read(STDIN_FILENO, buf, sizeof buf);
            if (n > 0) {
                char *s = realloc(com1.script, com1.script_len + (size_t)n);
                if (!s) return 0;
                com1.script = s;
                memcpy(s + com1.script_len, buf, (size_t)n);
                com1.script_len += (size_t)n;
                return 1;
            }
        }
        return 0;
    }
    return com1.script_pos < com1.script_len;
}
/* Handles one port access; -1 when a finished script leaves the guest waiting for input, -2 for DLAB string output. */
static int com1_io(uint16_t port, int out, uint8_t *data, uint32_t size, uint32_t count) {
    unsigned reg = port - 0x3f8u;
    int idle = 0;
    pthread_mutex_lock(&com1.lock);
    if (out && count != 1 && (com1.lcr & 0x80)) return pthread_mutex_unlock(&com1.lock), -2; /* LCR is shared */
    for (uint32_t i = 0; i < count; ++i) {
        uint8_t *d = data + (size_t)i * size;
        int dlab = (com1.lcr & 0x80) != 0; /* read under the lock: any vCPU may write LCR */
        if (out) {
            if (reg == 0 && !dlab) com1_out(d[0]);
            else if (reg == 0) com1.dll = d[0];
            else if (reg == 1) dlab ? (void)(com1.dlm = d[0]) : (void)(com1.ier = d[0]);
            else if (reg == 3) com1.lcr = d[0];
            else if (reg == 7) com1.scr = d[0];
            continue;
        }
        uint8_t v = 0;
        if (reg == 0 && !dlab) v = com1_rx_ready() ? (uint8_t)com1.script[com1.script_pos++] : 0;
        else if (reg == 5) {
            int ready = com1_rx_ready();
            v = (uint8_t)(0x60 | ready);
            if (ready || com1.interactive) com1.eof_since_ns = 0;
            else if (!com1.eof_since_ns) com1.eof_since_ns = now_ns();
            else if (now_ns() - com1.eof_since_ns > 3000000000ull) {
                pthread_mutex_unlock(&com1.lock);
                return -1;
            }
            if (!ready && com1.interactive) idle = 1;
        } else if (reg == 3) v = com1.lcr;
        else if (reg == 7) v = com1.scr;
        memset(d, 0, size);
        d[0] = v;
    }
    pthread_mutex_unlock(&com1.lock);
    if (idle) usleep(200); /* back off an idle interactive poll without holding the lock */
    return 0;
}

/* ---- vCPUs ---- */
static void dump_vcpu(int i, const char *why) {
    struct kvm_regs r;
    struct kvm_sregs s;
    memset(&r, 0, sizeof r);
    memset(&s, 0, sizeof s);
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
        if (size != 1) { /* the UART model has byte-wide registers only */
            vm_finish(1, "COM1 access wider than one byte");
            return -1;
        }
        unsigned reg = port - 0x3f8u;
        if (!out && count != 1) { /* the guest reads one register per IN */
            vm_finish(1, "COM1 string input (count != 1)");
            return -1;
        }
        if (out && count != 1 && (reg != 0 || count > 16)) { /* rep outsb batches at most 16 THR bytes */
            vm_finish(1, "COM1 string output outside THR or beyond 16 bytes");
            return -1;
        }
        if (out && (reg == 5 || reg == 6)) { /* LSR and MSR are read-only */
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
    /* The guest touches only COM1 and the shutdown port (the PIC is in-kernel); anything else fails closed. */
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
    } smbuf;
    memset(&smbuf, 0, sizeof smbuf);
    smbuf.sm.len = 8;
    memcpy(smbuf.sm.sigset, &cur, 8);
    if (ioctl(vm.vcpu[i], KVM_SET_SIGNAL_MASK, &smbuf.sm) != 0) {
        fprintf(stderr, "kvm_smp_net: vcpu %d KVM_SET_SIGNAL_MASK failed (%s); falling back to SIG_UNBLOCK\n",
                i, strerror(errno));
        mask_err = pthread_sigmask(SIG_UNBLOCK, &kicks, NULL);
        if (mask_err) {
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
        case KVM_EXIT_IO: handle_io(i); break;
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

static int set_cpuid(int kvm, int vcpu, int id) {
    uint32_t nent = 256;
    for (int attempt = 0; attempt < 4; ++attempt) {
        struct kvm_cpuid2 *c = calloc(1, sizeof *c + nent * sizeof(struct kvm_cpuid_entry2));
        if (!c) return -1;
        c->nent = nent;
        if (ioctl(kvm, KVM_GET_SUPPORTED_CPUID, c) == 0) {
            for (uint32_t k = 0; k < c->nent; ++k) {
                struct kvm_cpuid_entry2 *e = &c->entries[k];
                if (e->function == 1) e->ebx = (e->ebx & 0x00ffffffu) | ((uint32_t)id << 24);
                if (e->function == 0xb || e->function == 0x1f) e->edx = (uint32_t)id;
                if (e->function == 7 && e->index == 0) {
                    if (opt.mask_smap) e->ebx &= ~(1u << 20); /* CPUID.7.0:EBX.SMAP */
                    if (opt.mask_umip) e->ecx &= ~(1u << 2);  /* CPUID.7.0:ECX.UMIP */
                }
            }
            int rc = ioctl(vcpu, KVM_SET_CPUID2, c);
            free(c);
            return rc;
        }
        int err = errno;
        free(c);
        if (err != E2BIG) return -1;
        nent *= 2;
    }
    return -1;
}
static void flat32(struct kvm_segment *s, uint16_t sel, uint8_t type) {
    memset(s, 0, sizeof *s);
    s->limit = 0xffffffff;
    s->selector = sel;
    s->type = type;
    s->present = 1;
    s->db = 1;
    s->s = 1;
    s->g = 1;
}
/* PVH entry state of the BSP: flat 32-bit segments, CR0 = PE, paging off, EBX = start_info. */
static int bsp_regs(uint64_t entry) {
    struct kvm_sregs s;
    if (ioctl(vm.vcpu[0], KVM_GET_SREGS, &s) != 0) return -1;
    flat32(&s.cs, 0x08, 0x0b);
    flat32(&s.ds, 0x10, 0x03);
    s.es = s.fs = s.gs = s.ss = s.ds;
    memset(&s.tr, 0, sizeof s.tr);
    s.tr.limit = 0x67;
    s.tr.type = 0x0b;
    s.tr.present = 1;
    s.cr0 = 0x11;
    s.cr3 = s.cr4 = s.efer = 0;
    if (ioctl(vm.vcpu[0], KVM_SET_SREGS, &s) != 0) return -1;
    struct kvm_regs r;
    memset(&r, 0, sizeof r);
    r.rip = entry;
    r.rbx = G_PVH_INFO;
    r.rflags = 2;
    return ioctl(vm.vcpu[0], KVM_SET_REGS, &r);
}

static int vm_create(void) {
    vm.kvm = open(opt.kvm_dev, O_RDWR | O_CLOEXEC | O_NONBLOCK | O_NOCTTY);
    if (vm.kvm < 0) {
        int e = errno;
        if (e == ENOENT || e == ENODEV || e == EACCES || e == EPERM || e == EISDIR || e == ENXIO || e == ENOTDIR) {
            fprintf(stderr, "[SKIP] kvm_smp_net: %s unavailable: %s\n", opt.kvm_dev, strerror(e));
            return EXIT_NO_KVM;
        }
        fprintf(stderr, "kvm_smp_net: open %s: %s\n", opt.kvm_dev, strerror(e));
        return 1;
    }
    struct stat kst;
    if (fstat(vm.kvm, &kst) != 0 || !S_ISCHR(kst.st_mode)) {
        fprintf(stderr, "[SKIP] kvm_smp_net: %s is not a character device\n", opt.kvm_dev);
        close(vm.kvm);
        vm.kvm = -1;
        return EXIT_NO_KVM;
    }
    int api = ioctl(vm.kvm, KVM_GET_API_VERSION, 0);
    if (api < 0 && (errno == ENOTTY || errno == EINVAL)) {
        fprintf(stderr, "[SKIP] kvm_smp_net: %s is not a KVM device: %s\n", opt.kvm_dev, strerror(errno));
        close(vm.kvm);
        vm.kvm = -1;
        return EXIT_NO_KVM;
    }
    if (api != 12 || ioctl(vm.kvm, KVM_CHECK_EXTENSION, KVM_CAP_IRQCHIP) <= 0) {
        fprintf(stderr, "kvm_smp_net: KVM API 12 with KVM_CAP_IRQCHIP required\n");
        close(vm.kvm);
        vm.kvm = -1;
        return 1;
    }
    vm.vm = ioctl(vm.kvm, KVM_CREATE_VM, 0);
    if (vm.vm < 0 || ioctl(vm.vm, KVM_SET_TSS_ADDR, 0xfffbd000ul) != 0) return perror("KVM_CREATE_VM"), 1;
    vm.ram = mmap(NULL, G_RAM_SIZE, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS | MAP_NORESERVE, -1, 0);
    if (vm.ram == MAP_FAILED) return perror("mmap guest RAM"), 1;
    struct kvm_userspace_memory_region region = {0, 0, 0, G_RAM_SIZE, (uint64_t)(uintptr_t)vm.ram};
    if (ioctl(vm.vm, KVM_SET_USER_MEMORY_REGION, &region) != 0) return perror("KVM_SET_USER_MEMORY_REGION"), 1;
    if (ioctl(vm.vm, KVM_CREATE_IRQCHIP, 0) != 0) return perror("KVM_CREATE_IRQCHIP"), 1;
    uint64_t entry = kimg.entry;
    elf_copy(&kimg, vm.ram); /* validated by elf_prepare before /dev/kvm was opened */
    int msz = ioctl(vm.kvm, KVM_GET_VCPU_MMAP_SIZE, 0);
    if (msz < 0) return perror("KVM_GET_VCPU_MMAP_SIZE"), 1;
    if ((size_t)msz < sizeof(struct kvm_run)) return fprintf(stderr, "kvm_smp_net: short vCPU mapping\n"), 1;
    vm.run_size = (size_t)msz;
    vm.ncpu = opt.cpus;
    for (int i = 0; i < vm.ncpu; ++i) {
        vm.vcpu[i] = ioctl(vm.vm, KVM_CREATE_VCPU, i);
        if (vm.vcpu[i] < 0) return perror("KVM_CREATE_VCPU"), 1;
        vm.run[i] = mmap(NULL, vm.run_size, PROT_READ | PROT_WRITE, MAP_SHARED, vm.vcpu[i], 0);
        if (vm.run[i] == MAP_FAILED || set_cpuid(vm.kvm, vm.vcpu[i], i) != 0) return perror("vcpu setup"), 1;
    }
    long khz = ioctl(vm.vcpu[0], KVM_GET_TSC_KHZ, 0);
    if (khz <= 0) return fprintf(stderr, "kvm_smp_net: KVM_GET_TSC_KHZ failed\n"), 1;
    vm.tsc_khz = (uint64_t)khz;
    write_start_info(vm.ncpu);
    if (bsp_regs(entry) != 0) return perror("BSP registers"), 1;
    return 0;
}

/* ---- Device threads ---- */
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
static void *wire_main(void *arg) {
    pin_self(opt.wire_cpu);
    return wire_thread(arg);
}

static void usage(void);
/* Strict decimal integer in [lo, hi]: ASCII digits only (no sign, whitespace or leading zero); anything else
 * (empty, trailing junk, overflow) is a usage error. */
static int opt_int(const char *s, long lo, long hi) {
    long v = 0;
    if (s[0] < '0' || s[0] > '9' || (s[0] == '0' && s[1])) usage();
    for (const char *p = s; *p; ++p) {
        if (*p < '0' || *p > '9' || v > (hi - (*p - '0')) / 10) usage();
        v = v * 10 + (*p - '0');
    }
    if (v < lo) usage();
    return (int)v;
}
/* A path operand: non-empty and not option-like. */
static const char *opt_path(const char *s) {
    if (!s[0] || !strncmp(s, "--", 2)) usage();
    return s;
}
/* "C0,C1,..": 1..MAX_CPUS host CPU numbers below CPU_SETSIZE, no empty entries. */
static void parse_pins(const char *s) {
    char buf[64];
    if (strlen(s) >= sizeof buf) usage();
    strcpy(buf, s);
    int n = 0;
    for (char *save = NULL, *tok = strtok_r(buf, ",", &save); tok; tok = strtok_r(NULL, ",", &save)) {
        if (n >= MAX_CPUS) usage();
        opt.pin[n++] = opt_int(tok, 0, CPU_SETSIZE - 1);
    }
    if (n == 0 || s[0] == ',' || s[strlen(s) - 1] == ',' || strstr(s, ",,")) usage();
}
/* Snapshots a bounded (16 MiB) regular script file completely; NULL on any error. O_NONBLOCK makes a FIFO fail the
 * regular-file check instead of blocking open() until a writer appears, and a short read never runs a truncated
 * script. */
static char *read_text(const char *path, size_t *len) {
    int fd = open(path, O_RDONLY | O_CLOEXEC | O_NONBLOCK);
    struct stat st;
    if (fd < 0) return NULL;
    if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size < 0 || st.st_size > (off_t)(16u << 20)) {
        close(fd);
        return NULL;
    }
    size_t want = (size_t)st.st_size, done = 0;
    char *buf = malloc(want + 1);
    while (buf && done < want) {
        ssize_t n = read(fd, buf + done, want - done);
        if (n < 0 && errno == EINTR) continue;
        if (n <= 0) break;
        done += (size_t)n;
    }
    close(fd);
    if (!buf || done != want) {
        free(buf);
        return NULL;
    }
    *len = want;
    return buf;
}
static void usage(void) {
    fprintf(stderr,
            "Usage: kvm_smp_net --kernel ELF [--cpus 1..4] [--pin C0,C1,..] [--dev-cpu C] [--wire-cpu C]\n"
            "       [--script FILE | --script-text TEXT] [--net-test | --bench-net ITERS]\n"
            "       [--net-mode notify|poll] [--timeout SEC] [--quiet] [--kvm-dev PATH] [--nosmap] [--noumip]\n");
    exit(2);
}
/* Sets a flag option once; a repeated flag is a usage error. */
static void opt_flag(int *flag) {
    if (*flag) usage();
    *flag = 1;
}
/* Every option may appear at most once; values are strict and path operands may not look like options. */
static void parse_args(int argc, char **argv) {
    enum { S_KERNEL, S_CPUS, S_PIN, S_DEV, S_WIRE, S_SCRIPT, S_TEXT, S_BENCH, S_TIMEOUT, S_MODE, S_KVM, S_N };
    int seen[S_N] = {0};
    opt.cpus = 1;
    opt.dev_cpu = opt.wire_cpu = -1;
    opt.timeout = 120;
    opt.kvm_dev = "/dev/kvm";
    for (int i = 0; i < MAX_CPUS; ++i) opt.pin[i] = -1;
    for (int i = 1; i < argc; ++i) {
        const char *a = argv[i], *v = i + 1 < argc ? argv[i + 1] : NULL;
        int slot = !strcmp(a, "--kernel") ? S_KERNEL : !strcmp(a, "--cpus") ? S_CPUS : !strcmp(a, "--pin") ? S_PIN
                   : !strcmp(a, "--dev-cpu") ? S_DEV : !strcmp(a, "--wire-cpu") ? S_WIRE
                   : !strcmp(a, "--script") ? S_SCRIPT : !strcmp(a, "--script-text") ? S_TEXT
                   : !strcmp(a, "--bench-net") ? S_BENCH : !strcmp(a, "--timeout") ? S_TIMEOUT
                   : !strcmp(a, "--net-mode") ? S_MODE : !strcmp(a, "--kvm-dev") ? S_KVM : -1;
        if (!strcmp(a, "--net-test")) opt_flag(&opt.net_test);
        else if (!strcmp(a, "--quiet")) opt_flag(&opt.quiet);
        else if (!strcmp(a, "--nosmap")) opt_flag(&opt.mask_smap);
        else if (!strcmp(a, "--noumip")) opt_flag(&opt.mask_umip);
        else if (slot < 0 || !v || seen[slot]++) usage();
        else {
            ++i;
            switch (slot) {
            case S_KERNEL: opt.kernel = opt_path(v); break;
            case S_CPUS: opt.cpus = opt_int(v, 1, MAX_CPUS); break;
            case S_PIN: parse_pins(v); break;
            case S_DEV: opt.dev_cpu = opt_int(v, 0, CPU_SETSIZE - 1); break;
            case S_WIRE: opt.wire_cpu = opt_int(v, 0, CPU_SETSIZE - 1); break;
            case S_SCRIPT: opt.script_path = opt_path(v); break;
            case S_TEXT: opt.script_text = v; break;
            case S_BENCH: opt.bench_iters = opt_int(v, 1, 1000000); break;
            case S_TIMEOUT: opt.timeout = opt_int(v, 1, 3600); break;
            case S_MODE:
                if (strcmp(v, "notify") && strcmp(v, "poll")) usage();
                opt.poll_mode = !strcmp(v, "poll");
                break;
            default: opt.kvm_dev = opt_path(v); break;
            }
        }
    }
    if (!opt.kernel || opt.cpus < 1 || opt.cpus > MAX_CPUS || opt.timeout < 1 || (seen[S_SCRIPT] && seen[S_TEXT]) ||
        (opt.net_test && seen[S_BENCH]))
        usage();
}

int main(int argc, char **argv) {
    parse_args(argc, argv);
    setvbuf(stdout, NULL, _IOLBF, 0);
    struct sigaction sa;
    memset(&sa, 0, sizeof sa);
    sa.sa_handler = on_kick;
    if (sigaction(SIGUSR1, &sa, NULL) != 0) {
        fprintf(stderr, "kvm_smp_net: sigaction SIGUSR1: %s\n", strerror(errno));
        return 1;
    }
    signal(SIGPIPE, SIG_IGN);
    sigset_t kicks;
    sigemptyset(&kicks);
    sigaddset(&kicks, SIGUSR1);
    int mask_err = pthread_sigmask(SIG_BLOCK, &kicks, NULL);
    if (mask_err) {
        fprintf(stderr, "kvm_smp_net: pthread_sigmask SIGUSR1: %s\n", strerror(mask_err));
        return 1;
    }
    pthread_mutex_init(&com1.lock, NULL);
    com1.quiet = opt.quiet;
    if (opt.script_path) {
        com1.script = read_text(opt.script_path, &com1.script_len);
        if (!com1.script) return fprintf(stderr, "kvm_smp_net: cannot read %s\n", opt.script_path), 1;
    } else if (opt.script_text) {
        com1.script_len = strlen(opt.script_text);
        com1.script = malloc(com1.script_len + 1);
        if (!com1.script) return 1;
        memcpy(com1.script, opt.script_text, com1.script_len);
    } else com1.interactive = 1;
    if (elf_prepare(opt.kernel, &kimg) != 0) return 1;
    int rc = vm_create();
    if (rc) return rc;
    int sv[2];
    if (socketpair(AF_UNIX, SOCK_DGRAM | SOCK_CLOEXEC, 0, sv) != 0) return perror("socketpair"), 1;
    int buf = 4 << 20;
    for (int k = 0; k < 2; ++k) {
        setsockopt(sv[k], SOL_SOCKET, SO_SNDBUF, &buf, sizeof buf);
        setsockopt(sv[k], SOL_SOCKET, SO_RCVBUF, &buf, sizeof buf);
    }
    _Static_assert(G_NET + NET_LEN <= G_RAM_SIZE, "net DMA aperture must fit guest RAM");
    _Static_assert(NET_DMA_OFF == NET_RXD && NET_DMA_OFF % 4096 == 0, "the DMA aperture starts at the first ring");
    vnet_init_net_region(&vnet, vm.ram + G_NET, G_NET, sv[0], opt.poll_mode);
    memset(&wire, 0, sizeof wire);
    wire.fd = sv[1];
    pthread_mutex_init(&wire.lock, NULL);
    pthread_cond_init(&wire.cond, NULL);
    wire.digest = 0xcbf29ce484222325ull;
    if (opt.bench_iters > 0) {
        wire.bench_iters = opt.bench_iters;
        wire.phases_total = 1;
    } else if (opt.net_test) {
        static const char *const ph[3] = {"basic", "revoked", "granted"};
        wire.phases_total = 3;
        for (int k = 0; k < 3; ++k) wire.phase_names[k] = ph[k];
    }
    pthread_t dev, wt;
    if (pthread_create(&dev, NULL, opt.poll_mode ? poll_thread : rx_thread, NULL) != 0 ||
        pthread_create(&wt, NULL, wire_main, &wire) != 0)
        return perror("pthread_create"), 1;
    uint64_t t0 = now_ns();
    if (pthread_barrier_init(&vm.start, NULL, (unsigned)vm.ncpu + 1) != 0) return perror("pthread_barrier_init"), 1;
    for (int i = 0; i < vm.ncpu; ++i)
        if (pthread_create(&vm.thread[i], NULL, vcpu_main, (void *)(intptr_t)i) != 0) return perror("vcpu thread"), 1;
    pthread_barrier_wait(&vm.start);
    while (!atomic_load_explicit(&vm.stop_ready, memory_order_acquire)) {
        usleep(2000);
        if (atomic_load_explicit(&vnet.broken, memory_order_acquire)) vm_finish(1, vnet.err);
        if (now_ns() - t0 > (uint64_t)opt.timeout * 1000000000ull) vm_finish(1, "timeout");
    }
    for (int i = 0; i < vm.ncpu; ++i) pthread_join(vm.thread[i], NULL);
    pthread_mutex_lock(&com1.lock);
    com1_flush_locked(0);
    pthread_mutex_unlock(&com1.lock);
    pthread_mutex_lock(&wire.lock);
    wire.quit = 1;
    pthread_cond_broadcast(&wire.cond);
    pthread_mutex_unlock(&wire.lock);
    pthread_join(wt, NULL);
    pthread_join(dev, NULL);
    int code = atomic_load(&vm.exit_code);
    if (code == 0 && atomic_load_explicit(&vnet.broken, memory_order_acquire)) {
        snprintf(vm.why, sizeof vm.why, "%s", vnet.err);
        code = 1;
    }
    if (code == 0 && (wire.failures || wire.phases_done != wire.phases_total)) {
        snprintf(vm.why, sizeof vm.why, "wire: %d/%d phases, %d failures (%s)", wire.phases_done, wire.phases_total,
                 wire.failures, wire.last_err);
        code = 1;
    }
    fprintf(stderr, "kvm_smp_net: %s (exit %d; tx=%llu rx=%llu rx_drops=%llu notifies=%llu)\n", vm.why, code,
            (unsigned long long)vnet.tx_frames, (unsigned long long)vnet.rx_frames,
            (unsigned long long)__atomic_load_n(&vnet.rx_drops, __ATOMIC_RELAXED), (unsigned long long)vnet.notifies);
    return code;
}
