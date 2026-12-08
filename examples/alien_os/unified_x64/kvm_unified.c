/* kvm_unified: rootless multi-vCPU /dev/kvm VMM for the AlienOS unified kernel (Linux + C11 only).
 *
 * Machine: 64 MiB of RAM, 1..4 vCPUs (one host thread each) on the in-kernel irqchip (KVM_CREATE_IRQCHIP: LAPICs,
 * IOAPIC, PIC), so the guest's INIT-SIPI-SIPI, LAPIC timers, IPIs and IOAPIC routing are all delivered by KVM.
 * The BSP enters through Xen PVH (flat 32-bit protected mode, EBX = hvm_start_info with "cpus=N tsc_khz=K").
 * Devices: polled COM1 (scripted or interactive), shutdown on port 0x604, a virtio-mmio v2 block device at
 * 0xd0001000 backed by --disk (GSI 16) and a virtio-mmio v2 network device at 0xd0000000 on a Unix socketpair
 * (GSI 17) whose host end optionally echoes every frame (--net-echo). Both devices may only touch the DMA
 * aperture [G_DMA, G_DMA + G_DMA_LEN) and complete requests by raising KVM_IRQ_LINE.
 *
 * Usage: kvm_unified --kernel ELF [--cpus N] [--disk FILE] [--net-echo] [--pin C0,C1,..]
 *                    [--script FILE | --script-text TEXT] [--timeout SEC] [--blk-delay-ms MS] [--quiet]
 * Exit 0 after a clean guest poweroff, 1 on any failure, 77 when /dev/kvm is missing or denied. */
#define _GNU_SOURCE
#include <elf.h>
#include <fcntl.h>
#include <inttypes.h>
#include <poll.h>
#include <sched.h>
#include <signal.h>
#include <stdlib.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <time.h>

#include "vmm_virtio.h"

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
    int cpus, pin[MAX_CPUS], net_echo, timeout, quiet, blk_delay_ms;
    const char *kernel, *disk, *script_path, *script_text, *scanout_ppm;
    uint16_t inp_type, inp_code;
    uint32_t inp_val;
    int has_inp_ev;
} Opts;
typedef struct {
    pthread_mutex_t lock;
    char *script;
    size_t script_len, script_pos;
    int interactive, quiet;
    uint8_t lcr, dll, dlm, ier, scr;
    uint64_t eof_since_ns;
    char line[512];
    size_t line_len;
} Com1;
typedef struct {
    int kvm, vm, ncpu;
    int vcpu[MAX_CPUS];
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
    Vdev dev;
    int fd, kick;
    uint64_t sectors;
    pthread_cond_t cond;
} Blk;
typedef struct {
    Vdev dev;
    int fd, have;
    size_t pend_len;
    uint8_t pend[2048];
    uint64_t tx, rx, drops;
} Net;
typedef struct {
    Vdev dev;
    uint64_t res_pa[4];
    uint32_t res_len[4], res_w[4], res_h[4], scanout_res;
    uint32_t scanout[VGPU_W * VGPU_H];
    uint64_t flushes;
} Gpu;
typedef struct {
    Vdev dev;
    uint16_t ev_type, ev_code;
    uint32_t ev_val;
    int pending;
    uint64_t delivered;
} Inp;

static Vm vm;
static Com1 com1;
static Opts opt;
static Blk blk;
static Net net;
static Gpu gpu;
static Inp inp;
static atomic_ullong echoed;

static void on_kick(int sig) { (void)sig; }
static uint64_t now_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (uint64_t)ts.tv_sec * 1000000000ull + (uint64_t)ts.tv_nsec;
}
static void vm_finish(int code, const char *why) {
    if (atomic_exchange(&vm.stop, 1)) return;
    atomic_store(&vm.exit_code, code);
    snprintf(vm.why, sizeof vm.why, "%s", why);
    for (int i = 0; i < vm.ncpu; ++i)
        if (vm.run[i]) vm.run[i]->immediate_exit = 1;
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
        fprintf(stderr, "kvm_unified: cannot pin to CPU %d\n", cpu);
        exit(1);
    }
}

/* ---- ELF64 loader: PT_LOAD by physical address, W^X and overlap checks, PVH entry from the Xen note ---- */
static const char *elf_note_entry(const uint8_t *img, const Elf64_Phdr *ph, uint64_t *entry, int *found) {
    uint64_t end = ph->p_offset + ph->p_filesz;
    for (uint64_t p = ph->p_offset; p < end;) {
        if (end - p < 12) return "truncated ELF note header";
        uint32_t nsz, dsz, type;
        memcpy(&nsz, img + p, 4);
        memcpy(&dsz, img + p + 4, 4);
        memcpy(&type, img + p + 8, 4);
        uint64_t name = p + 12, nspan = ((uint64_t)nsz + 3) & ~3ull, dspan = ((uint64_t)dsz + 3) & ~3ull;
        if (nspan > end - name || dspan > end - name - nspan) return "truncated ELF note payload";
        if (nsz == 4 && !memcmp(img + name, "Xen", 4) && type == 18) {
            uint32_t e;
            if (dsz != sizeof e) return "invalid PVH entry size";
            memcpy(&e, img + name + nspan, sizeof e);
            if (*found && *entry != e) return "conflicting PVH entries";
            *entry = e;
            *found = 1;
        }
        p = name + nspan + dspan;
    }
    return NULL;
}
static const char *elf_load_seg(const uint8_t *img, const Elf64_Phdr *ph, uint64_t lo[], uint64_t hi[], int *n) {
    if (ph->p_filesz > ph->p_memsz) return "PT_LOAD filesz > memsz";
    if ((ph->p_flags & (PF_W | PF_X)) == (PF_W | PF_X)) return "W+X PT_LOAD segment";
    if (!ph->p_memsz) return NULL;
    uint64_t a = ph->p_paddr;
    if (a < 0x1000ull) return "PT_LOAD below page 0x1000";
    if (a >= G_RAM_SIZE || ph->p_memsz > G_RAM_SIZE - a || (a < G_PVH_END && a + ph->p_memsz > G_PVH_INFO) ||
        (a < G_DMA + G_DMA_LEN && a + ph->p_memsz > G_POOL))
        return "PT_LOAD out of kernel RAM or overlaps PVH/pool/DMA";
    for (int j = 0; j < *n; ++j)
        if (a < hi[j] && lo[j] < a + ph->p_memsz) return "overlapping PT_LOAD segments";
    lo[*n] = a;
    hi[(*n)++] = a + ph->p_memsz;
    if (ph->p_filesz) memcpy(vm.ram + a, img + ph->p_offset, ph->p_filesz);
    return NULL;
}
static int load_elf(const char *path, uint64_t *entry) {
    int fd = open(path, O_RDONLY | O_CLOEXEC);
    struct stat st;
    if (fd < 0) return -1;
    if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size < (off_t)sizeof(Elf64_Ehdr)) {
        close(fd);
        return -1;
    }
    uint8_t *img = mmap(NULL, (size_t)st.st_size, PROT_READ, MAP_PRIVATE, fd, 0);
    close(fd);
    if (img == MAP_FAILED) return -1;
    uint64_t size = (uint64_t)st.st_size, lo[64], hi[64], xlo[64], xhi[64];
    const Elf64_Ehdr *eh = (const void *)img;
    const char *bad = NULL;
    if (memcmp(eh->e_ident, ELFMAG, SELFMAG) || eh->e_ident[EI_CLASS] != ELFCLASS64 ||
        eh->e_ident[EI_DATA] != ELFDATA2LSB || eh->e_type != ET_EXEC || eh->e_machine != EM_X86_64 ||
        eh->e_phentsize != sizeof(Elf64_Phdr) || eh->e_phnum == 0 || eh->e_phnum > 64 || eh->e_phoff >= size ||
        eh->e_phnum > (size - eh->e_phoff) / sizeof(Elf64_Phdr))
        bad = "invalid ELF header";
    int n = 0, nx = 0, found = 0;
    *entry = 0;
    for (int i = 0; !bad && i < eh->e_phnum; ++i) {
        Elf64_Phdr ph;
        memcpy(&ph, img + eh->e_phoff + (uint64_t)i * sizeof ph, sizeof ph);
        if (ph.p_offset > size || ph.p_filesz > size - ph.p_offset) bad = "phdr file span out of bounds";
        else if (ph.p_type == PT_INTERP || ph.p_type == PT_DYNAMIC) bad = "unexpected PT_INTERP/PT_DYNAMIC";
        else if (ph.p_type == PT_LOAD && !(bad = elf_load_seg(img, &ph, lo, hi, &n)) && (ph.p_flags & PF_X) &&
                 ph.p_filesz) {
            xlo[nx] = ph.p_paddr;
            xhi[nx++] = ph.p_paddr + ph.p_filesz;
        } else if (ph.p_type == PT_NOTE) bad = elf_note_entry(img, &ph, entry, &found);
    }
    munmap(img, (size_t)size);
    int covered = 0;
    for (int j = 0; j < nx; ++j) covered |= *entry >= xlo[j] && *entry < xhi[j];
    if (!bad && !found) bad = "missing PVH entry note";
    if (!bad && !covered) bad = "PVH entry not executable";
    if (!bad) return 0;
    fprintf(stderr, "kvm_unified: bad ELF: %s\n", bad);
    return -1;
}
static void write_start_info(int cpus) {
    struct hvm_memmap_entry map[3] = {
        {0, G_RAM_SIZE, 1, 0}, {G_VNET_MMIO, 0x2000, 2, 0}, {0xfec00000ull, 0x1400000ull, 2, 0}};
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
static void com1_flush_locked(int nl) {
    if (!com1.quiet && (com1.line_len > 0 || nl)) {
        flockfile(stdout);
        if (com1.line_len) fwrite(com1.line, 1, com1.line_len, stdout);
        if (nl) fputc('\n', stdout);
        fflush(stdout);
        funlockfile(stdout);
    }
    com1.line_len = 0;
}
static void com1_out(uint8_t ch) {
    if (ch == '\n') com1_flush_locked(1);
    else {
        if (com1.line_len + 1 >= sizeof com1.line) com1_flush_locked(0);
        com1.line[com1.line_len++] = (char)ch;
        if (com1.interactive && com1.line_len == 4 && !memcmp(com1.line, "os> ", 4)) com1_flush_locked(0);
    }
}
static int com1_rx_ready(void) {
    if (com1.script_pos < com1.script_len) return 1;
    if (!com1.interactive) return 0;
    struct pollfd p = {STDIN_FILENO, POLLIN, 0};
    char buf[256];
    ssize_t n = poll(&p, 1, 0) > 0 ? read(STDIN_FILENO, buf, sizeof buf) : 0;
    if (n <= 0) return 0;
    char *s = realloc(com1.script, com1.script_len + (size_t)n);
    if (!s) return 0;
    com1.script = s;
    memcpy(s + com1.script_len, buf, (size_t)n);
    com1.script_len += (size_t)n;
    return 1;
}
static uint8_t com1_in(unsigned reg, int dlab, int *eof, int *idle) {
    if (reg == 0 && !dlab) return com1_rx_ready() ? (uint8_t)com1.script[com1.script_pos++] : 0;
    if (reg == 5) {
        int ready = com1_rx_ready();
        if (ready || com1.interactive) com1.eof_since_ns = 0;
        else if (!com1.eof_since_ns) com1.eof_since_ns = now_ns();
        else if (now_ns() - com1.eof_since_ns > 3000000000ull) *eof = 1;
        if (!ready && com1.interactive) *idle = 1;
        return (uint8_t)(0x60 | ready);
    }
    return reg == 3 ? com1.lcr : reg == 7 ? com1.scr : 0;
}
static int com1_io(uint16_t port, int out, uint8_t *data, uint32_t size, uint32_t count) {
    unsigned reg = port - 0x3f8u;
    int eof = 0, idle = 0;
    pthread_mutex_lock(&com1.lock);
    for (uint32_t i = 0; i < count && !eof; ++i) {
        uint8_t *d = data + (size_t)i * size;
        int dlab = (com1.lcr & 0x80) != 0;
        if (!out) {
            uint8_t v = com1_in(reg, dlab, &eof, &idle);
            memset(d, 0, size);
            d[0] = v;
        } else if (reg == 0 && !dlab) com1_out(d[0]);
        else if (reg == 0) com1.dll = d[0];
        else if (reg == 1) dlab ? (void)(com1.dlm = d[0]) : (void)(com1.ier = d[0]);
        else if (reg == 3) com1.lcr = d[0];
        else if (reg == 7) com1.scr = d[0];
    }
    pthread_mutex_unlock(&com1.lock);
    if (idle) usleep(200);
    return eof ? -1 : 0;
}

/* ---- Block device: requests run on an I/O thread so completion is a genuinely asynchronous interrupt ---- */
static uint8_t blk_one(Blk *b, Vq *q, int head, uint32_t *used_len) {
    uint64_t addr[4];
    uint32_t len[4];
    uint16_t fl[4], next;
    int n = 0;
    for (uint32_t i = (uint32_t)head;; i = next) {
        if (n == 4 || vd_desc(&b->dev, q, i, &addr[n], &len[n], &fl[n], &next) != 0) return 0xff;
        if (!(fl[n++] & VD_DESC_NEXT)) break;
    }
    uint8_t *hdr = n >= 3 && len[0] >= 16 && !(fl[0] & VD_DESC_WRITE) ? vd_gpa(&b->dev, addr[0], 16) : NULL;
    uint8_t *status = (fl[n - 1] & VD_DESC_WRITE) && len[n - 1] >= 1 ? vd_gpa(&b->dev, addr[n - 1], 1) : NULL;
    if (!hdr || !status) return 0xff;
    uint32_t type;
    uint64_t sector, total = 0;
    memcpy(&type, hdr, 4);
    memcpy(&sector, hdr + 8, 8);
    uint8_t st = (type == 0 || type == 1) ? 0 : 2;
    for (int k = 1; k < n - 1 && st == 0; ++k) {
        uint8_t *p = vd_gpa(&b->dev, addr[k], len[k]);
        int want_write = type == 0;
        if (!p || (len[k] & 511) || len[k] > (1u << 20) || ((fl[k] & VD_DESC_WRITE) != 0) != want_write) return 0xff;
        uint64_t off = sector * 512 + total;
        if (sector > b->sectors || off + len[k] > b->sectors * 512) st = 1;
        else if ((type == 0 ? pread(b->fd, p, len[k], (off_t)off) : pwrite(b->fd, p, len[k], (off_t)off)) != (ssize_t)len[k])
            st = 1;
        total += len[k];
    }
    *status = st;
    *used_len = (uint32_t)((type == 0 ? total : 0) + 1);
    b->dev.bytes += total;
    return st;
}
static void blk_notify(Vdev *v, unsigned q) {
    (void)q;
    Blk *b = (Blk *)v;
    b->kick = 1;
    pthread_cond_signal(&b->cond);
}
static void *blk_thread(void *arg) {
    (void)arg;
    pthread_mutex_lock(&blk.dev.lock);
    while (!atomic_load(&vm.stop)) {
        if (!blk.kick) {
            struct timespec ts;
            clock_gettime(CLOCK_REALTIME, &ts);
            ts.tv_nsec += 50000000;
            if (ts.tv_nsec >= 1000000000) ts.tv_sec += 1, ts.tv_nsec -= 1000000000;
            pthread_cond_timedwait(&blk.cond, &blk.dev.lock, &ts);
            continue;
        }
        blk.kick = 0;
        if (opt.blk_delay_ms > 0) { /* test knob: hold completions back to widen kernel-sleep races */
            pthread_mutex_unlock(&blk.dev.lock);
            usleep((useconds_t)opt.blk_delay_ms * 1000);
            pthread_mutex_lock(&blk.dev.lock);
        }
        int done = 0, head;
        while (vd_live(&blk.dev, 0) && (head = vd_pop(&blk.dev, &blk.dev.q[0])) >= 0) {
            uint32_t ul = 0;
            if (blk_one(&blk, &blk.dev.q[0], head, &ul) == 0xff) {
                vd_fail(&blk.dev, "malformed block request");
                break;
            }
            vd_push_used(&blk.dev, &blk.dev.q[0], (uint32_t)head, ul);
            ++blk.dev.requests;
            ++done;
        }
        if (done) vd_interrupt(&blk.dev);
    }
    pthread_mutex_unlock(&blk.dev.lock);
    return NULL;
}

/* ---- Network device ---- */
static int net_deliver(Net *n) {
    if (!n->have || !vd_live(&n->dev, 0)) return 0;
    Vq *q = &n->dev.q[0];
    int head = vd_pop(&n->dev, q);
    if (head < 0) return 0;
    uint64_t a;
    uint32_t l;
    uint16_t fl, nx;
    uint8_t *dst = NULL;
    if (vd_desc(&n->dev, q, (uint32_t)head, &a, &l, &fl, &nx) == 0 && fl == VD_DESC_WRITE &&
        l >= VIRTIO_NET_HDR_SIZE + n->pend_len)
        dst = vd_gpa(&n->dev, a, l);
    if (!dst) {
        vd_fail(&n->dev, "bad receive buffer");
        return 0;
    }
    memset(dst, 0, VIRTIO_NET_HDR_SIZE);
    dst[10] = 1;
    memcpy(dst + VIRTIO_NET_HDR_SIZE, n->pend, n->pend_len);
    vd_push_used(&n->dev, q, (uint32_t)head, (uint32_t)(VIRTIO_NET_HDR_SIZE + n->pend_len));
    n->have = 0;
    ++n->rx;
    vd_interrupt(&n->dev);
    return 1;
}
static void net_tx(Net *n) {
    Vq *q = &n->dev.q[1];
    int head, sent = 0;
    while ((head = vd_pop(&n->dev, q)) >= 0) {
        uint8_t buf[VIRTIO_NET_HDR_SIZE + VD_FRAME_MAX];
        size_t total = 0;
        uint64_t a;
        uint32_t l;
        uint16_t fl, nx = (uint16_t)head;
        for (int k = 0;; ++k) {
            uint8_t *src;
            if (k == 4 || vd_desc(&n->dev, q, nx, &a, &l, &fl, &nx) != 0 || (fl & VD_DESC_WRITE) ||
                l > sizeof buf - total || !(src = vd_gpa(&n->dev, a, l))) {
                vd_fail(&n->dev, "bad transmit descriptor");
                return;
            }
            memcpy(buf + total, src, l);
            total += l;
            if (!(fl & VD_DESC_NEXT)) break;
        }
        if (total < VIRTIO_NET_HDR_SIZE + 14) {
            vd_fail(&n->dev, "runt transmit frame");
            return;
        }
        if (send(n->fd, buf + VIRTIO_NET_HDR_SIZE, total - VIRTIO_NET_HDR_SIZE, MSG_DONTWAIT) < 0) ++n->drops;
        vd_push_used(&n->dev, q, (uint32_t)head, 0);
        ++n->tx;
        ++sent;
    }
    if (sent) vd_interrupt(&n->dev);
}
static void net_notify(Vdev *v, unsigned q) {
    Net *n = (Net *)v;
    if (q == 1) net_tx(n);
    else net_deliver(n);
}
static void net_reset(Vdev *v) { ((Net *)v)->have = 0; }
static void *net_rx_thread(void *arg) {
    (void)arg;
    while (!atomic_load(&vm.stop)) {
        struct pollfd p = {net.fd, POLLIN, 0};
        pthread_mutex_lock(&net.dev.lock);
        int have = net.have;
        if (have) net_deliver(&net);
        have = net.have;
        pthread_mutex_unlock(&net.dev.lock);
        if (have) {
            usleep(200);
            continue;
        }
        if (poll(&p, 1, 20) <= 0) continue;
        uint8_t f[2048];
        ssize_t r = recv(net.fd, f, sizeof f, MSG_DONTWAIT);
        if (r <= 0 || (size_t)r > VD_FRAME_MAX) continue;
        pthread_mutex_lock(&net.dev.lock);
        memcpy(net.pend, f, (size_t)r);
        net.pend_len = (size_t)r;
        net.have = 1;
        net_deliver(&net);
        pthread_mutex_unlock(&net.dev.lock);
    }
    return NULL;
}
/* Host end of the wire: echo every frame back with the Ethernet addresses swapped. */
static void *echo_thread(void *arg) {
    int fd = (int)(intptr_t)arg;
    while (!atomic_load(&vm.stop)) {
        struct pollfd p = {fd, POLLIN, 0};
        if (poll(&p, 1, 20) <= 0) continue;
        uint8_t f[2048], t[6];
        ssize_t r = recv(fd, f, sizeof f, MSG_DONTWAIT);
        if (r < 14 || !opt.net_echo) continue;
        memcpy(t, f, 6);
        memcpy(f, f + 6, 6);
        memcpy(f + 6, t, 6);
        if (send(fd, f, (size_t)r, MSG_DONTWAIT) == r) atomic_fetch_add(&echoed, 1);
    }
    return NULL;
}
static void gpu_write_ppm(const char *path, const uint32_t *px) {
    FILE *f = fopen(path, "wb");
    if (!f) return;
    fprintf(f, "P6\n%u %u\n255\n", VGPU_W, VGPU_H);
    for (uint32_t i = 0; i < VGPU_W * VGPU_H; ++i) {
        uint8_t rgb[3] = {(uint8_t)(px[i] >> 16), (uint8_t)(px[i] >> 8), (uint8_t)(px[i])};
        fwrite(rgb, 1, 3, f);
    }
    fclose(f);
}

static void gpu_notify(Vdev *v, unsigned qi) {
    Gpu *g = (Gpu *)v;
    if (qi != 0) return;
    Vq *q = &v->q[0];
    int head, done = 0;
    while ((head = vd_pop(v, q)) >= 0) {
        uint64_t ca, ra;
        uint32_t cl, rl;
        uint16_t cf, cn, rf, rn;
        if (vd_desc(v, q, (uint32_t)head, &ca, &cl, &cf, &cn) != 0 || !(cf & VD_DESC_NEXT) || (cf & VD_DESC_WRITE) ||
            vd_desc(v, q, cn, &ra, &rl, &rf, &rn) != 0 || (rf & VD_DESC_NEXT) || !(rf & VD_DESC_WRITE) ||
            cl < 24 || rl < 24) {
            vd_fail(v, "bad virtio-gpu descriptor chain");
            return;
        }
        uint8_t *cmd = vd_gpa(v, ca, cl), *resp = vd_gpa(v, ra, rl);
        if (!cmd || !resp) {
            vd_fail(v, "virtio-gpu descriptor out of DMA aperture");
            return;
        }
        memset(resp, 0, rl);
        uint32_t ty = 0, rtype = VGPU_RESP_OK_NODATA, used = 24;
        memcpy(&ty, cmd, 4);
        if (ty == VGPU_CMD_GET_DISPLAY_INFO) {
            /* Standard virtio_gpu_resp_display_info = 24-byte header + 16 x 24-byte pmodes = 408 bytes. */
            if (rl >= 408) {
                rtype = VGPU_RESP_OK_DISPLAY_INFO;
                uint32_t w = VGPU_W, h = VGPU_H, en = 1;
                memcpy(resp + 32, &w, 4);
                memcpy(resp + 36, &h, 4);
                memcpy(resp + 40, &en, 4);
                used = 408;
            } else {
                rtype = VGPU_RESP_ERR_INVALID_PARAMETER;
            }
        } else if (ty == VGPU_CMD_RESOURCE_CREATE_2D && cl >= 40) {
            uint32_t rid, w, h;
            memcpy(&rid, cmd + 24, 4);
            memcpy(&w, cmd + 32, 4);
            memcpy(&h, cmd + 36, 4);
            if (rid >= 1 && rid < 4 && w <= VGPU_W && h <= VGPU_H) {
                g->res_w[rid] = w;
                g->res_h[rid] = h;
            } else rtype = VGPU_RESP_ERR_INVALID_PARAMETER;
        } else if (ty == VGPU_CMD_RESOURCE_ATTACH_BACKING && cl >= 48) {
            uint32_t rid, nent, blen;
            uint64_t bpa;
            memcpy(&rid, cmd + 24, 4);
            memcpy(&nent, cmd + 28, 4);
            memcpy(&bpa, cmd + 32, 8);
            memcpy(&blen, cmd + 40, 4);
            if (rid >= 1 && rid < 4 && nent == 1 && vd_gpa(v, bpa, blen)) {
                g->res_pa[rid] = bpa;
                g->res_len[rid] = blen;
            } else rtype = VGPU_RESP_ERR_INVALID_PARAMETER;
        } else if (ty == VGPU_CMD_SET_SCANOUT && cl >= 48) {
            uint32_t rid;
            memcpy(&rid, cmd + 44, 4);
            if (rid < 4) g->scanout_res = rid;
            else rtype = VGPU_RESP_ERR_INVALID_PARAMETER;
        } else if (ty == VGPU_CMD_TRANSFER_TO_HOST_2D && cl >= 56) {
            uint32_t rx, ry, rw, rh, rid;
            memcpy(&rx, cmd + 24, 4);
            memcpy(&ry, cmd + 28, 4);
            memcpy(&rw, cmd + 32, 4);
            memcpy(&rh, cmd + 36, 4);
            memcpy(&rid, cmd + 48, 4);
            uint64_t need = (rid >= 1 && rid < 4) ? (uint64_t)g->res_w[rid] * g->res_h[rid] * 4ull : 0ull;
            uint8_t *src = (rid >= 1 && rid < 4 && need > 0 && g->res_pa[rid] && g->res_len[rid] >= need)
                               ? vd_gpa(v, g->res_pa[rid], need)
                               : NULL;
            if (!src || rw == 0 || rh == 0 || rx >= g->res_w[rid] || rw > g->res_w[rid] - rx ||
                ry >= g->res_h[rid] || rh > g->res_h[rid] - ry) {
                rtype = VGPU_RESP_ERR_INVALID_PARAMETER;
            } else if (rid == VGPU_RES_CLIENT) {
                /* Enforce kernel overlay isolation: client resource may never overwrite rows >= VGPU_CLIENT_H. */
                uint32_t max_y = ry + rh > VGPU_CLIENT_H ? VGPU_CLIENT_H : ry + rh;
                for (uint32_t y = ry; y < max_y; ++y)
                    memcpy(g->scanout + y * VGPU_W + rx, src + (y * g->res_w[rid] + rx) * 4, rw * 4);
            } else if (rid == VGPU_RES_OVERLAY) {
                uint32_t max_y = ry + rh > VGPU_OVL_H ? VGPU_OVL_H : ry + rh;
                for (uint32_t y = ry; y < max_y; ++y)
                    memcpy(g->scanout + (VGPU_CLIENT_H + y) * VGPU_W + rx, src + (y * g->res_w[rid] + rx) * 4, rw * 4);
            }
        } else if (ty == VGPU_CMD_RESOURCE_FLUSH && cl >= 48) {
            ++g->flushes;
            if (opt.scanout_ppm) gpu_write_ppm(opt.scanout_ppm, g->scanout);
        } else {
            rtype = VGPU_RESP_ERR_INVALID_PARAMETER;
        }
        memcpy(resp, &rtype, 4);
        vd_push_used(v, q, (uint32_t)head, used);
        ++v->requests;
        ++done;
    }
    if (done) vd_interrupt(v);
}

static void gpu_reset(Vdev *v) {
    Gpu *g = (Gpu *)v;
    memset(g->res_pa, 0, sizeof g->res_pa);
    memset(g->res_len, 0, sizeof g->res_len);
    memset(g->res_w, 0, sizeof g->res_w);
    memset(g->res_h, 0, sizeof g->res_h);
    g->scanout_res = 0;
    memset(g->scanout, 0, sizeof g->scanout);
}

static void inp_deliver(Inp *in) {
    if (!in->pending || !vd_live(&in->dev, 0)) return;
    Vq *q = &in->dev.q[0];
    int head = vd_pop(&in->dev, q);
    if (head < 0) return;
    uint64_t a;
    uint32_t l;
    uint16_t fl, nx;
    uint8_t *dst = NULL;
    if (vd_desc(&in->dev, q, (uint32_t)head, &a, &l, &fl, &nx) == 0 && fl == VD_DESC_WRITE && l >= 8)
        dst = vd_gpa(&in->dev, a, 8);
    if (!dst) {
        vd_fail(&in->dev, "bad virtio-input descriptor");
        return;
    }
    memcpy(dst, &in->ev_type, 2);
    memcpy(dst + 2, &in->ev_code, 2);
    memcpy(dst + 4, &in->ev_val, 4);
    in->pending = 0;
    ++in->delivered;
    vd_push_used(&in->dev, q, (uint32_t)head, 8);
    vd_interrupt(&in->dev);
}
static void inp_notify(Vdev *v, unsigned qi) {
    if (qi == 0) inp_deliver((Inp *)v);
}
static void inp_reset(Vdev *v) { ((Inp *)v)->pending = 1; }

static void vdev_setup(Vdev *v, const char *name, uint32_t id, uint32_t nq, int gsi) {
    pthread_mutex_init(&v->lock, NULL);
    v->name = name;
    v->device_id = id;
    v->nq = nq;
    v->ram = vm.ram;
    v->dma_lo = G_DMA;
    v->dma_hi = G_DMA + G_DMA_LEN;
    v->vmfd = vm.vm;
    v->gsi = gsi;
}

/* ---- vCPUs ---- */
static void dump_vcpu(int i, const char *why) {
    struct kvm_regs r;
    struct kvm_sregs s;
    memset(&r, 0, sizeof r);
    memset(&s, 0, sizeof s);
    ioctl(vm.vcpu[i], KVM_GET_REGS, &r);
    ioctl(vm.vcpu[i], KVM_GET_SREGS, &s);
    fprintf(stderr, "kvm_unified: vcpu %d %s rip=%#llx rsp=%#llx cr2=%#llx cr3=%#llx cr4=%#llx\n", i, why,
            (unsigned long long)r.rip, (unsigned long long)r.rsp, (unsigned long long)s.cr2,
            (unsigned long long)s.cr3, (unsigned long long)s.cr4);
    if (r.rsp >= 0x1000 && r.rsp + 64 <= G_RAM_SIZE) {
        uint64_t w[8];
        memcpy(w, vm.ram + r.rsp, sizeof w);
        fprintf(stderr, "kvm_unified:   stack %#llx %#llx %#llx %#llx %#llx %#llx\n", (unsigned long long)w[0],
                (unsigned long long)w[1], (unsigned long long)w[2], (unsigned long long)w[3],
                (unsigned long long)w[4], (unsigned long long)w[5]);
    }
}
static int handle_io(int i) {
    struct kvm_run *run = vm.run[i];
    uint32_t size = run->io.size, count = run->io.count;
    uint64_t total = (uint64_t)size * count;
    if ((size != 1 && size != 2 && size != 4) || count == 0 || run->io.data_offset < sizeof *run ||
        run->io.data_offset > vm.run_size || total > vm.run_size - run->io.data_offset) {
        vm_finish(1, "invalid KVM_EXIT_IO");
        return -1;
    }
    uint8_t *data = (uint8_t *)run + run->io.data_offset;
    uint16_t port = run->io.port;
    int out = run->io.direction == KVM_EXIT_IO_OUT;
    if (port == G_SHUTDOWN_PORT && out && size == 2 && count == 1) {
        uint16_t v;
        memcpy(&v, data, 2);
        if (v == 0x2000) vm_finish(0, "guest poweroff");
        else vm_finish(1, v == G_SHUTDOWN_NMI ? "guest halted on NMI" : "guest reported failure");
        return 0;
    }
    if (port >= 0x3f8 && port <= 0x3ff) {
        if (com1_io(port, out, data, size, count) != 0) vm_finish(1, "script ended while the guest waited for input");
        return 0;
    }
    if (!out) memset(data, 0xff, (size_t)total);
    return 0;
}
static int handle_mmio(int i) {
    struct kvm_run *run = vm.run[i];
    uint64_t a = run->mmio.phys_addr;
    Vdev *v = NULL;
    uint64_t base = 0;
    if (a >= G_VBLK_MMIO && a < G_VBLK_MMIO + G_VDEV_MMIO_SIZE) { v = &blk.dev; base = G_VBLK_MMIO; }
    else if (a >= G_VNET_MMIO && a < G_VNET_MMIO + G_VDEV_MMIO_SIZE) { v = &net.dev; base = G_VNET_MMIO; }
    else if (a >= G_VGPU_MMIO && a < G_VGPU_MMIO + G_VDEV_MMIO_SIZE) { v = &gpu.dev; base = G_VGPU_MMIO; }
    else if (a >= G_VINP_MMIO && a < G_VINP_MMIO + G_VDEV_MMIO_SIZE) { v = &inp.dev; base = G_VINP_MMIO; }
    if (v && v->device_id && vd_mmio(v, a - base, run->mmio.is_write, run->mmio.data, run->mmio.len) == 0) return 0;
    if (v && !v->device_id && !run->mmio.is_write) { /* absent device: reads as zero */
        memset(run->mmio.data, 0, sizeof run->mmio.data);
        return 0;
    }
    dump_vcpu(i, "bad MMIO access");
    fprintf(stderr, "kvm_unified: MMIO %s at %#llx len=%u\n", run->mmio.is_write ? "write" : "read",
            (unsigned long long)a, run->mmio.len);
    vm_finish(1, "unhandled or invalid MMIO access");
    return -1;
}
static void *vcpu_main(void *arg) {
    int i = (int)(intptr_t)arg;
    pin_self(opt.pin[i]);
    sigset_t kicks;
    sigemptyset(&kicks);
    sigaddset(&kicks, SIGUSR1);
    pthread_sigmask(SIG_UNBLOCK, &kicks, NULL);
    pthread_barrier_wait(&vm.start);
    while (!atomic_load(&vm.stop)) {
        if (ioctl(vm.vcpu[i], KVM_RUN, 0) < 0) {
            if (errno == EINTR || errno == EAGAIN) continue;
            fprintf(stderr, "kvm_unified: vcpu %d KVM_RUN: %s\n", i, strerror(errno));
            vm_finish(1, "KVM_RUN failed");
            break;
        }
        struct kvm_run *run = vm.run[i];
        switch (run->exit_reason) {
        case KVM_EXIT_IO: handle_io(i); break;
        case KVM_EXIT_MMIO: handle_mmio(i); break;
        case KVM_EXIT_INTR: break;
        case KVM_EXIT_SHUTDOWN:
            dump_vcpu(i, "triple fault");
            vm_finish(1, "guest triple fault");
            break;
        default:
            dump_vcpu(i, "unexpected exit");
            fprintf(stderr, "kvm_unified: exit reason %u\n", run->exit_reason);
            vm_finish(1, "unexpected KVM exit");
            break;
        }
    }
    return NULL;
}
static int set_cpuid(int vcpu, int id) {
    uint32_t nent = 256;
    for (int attempt = 0; attempt < 4; ++attempt, nent *= 2) {
        struct kvm_cpuid2 *c = calloc(1, sizeof *c + nent * sizeof(struct kvm_cpuid_entry2));
        if (!c) return -1;
        c->nent = nent;
        if (ioctl(vm.kvm, KVM_GET_SUPPORTED_CPUID, c) == 0) {
            for (uint32_t k = 0; k < c->nent; ++k) {
                struct kvm_cpuid_entry2 *e = &c->entries[k];
                if (e->function == 1) e->ebx = (e->ebx & 0x00ffffffu) | ((uint32_t)id << 24);
                if (e->function == 0xb || e->function == 0x1f) e->edx = (uint32_t)id;
            }
            int rc = ioctl(vcpu, KVM_SET_CPUID2, c);
            free(c);
            return rc;
        }
        int err = errno;
        free(c);
        if (err != E2BIG) return -1;
    }
    return -1;
}
static void flat32(struct kvm_segment *s, uint16_t sel, uint8_t type) {
    memset(s, 0, sizeof *s);
    s->limit = 0xffffffff;
    s->selector = sel;
    s->type = type;
    s->present = s->db = s->s = s->g = 1;
}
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
    vm.kvm = open("/dev/kvm", O_RDWR | O_CLOEXEC);
    if (vm.kvm < 0) {
        int e = errno;
        fprintf(stderr, "[SKIP] kvm_unified: /dev/kvm unavailable: %s\n", strerror(e));
        return (e == ENOENT || e == ENODEV || e == EACCES || e == EPERM) ? EXIT_NO_KVM : 1;
    }
    if (ioctl(vm.kvm, KVM_GET_API_VERSION, 0) != 12 || ioctl(vm.kvm, KVM_CHECK_EXTENSION, KVM_CAP_IRQCHIP) <= 0)
        return fprintf(stderr, "kvm_unified: KVM API 12 with KVM_CAP_IRQCHIP required\n"), 1;
    vm.vm = ioctl(vm.kvm, KVM_CREATE_VM, 0);
    if (vm.vm < 0 || ioctl(vm.vm, KVM_SET_TSS_ADDR, 0xfffbd000ul) != 0) return perror("KVM_CREATE_VM"), 1;
    vm.ram = mmap(NULL, G_RAM_SIZE, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS | MAP_NORESERVE, -1, 0);
    if (vm.ram == MAP_FAILED) return perror("mmap guest RAM"), 1;
    struct kvm_userspace_memory_region region = {0, 0, 0, G_RAM_SIZE, (uint64_t)(uintptr_t)vm.ram};
    if (ioctl(vm.vm, KVM_SET_USER_MEMORY_REGION, &region) != 0) return perror("KVM_SET_USER_MEMORY_REGION"), 1;
    if (ioctl(vm.vm, KVM_CREATE_IRQCHIP, 0) != 0) return perror("KVM_CREATE_IRQCHIP"), 1;
    uint64_t entry;
    if (load_elf(opt.kernel, &entry) != 0)
        return fprintf(stderr, "kvm_unified: cannot load PVH ELF kernel %s\n", opt.kernel), 1;
    int msz = ioctl(vm.kvm, KVM_GET_VCPU_MMAP_SIZE, 0);
    if (msz < (int)sizeof(struct kvm_run)) return fprintf(stderr, "kvm_unified: bad vCPU mapping size\n"), 1;
    vm.run_size = (size_t)msz;
    vm.ncpu = opt.cpus;
    for (int i = 0; i < vm.ncpu; ++i) {
        vm.vcpu[i] = ioctl(vm.vm, KVM_CREATE_VCPU, i);
        if (vm.vcpu[i] < 0) return perror("KVM_CREATE_VCPU"), 1;
        vm.run[i] = mmap(NULL, vm.run_size, PROT_READ | PROT_WRITE, MAP_SHARED, vm.vcpu[i], 0);
        if (vm.run[i] == MAP_FAILED || set_cpuid(vm.vcpu[i], i) != 0) return perror("vcpu setup"), 1;
    }
    long khz = ioctl(vm.vcpu[0], KVM_GET_TSC_KHZ, 0);
    if (khz <= 0) return fprintf(stderr, "kvm_unified: KVM_GET_TSC_KHZ failed\n"), 1;
    vm.tsc_khz = (uint64_t)khz;
    write_start_info(vm.ncpu);
    if (bsp_regs(entry) != 0) return perror("BSP registers"), 1;
    return 0;
}

static char *read_text(const char *path, size_t *len) {
    FILE *f = fopen(path, "rb");
    if (!f) return NULL;
    char *buf = NULL;
    size_t cap = 0;
    *len = 0;
    for (;;) {
        if (*len + 4096 > cap) {
            char *nb = realloc(buf, cap = cap * 2 + 8192);
            if (!nb) break;
            buf = nb;
        }
        size_t n = fread(buf + *len, 1, 4096, f);
        *len += n;
        if (n < 4096) break;
    }
    fclose(f);
    return buf;
}
static void usage(void) {
    fprintf(stderr, "usage: kvm_unified --kernel ELF [--cpus 1..4] [--disk FILE] [--net-echo] [--pin C0,C1,..]\n"
                    "       [--script FILE | --script-text TEXT] [--timeout SEC] [--blk-delay-ms MS] [--quiet]\n");
    exit(2);
}
static void parse_args(int argc, char **argv) {
    opt.cpus = 1;
    opt.timeout = 120;
    for (int i = 0; i < MAX_CPUS; ++i) opt.pin[i] = -1;
    for (int i = 1; i < argc; ++i) {
        const char *a = argv[i], *v = i + 1 < argc ? argv[i + 1] : NULL;
        if (!strcmp(a, "--net-echo")) opt.net_echo = 1;
        else if (!strcmp(a, "--quiet")) opt.quiet = 1;
        else if (!v) usage();
        else if (!strcmp(a, "--kernel")) opt.kernel = v, ++i;
        else if (!strcmp(a, "--cpus")) opt.cpus = atoi(v), ++i;
        else if (!strcmp(a, "--disk")) opt.disk = v, ++i;
        else if (!strcmp(a, "--script")) opt.script_path = v, ++i;
        else if (!strcmp(a, "--script-text")) opt.script_text = v, ++i;
        else if (!strcmp(a, "--timeout")) opt.timeout = atoi(v), ++i;
        else if (!strcmp(a, "--blk-delay-ms")) opt.blk_delay_ms = atoi(v), ++i;
        else if (!strcmp(a, "--scanout-ppm")) opt.scanout_ppm = v, ++i;
        else if (!strcmp(a, "--input-event")) {
            unsigned et = 1, ec = 28, ev = 1;
            if (sscanf(v, "%u:%u:%u", &et, &ec, &ev) != 3) usage();
            opt.inp_type = (uint16_t)et;
            opt.inp_code = (uint16_t)ec;
            opt.inp_val = ev;
            opt.has_inp_ev = 1;
            ++i;
        } else if (!strcmp(a, "--pin")) {
            const char *s = v;
            for (int k = 0; k < MAX_CPUS && *s; ++k) {
                opt.pin[k] = atoi(s);
                while (*s && *s != ',') ++s;
                if (*s == ',') ++s;
            }
            ++i;
        } else usage();
    }
    if (!opt.kernel || opt.cpus < 1 || opt.cpus > MAX_CPUS || opt.timeout < 1 || opt.blk_delay_ms < 0 || opt.blk_delay_ms > 5000) usage();
}
static int devices_create(int sv[2]) {
    if (opt.disk) {
        blk.fd = open(opt.disk, O_RDWR | O_CLOEXEC);
        struct stat st;
        if (blk.fd < 0 || fstat(blk.fd, &st) != 0 || st.st_size < 512)
            return fprintf(stderr, "kvm_unified: cannot open disk %s\n", opt.disk), -1;
        blk.sectors = (uint64_t)st.st_size / 512;
        vdev_setup(&blk.dev, "virtio-blk", 2, 1, GSI_BLK);
        memcpy(blk.dev.config, &blk.sectors, 8);
        blk.dev.notify = blk_notify;
        pthread_cond_init(&blk.cond, NULL);
    }
    if (socketpair(AF_UNIX, SOCK_DGRAM | SOCK_CLOEXEC, 0, sv) != 0) return perror("socketpair"), -1;
    net.fd = sv[0];
    vdev_setup(&net.dev, "virtio-net", 1, 2, GSI_NET);
    static const uint8_t mac[6] = {GUEST_MAC_BYTES};
    memcpy(net.dev.config, mac, 6);
    net.dev.notify = net_notify;
    net.dev.reset = net_reset;
    vdev_setup(&gpu.dev, "virtio-gpu", 16, 1, GSI_GPU);
    gpu.dev.notify = gpu_notify;
    gpu.dev.reset = gpu_reset;
    vdev_setup(&inp.dev, "virtio-input", 18, 1, GSI_INP);
    inp.ev_type = opt.has_inp_ev ? opt.inp_type : 1u;
    inp.ev_code = opt.has_inp_ev ? opt.inp_code : 28u;
    inp.ev_val = opt.has_inp_ev ? opt.inp_val : 1u;
    inp.pending = 1;
    inp.dev.notify = inp_notify;
    inp.dev.reset = inp_reset;
    return 0;
}

int main(int argc, char **argv) {
    parse_args(argc, argv);
    setvbuf(stdout, NULL, _IOLBF, 0);
    struct sigaction sa;
    memset(&sa, 0, sizeof sa);
    sa.sa_handler = on_kick;
    sigaction(SIGUSR1, &sa, NULL);
    signal(SIGPIPE, SIG_IGN);
    pthread_mutex_init(&com1.lock, NULL);
    com1.quiet = opt.quiet;
    if (opt.script_path) {
        if (!(com1.script = read_text(opt.script_path, &com1.script_len)))
            return fprintf(stderr, "kvm_unified: cannot read %s\n", opt.script_path), 1;
    } else if (opt.script_text) {
        com1.script_len = strlen(opt.script_text);
        if (!(com1.script = malloc(com1.script_len + 1))) return 1;
        memcpy(com1.script, opt.script_text, com1.script_len);
    } else com1.interactive = 1;
    int rc = vm_create(), sv[2];
    if (rc) return rc;
    if (devices_create(sv) != 0) return 1;
    pthread_t bt = 0, rt, et;
    if ((opt.disk && pthread_create(&bt, NULL, blk_thread, NULL) != 0) ||
        pthread_create(&rt, NULL, net_rx_thread, NULL) != 0 ||
        pthread_create(&et, NULL, echo_thread, (void *)(intptr_t)sv[1]) != 0)
        return perror("pthread_create"), 1;
    if (pthread_barrier_init(&vm.start, NULL, (unsigned)vm.ncpu + 1) != 0) return perror("pthread_barrier_init"), 1;
    for (int i = 0; i < vm.ncpu; ++i)
        if (pthread_create(&vm.thread[i], NULL, vcpu_main, (void *)(intptr_t)i) != 0) return perror("vcpu thread"), 1;
    uint64_t t0 = now_ns();
    pthread_barrier_wait(&vm.start);
    while (!atomic_load_explicit(&vm.stop_ready, memory_order_acquire)) {
        usleep(2000);
        if (atomic_load(&blk.dev.broken)) vm_finish(1, blk.dev.err);
        if (atomic_load(&net.dev.broken)) vm_finish(1, net.dev.err);
        if (atomic_load(&gpu.dev.broken)) vm_finish(1, gpu.dev.err);
        if (atomic_load(&inp.dev.broken)) vm_finish(1, inp.dev.err);
        if (now_ns() - t0 > (uint64_t)opt.timeout * 1000000000ull) vm_finish(1, "timeout");
    }
    for (int i = 0; i < vm.ncpu; ++i) pthread_join(vm.thread[i], NULL);
    if (!strcmp(vm.why, "timeout"))
        for (int i = 0; i < vm.ncpu; ++i) dump_vcpu(i, "at timeout");
    if (bt) {
        pthread_mutex_lock(&blk.dev.lock);
        pthread_cond_signal(&blk.cond);
        pthread_mutex_unlock(&blk.dev.lock);
        pthread_join(bt, NULL);
    }
    pthread_join(rt, NULL);
    pthread_join(et, NULL);
    pthread_mutex_lock(&com1.lock);
    com1_flush_locked(0);
    pthread_mutex_unlock(&com1.lock);
    int code = atomic_load(&vm.exit_code);
    fprintf(stderr,
            "kvm_unified: %s (exit %d; blk_reqs=%" PRIu64 " blk_irqs=%" PRIu64 " net_tx=%" PRIu64 " net_rx=%" PRIu64
            " net_irqs=%" PRIu64 " echoed=%llu)\n",
            vm.why, code, blk.dev.requests, blk.dev.irqs, net.tx, net.rx, net.dev.irqs,
            (unsigned long long)atomic_load(&echoed));
    return code;
}
