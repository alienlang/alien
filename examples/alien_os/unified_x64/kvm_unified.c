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
 *                    [--script FILE | --script-text TEXT] [--timeout SEC] [--blk-delay-ms MS]
 *                    [--scanout-ppm FILE] [--input-event T:C:V] [--quiet] [--kvm-dev PATH] [--nosmap] [--noumip]
 * Exit 0 after a clean guest poweroff, 1 on any failure (ELF, disk, and script are O_NONBLOCK regular files
 * validated before the KVM device opens), 2 with Usage: on bad/repeated/conflicting options, 77 when the KVM
 * device is missing, denied, or not a KVM device. */
#define _GNU_SOURCE
#include <elf.h>
#include <fcntl.h>
#include <inttypes.h>
#include <limits.h>
#include <poll.h>
#include <sched.h>
#include <signal.h>
#include <stddef.h>
#include <stdlib.h>
#include <sys/file.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <time.h>

#include "vmm_virtio.h"
#include "vmm_tpm.h"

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
#define MAX_INP_EVENTS 32
typedef struct {
    uint16_t type, code;
    uint32_t val;
} InpEv;
typedef struct {
    int cpus, pin[MAX_CPUS], net_echo, timeout, quiet, blk_delay_ms, mask_smap, mask_umip;
    int capstone, inject_blk_stall_ms, inject_stale_blk_worker;
    int input_delay_ms, tab_delay_ms, inject_gpu_stall_ms, inject_inp_overflow;
    int net_udp_peer, net_peer_silent, inject_net_tx_hold;
    uint8_t udp_peer_ip[4];
    uint16_t udp_peer_port;
    const char *kernel, *disk, *script_path, *script_text, *scanout_ppm, *kvm_dev;
    const char *floor_file, *capstone_test;
    const char *tpm_file, *tpm_seed;
    int inject_tpm_timeout, inject_tpm_tamper, inject_tpm_dirsync_fail, inject_tpm_stall_ms;
    int afs_sector_model;
    InpEv inp_evs[MAX_INP_EVENTS];
    int inp_ev_cnt;
} Opts;
typedef struct {
    pthread_mutex_t lock;
    int present, lock_fd, dir_fd;
    uint32_t cur_svn, status;
    char path[PATH_MAX];
} FloorDev;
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
    int head, n;
    uint64_t addr[4];
    uint32_t len[4];
    uint16_t fl[4];
    uint32_t type;
    uint64_t sector, total, req_gen;
    uint8_t *buf;
    uint8_t stack_buf[32768];
} BlkReq;
typedef struct {
    Vdev dev;
    int fd, kick, has_handoff;
    uint64_t sectors;
    pthread_cond_t cond;
    BlkReq handoff;
    uint8_t inline_read_buf[G_DMA_STAGE_LEN];
} Blk;
typedef struct {
    Vdev dev;
    int fd, have;
    size_t pend_len;
    uint8_t pend[2048];
    uint64_t tx, rx, drops;
    int tx_hold_pending;
    uint32_t tx_hold_head;
    uint64_t tx_hold_deadline_ns, tx_hold_gen;
} Net;
typedef struct {
    Vdev dev;
    uint64_t res_pa[4];
    uint32_t res_len[4], res_w[4], res_h[4], scanout_res;
    uint32_t scanout[VGPU_W * VGPU_H];
    uint64_t flushes;
    int seen_client_flush, b1_logged;
    uint64_t b1_wall_ns;
    int stall_pending;
    uint32_t stall_head, stall_used, stall_rtype;
    uint64_t stall_resp_gpa, stall_deadline_ns, stall_gen;
} Gpu;
typedef struct {
    Vdev dev;
    uint16_t ev_type, ev_code;
    uint32_t ev_val;
    int pending;
    uint64_t delivered;
    /* Capstone ordered multi-event state machine (lock order: gpu.dev.lock -> inp.dev.lock). */
    int ngroups, group_end[MAX_INP_EVENTS];
    int next_ev, armed_end, next_group, client_flushed;
    int timer_active;
    uint64_t timer_deadline_ns;
    int overflow_armed, overflow_burst_rem;
} Inp;

static Vm vm;
static Com1 com1;
static Opts opt;
static Blk blk;
static Net net;
static Gpu gpu;
static Inp inp;
static FloorDev floor_dev;
static atomic_ullong echoed, udp_peer_rx;
static atomic_int stall_injected, stale_worker_injected, gpu_stall_injected, net_tx_hold_injected, net_gpa_checked;
static uint64_t kimg_size;
static uint8_t kimg_sha256[32];
static uint64_t vm_main_start_ns;

/* ---- Self-contained SHA-256 & CRC32C (zero external dependencies) ---- */
static uint32_t rotr32(uint32_t x, unsigned n) { return (x >> n) | (x << (32u - n)); }

static void sha256_block(uint32_t st[8], const uint8_t blk64[64]) {
    static const uint32_t k[64] = {
        0x428a2f98u, 0x71374491u, 0xb5c0fbcfu, 0xe9b5dba5u, 0x3956c25bu, 0x59f111f1u, 0x923f82a4u, 0xab1c5ed5u,
        0xd807aa98u, 0x12835b01u, 0x243185beu, 0x550c7dc3u, 0x72be5d74u, 0x80deb1feu, 0x9bdc06a7u, 0xc19bf174u,
        0xe49b69c1u, 0xefbe4786u, 0x0fc19dc6u, 0x240ca1ccu, 0x2de92c6fu, 0x4a7484aau, 0x5cb0a9dcu, 0x76f988dau,
        0x983e5152u, 0xa831c66du, 0xb00327c8u, 0xbf597fc7u, 0xc6e00bf3u, 0xd5a79147u, 0x06ca6351u, 0x14292967u,
        0x27b70a85u, 0x2e1b2138u, 0x4d2c6dfcu, 0x53380d13u, 0x650a7354u, 0x766a0abbu, 0x81c2c92eu, 0x92722c85u,
        0xa2bfe8a1u, 0xa81a664bu, 0xc24b8b70u, 0xc76c51a3u, 0xd192e819u, 0xd6990624u, 0xf40e3585u, 0x106aa070u,
        0x19a4c116u, 0x1e376c08u, 0x2748774cu, 0x34b0bcb5u, 0x391c0cb3u, 0x4ed8aa4au, 0x5b9cca4fu, 0x682e6ff3u,
        0x748f82eeu, 0x78a5636fu, 0x84c87814u, 0x8cc70208u, 0x90befffau, 0xa4506cebu, 0xbef9a3f7u, 0xc67178f2u};
    uint32_t w[64];
    for (int i = 0; i < 16; ++i)
        w[i] = ((uint32_t)blk64[4 * i] << 24) | ((uint32_t)blk64[4 * i + 1] << 16) |
               ((uint32_t)blk64[4 * i + 2] << 8) | (uint32_t)blk64[4 * i + 3];
    for (int i = 16; i < 64; ++i) {
        uint32_t s0 = rotr32(w[i - 15], 7) ^ rotr32(w[i - 15], 18) ^ (w[i - 15] >> 3);
        uint32_t s1 = rotr32(w[i - 2], 17) ^ rotr32(w[i - 2], 19) ^ (w[i - 2] >> 10);
        w[i] = w[i - 16] + s0 + w[i - 7] + s1;
    }
    uint32_t a = st[0], b = st[1], c = st[2], d = st[3], e = st[4], f = st[5], g = st[6], h = st[7];
    for (int i = 0; i < 64; ++i) {
        uint32_t S1 = rotr32(e, 6) ^ rotr32(e, 11) ^ rotr32(e, 25);
        uint32_t ch = (e & f) ^ ((~e) & g);
        uint32_t t1 = h + S1 + ch + k[i] + w[i];
        uint32_t S0 = rotr32(a, 2) ^ rotr32(a, 13) ^ rotr32(a, 22);
        uint32_t maj = (a & b) ^ (a & c) ^ (b & c);
        uint32_t t2 = S0 + maj;
        h = g; g = f; f = e; e = d + t1;
        d = c; c = b; b = a; a = t1 + t2;
    }
    st[0] += a; st[1] += b; st[2] += c; st[3] += d;
    st[4] += e; st[5] += f; st[6] += g; st[7] += h;
}

static void sha256_buf(const uint8_t *data, size_t len, uint8_t out[32]) {
    uint32_t st[8] = {0x6a09e667u, 0xbb67ae85u, 0x3c6ef372u, 0xa54ff53au,
                      0x510e527fu, 0x9b05688cu, 0x1f83d9abu, 0x5be0cd19u};
    size_t pos = 0;
    while (len - pos >= 64) {
        sha256_block(st, data + pos);
        pos += 64;
    }
    uint8_t tail[128];
    memset(tail, 0, sizeof tail);
    size_t rem = len - pos;
    if (rem) memcpy(tail, data + pos, rem);
    tail[rem] = 0x80u;
    size_t total = rem < 56 ? 64 : 128;
    uint64_t bits = (uint64_t)len * 8ull;
    for (int i = 0; i < 8; ++i) tail[total - 8 + (size_t)i] = (uint8_t)(bits >> (56 - 8 * i));
    sha256_block(st, tail);
    if (total == 128) sha256_block(st, tail + 64);
    for (int i = 0; i < 8; ++i) {
        out[4 * i] = (uint8_t)(st[i] >> 24);
        out[4 * i + 1] = (uint8_t)(st[i] >> 16);
        out[4 * i + 2] = (uint8_t)(st[i] >> 8);
        out[4 * i + 3] = (uint8_t)st[i];
    }
}

static uint32_t crc32c_buf(const uint8_t *data, size_t len) {
    uint32_t crc = 0xffffffffu;
    for (size_t i = 0; i < len; ++i) {
        crc ^= data[i];
        for (int b = 0; b < 8; ++b) crc = (crc >> 1) ^ (0x82f63b78u & (0u - (crc & 1u)));
    }
    return ~crc;
}

static uint64_t capstone_test_id(const char *name) {
    if (!name || !name[0]) return 0;
    if (!strcmp(name, "pos") || !strcmp(name, "wave1-pos")) return 1;
    if (!strcmp(name, "v21_w2_100")) return 2100;
    if (!strcmp(name, "v21_w2_101")) return 2101;
    if (!strcmp(name, "v21_w2_102")) return 2102;
    if (!strcmp(name, "v21_w2_103")) return 2103;
    if (!strcmp(name, "v21_w2_104")) return 2104;
    if (!strcmp(name, "v21_w2_105")) return 2105;
    if (!strcmp(name, "v21_pq_reject")) return 2106;
    if (!strcmp(name, "v21_b4_ring3")) return 2107;
    if (!strcmp(name, "neg1")) return 101;
    if (!strcmp(name, "neg2")) return 102;
    if (!strcmp(name, "neg3")) return 103;
    if (!strcmp(name, "neg3b_lock")) return 132;
    if (!strcmp(name, "neg3c")) return 133;
    if (!strcmp(name, "neg3c_w2")) return 134;
    if (!strcmp(name, "neg4")) return 104;
    if (!strcmp(name, "neg4_gpu")) return 141;
    if (!strcmp(name, "neg4_gpu_stall")) return 142;
    if (!strcmp(name, "neg5")) return 105;
    if (!strcmp(name, "neg5_cap32")) return 151;
    if (!strcmp(name, "neg5_consent")) return 152;
    if (!strcmp(name, "neg5_nogesture")) return 153;
    if (!strcmp(name, "neg5c_net")) return 154;
    if (!strcmp(name, "neg6")) return 106;
    if (!strcmp(name, "neg6_ssrf")) return 161;
    if (!strcmp(name, "neg6_cls2")) return 162;
    if (!strcmp(name, "neg7")) return 107;
    if (!strcmp(name, "neg7d")) return 174;
    if (!strcmp(name, "neg7d_ipc")) return 175;
    if (!strcmp(name, "neg7d_mc")) return 176;
    if (!strcmp(name, "neg7_net")) return 177;
    if (!strcmp(name, "neg7_silent")) return 178;
    if (!strcmp(name, "neg7_txhold")) return 179;
    if (!strcmp(name, "neg8")) return 108;
    if (!strcmp(name, "neg8_blk")) return 181;
    if (!strcmp(name, "neg8_stale")) return 182;
    if (!strcmp(name, "neg8_stall")) return 183;
    if (!strcmp(name, "neg8_nic")) return 184;
    if (!strcmp(name, "neg9")) return 109;
    if (!strcmp(name, "neg9_smp")) return 191;
    if (!strcmp(name, "bench_b3")) return 192;
    if (!strcmp(name, "afs_ops")) return 193;
    if (!strcmp(name, "afs_cut")) return 194;
    if (!strcmp(name, "afs_compact")) return 195;
    if (!strcmp(name, "afs_reboot")) return 196;
    if (!strcmp(name, "afs_sector")) return 197;
    if (!strcmp(name, "afs_sector2")) return 198;
    if (!strcmp(name, "afs_auth")) return 199;
    if (!strcmp(name, "afs_picker")) return 200;
    if (!strcmp(name, "afs_picker_live")) return 207;
    if (!strcmp(name, "afs_pcut_a")) return 208;
    if (!strcmp(name, "afs_pcut_b")) return 209;
    if (!strcmp(name, "afs_pcut_rec")) return 210;
    if (!strcmp(name, "afs_pcut_verify")) return 211;
    if (!strcmp(name, "afs_cut1_smp")) return 212;
    if (!strcmp(name, "neg10a_spike")) return 201;
    if (!strcmp(name, "neg10a_crb")) return 202;
    if (!strcmp(name, "neg10a_pcr12")) return 203;
    if (!strcmp(name, "neg10a_pcr13")) return 204;
    if (!strcmp(name, "neg10a_lattice")) return 205;
    if (!strcmp(name, "neg10a_wire26")) return 206;
    return 0;
}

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
        fprintf(stderr, "kvm_unified: cannot pin to CPU %d\n", cpu);
        exit(1);
    }
}

/* ---- ELF64 loader: PT_LOAD by physical address, W^X and overlap checks, PVH entry from the Xen note ----
 * The image is read once into a host malloc buffer (O_NONBLOCK regular-file check, no mmap that concurrent
 * truncation could SIGBUS) and validated completely before /dev/kvm is opened; elf_copy runs only after KVM
 * allocates guest RAM. */
#define ELF_MAX_PHDRS 64
#define ELF_MAX_BYTES (G_RAM_SIZE + 0x100000ull)
#define XEN_ELFNOTE_PHYS32_ENTRY 18u

typedef struct {
    uint64_t lo, hi, file_hi, pg_lo, pg_hi, off;
    uint32_t flags;
} ElfSpan;

typedef struct {
    uint8_t *img;
    uint64_t size, entry;
    int nspans;
    ElfSpan spans[ELF_MAX_PHDRS];
} ElfImage;

static ElfImage kimg;

static const char *elf_read(const char *path, ElfImage *k) {
    int fd = open(path, O_RDONLY | O_CLOEXEC | O_NONBLOCK | O_NOCTTY);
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
static const char *elf_scan_notes(ElfImage *k, uint64_t off, uint64_t n, uint64_t al, int *found) {
    const uint8_t *img = k->img;
    uint64_t end = off + n;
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
    if (a < G_DMA + G_DMA_LEN && end > G_DMA) return "PT_LOAD overlaps the virtio DMA region";
    if (end > G_POOL) return "PT_LOAD beyond the kernel image window (domain pool)";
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
static const char *elf_validate(ElfImage *k) {
    Elf64_Ehdr eh;
    memcpy(&eh, k->img, sizeof eh);
    if (memcmp(eh.e_ident, ELFMAG, SELFMAG) || eh.e_ident[EI_CLASS] != ELFCLASS64 ||
        eh.e_ident[EI_DATA] != ELFDATA2LSB || eh.e_ident[EI_VERSION] != EV_CURRENT || eh.e_version != EV_CURRENT ||
        eh.e_type != ET_EXEC || eh.e_machine != EM_X86_64 || eh.e_ehsize != sizeof(Elf64_Ehdr) ||
        eh.e_phentsize != sizeof(Elf64_Phdr))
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
static int elf_prepare(const char *path, ElfImage *k) {
    const char *bad = elf_read(path, k);
    if (!bad) bad = elf_validate(k);
    if (!bad) return 0;
    fprintf(stderr, "kvm_unified: bad ELF: %s\n", bad);
    fprintf(stderr, "kvm_unified: cannot load PVH ELF kernel %s\n", path);
    free(k->img);
    k->img = NULL;
    return -1;
}
static void elf_copy(ElfImage *k, uint8_t *ram) {
    for (int j = 0; j < k->nspans; ++j)
        if (k->spans[j].file_hi > k->spans[j].lo)
            memcpy(ram + k->spans[j].lo, k->img + k->spans[j].off, (size_t)(k->spans[j].file_hi - k->spans[j].lo));
    free(k->img);
    k->img = NULL;
}
static void write_start_info(int cpus) {
    struct hvm_memmap_entry map[3] = {
        {0, G_RAM_SIZE, 1, 0}, {G_VNET_MMIO, 0x5000, 2, 0}, {0xfec00000ull, 0x1400000ull, 2, 0}};
    struct hvm_start_info si;
    memset(&si, 0, sizeof si);
    si.magic = PVH_MAGIC;
    si.version = 1;
    si.memmap_paddr = G_PVH_MEMMAP;
    si.memmap_entries = 3;
    si.cmdline_paddr = G_PVH_CMDLINE;
    memcpy(vm.ram + G_PVH_MEMMAP, map, sizeof map);
    char *cmd = (char *)vm.ram + G_PVH_CMDLINE;
    int off = snprintf(cmd, 256, "cpus=%d tsc_khz=%" PRIu64, cpus, vm.tsc_khz);
    if (opt.capstone && off > 0 && off < 256) {
        off += snprintf(cmd + off, (size_t)(256 - off), " capstone=1");
        if (opt.capstone_test && off > 0 && off < 256)
            snprintf(cmd + off, (size_t)(256 - off), " captest=%s", opt.capstone_test);
    }
    memcpy(vm.ram + G_PVH_INFO, &si, sizeof si);
    memset(vm.ram + G_BOOT_INFO, 0, sizeof(struct boot_info_cap));
    if (opt.capstone) {
        struct boot_info_cap bi;
        memset(&bi, 0, sizeof bi);
        memcpy(bi.magic, "AOSBI1\0\0", 8);
        bi.version = 1u;
        bi.flags = G_BOOT_INFO_FLAG_CAPSTONE |
                   (g_vtpm.present ? G_BOOT_INFO_FLAG_TPM : (floor_dev.present ? G_BOOT_INFO_FLAG_FLOOR : 0u));
        bi.kernel_size = kimg_size;
        memcpy(bi.kernel_sha256, kimg_sha256, 32);
        bi.test_mode = capstone_test_id(opt.capstone_test);
        bi.floor_init_svn = floor_dev.present ? (uint64_t)floor_dev.cur_svn : 0ull;
        memcpy(vm.ram + G_BOOT_INFO, &bi, sizeof bi);
    }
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

/* ---- Test-only AlienFS volatile/durable 512 B sector model (--afs-sector-model, --capstone-test only) ----
 * Every Region-3 write keeps the pre-image of its block until the next completed flush; a second write submitted
 * before that flush is counted as a frontier violation. A guest OUT of (0x100 | mask) to G_AFS_CUT_PORT models a
 * power cut of the single unflushed block: sectors whose mask bit is clear revert to their pre-image (arbitrary
 * durability subset of atomic 512 B sectors), the flushed prefix stays, and the frontier becomes empty. An IN returns
 * the violation count. */
#define G_AFS_CUT_PORT 0x5f0
static pthread_mutex_t afs_cut_lock = PTHREAD_MUTEX_INITIALIZER;
static uint8_t afs_cut_pre[4096];
static uint64_t afs_cut_off, afs_cut_len;
static int afs_cut_pending;
static uint32_t afs_cut_violations, afs_cut_applied;

static void afs_cut_note_write(int fd, uint64_t off, uint64_t len) {
    pthread_mutex_lock(&afs_cut_lock);
    if (afs_cut_pending) ++afs_cut_violations;
    if (len <= sizeof afs_cut_pre && pread(fd, afs_cut_pre, (size_t)len, (off_t)off) == (ssize_t)len) {
        afs_cut_off = off;
        afs_cut_len = len;
        afs_cut_pending = 1;
    } else {
        ++afs_cut_violations;
    }
    pthread_mutex_unlock(&afs_cut_lock);
}

static void afs_cut_note_flush(void) {
    pthread_mutex_lock(&afs_cut_lock);
    afs_cut_pending = 0;
    pthread_mutex_unlock(&afs_cut_lock);
}

static void afs_cut_apply(int fd, uint32_t mask) {
    pthread_mutex_lock(&afs_cut_lock);
    if (afs_cut_pending) {
        for (uint64_t s = 0; s * 512u < afs_cut_len; ++s)
            if (!(mask & (1u << s)) &&
                pwrite(fd, afs_cut_pre + s * 512u, 512, (off_t)(afs_cut_off + s * 512u)) != 512)
                ++afs_cut_violations;
        if (fdatasync(fd) != 0) ++afs_cut_violations;
        afs_cut_pending = 0;
        ++afs_cut_applied;
    }
    pthread_mutex_unlock(&afs_cut_lock);
}

/* ---- Block device: private host staging buffers + unlocked disk I/O + VIRTIO_BLK_T_FLUSH ---- */
static void blk_reset(Vdev *v) {
    Blk *b = (Blk *)v;
    if (b->has_handoff) {
        if (b->handoff.buf && b->handoff.buf != b->handoff.stack_buf) free(b->handoff.buf);
        b->handoff.buf = NULL;
        b->has_handoff = 0;
    }
}

static int blk_pop_req_locked(Blk *b, Vq *q, int head, BlkReq *r, int allow_inline_read) {
    memset(r, 0, offsetof(BlkReq, stack_buf));
    r->head = head;
    uint16_t next;
    int n = 0;
    for (uint32_t i = (uint32_t)head;; i = next) {
        if (n == 4 || vd_desc(&b->dev, q, i, &r->addr[n], &r->len[n], &r->fl[n], &next) != 0) return -1;
        if (!(r->fl[n++] & VD_DESC_NEXT)) break;
    }
    r->n = n;
    uint8_t *hdr = n >= 2 && r->len[0] >= 16 && !(r->fl[0] & VD_DESC_WRITE) ? vd_gpa(&b->dev, r->addr[0], 16) : NULL;
    uint8_t *status = (r->fl[n - 1] & VD_DESC_WRITE) && r->len[n - 1] >= 1 ? vd_gpa(&b->dev, r->addr[n - 1], 1) : NULL;
    if (!hdr || !status) return -1;
    memcpy(&r->type, hdr, 4);
    memcpy(&r->sector, hdr + 8, 8);
    if (r->type == 0 || r->type == 1) {
        if (n < 3) return -1;
        int want_write = r->type == 0;
        for (int k = 1; k < n - 1; ++k) {
            if ((r->len[k] & 511) || r->len[k] > (1u << 20) || r->total + r->len[k] > (1u << 20) ||
                ((r->fl[k] & VD_DESC_WRITE) != 0) != want_write || !vd_gpa(&b->dev, r->addr[k], r->len[k]))
                return -1;
            r->total += r->len[k];
        }
        if (r->total <= sizeof r->stack_buf) {
            r->buf = r->stack_buf;
        } else if (allow_inline_read && r->type == 0 && r->total <= sizeof b->inline_read_buf) {
            r->buf = b->inline_read_buf;
        } else {
            r->buf = malloc((size_t)r->total);
        }
        if (!r->buf) return -1;
        if (r->type == 1) {
            uint64_t pos = 0;
            for (int k = 1; k < n - 1; ++k) {
                uint8_t *src = vd_gpa(&b->dev, r->addr[k], r->len[k]);
                memcpy(r->buf + pos, src, r->len[k]);
                pos += r->len[k];
            }
        }
    } else if (r->type == VIRTIO_BLK_T_FLUSH) {
        if (n != 2) return -1;
    }
    r->req_gen = b->dev.reset_gen;
    return 0;
}

static int blk_inline_enabled(void) {
    return opt.blk_delay_ms == 0 && opt.inject_blk_stall_ms == 0 && !opt.inject_stale_blk_worker;
}

/* Executes one popped VirtIO-Blk request; enters and returns with blk.dev.lock held. */
static void blk_exec_one_locked(BlkReq *req) {
    ++blk.dev.active_workers;
    pthread_mutex_unlock(&blk.dev.lock);

    if (opt.blk_delay_ms > 0) usleep((useconds_t)opt.blk_delay_ms * 1000);
    if (opt.capstone && req->sector >= 8208ull && opt.inject_blk_stall_ms > 0 && !atomic_exchange(&stall_injected, 1))
        usleep((useconds_t)opt.inject_blk_stall_ms * 1000);
    if (opt.capstone && req->sector >= 8208ull && opt.inject_stale_blk_worker && !atomic_exchange(&stale_worker_injected, 1)) {
        uint64_t t0 = now_ns();
        while (!atomic_load(&vm.stop) && now_ns() - t0 < 500000000ull) {
            pthread_mutex_lock(&blk.dev.lock);
            int changed = blk.dev.reset_gen != req->req_gen;
            pthread_mutex_unlock(&blk.dev.lock);
            if (changed) break;
            usleep(1000);
        }
    }

    int skip_io = 0;
    if (req->type == 1 || req->type == VIRTIO_BLK_T_FLUSH) {
        pthread_mutex_lock(&blk.dev.lock);
        if (req->req_gen != blk.dev.reset_gen || blk.dev.quarantined) skip_io = 1;
        pthread_mutex_unlock(&blk.dev.lock);
    }

    uint8_t st = 0;
    if (skip_io) {
        st = 1;
    } else if (req->type == 0 || req->type == 1) {
        uint64_t off = req->sector * 512ull;
        int in_range = req->sector <= blk.sectors && req->total <= blk.sectors * 512ull - off;
        if (in_range && req->type == 1 && opt.afs_sector_model && req->sector >= 8208ull)
            afs_cut_note_write(blk.fd, off, req->total);
        if (!in_range) st = 1;
        else if ((req->type == 0 ? pread(blk.fd, req->buf, (size_t)req->total, (off_t)off)
                                 : pwrite(blk.fd, req->buf, (size_t)req->total, (off_t)off)) !=
                 (ssize_t)req->total)
            st = 1;
    } else if (req->type == VIRTIO_BLK_T_FLUSH) {
        if (fdatasync(blk.fd) != 0) st = 1;
        if (opt.afs_sector_model && st == 0) afs_cut_note_flush();
    } else {
        st = 2;
    }

    pthread_mutex_lock(&blk.dev.lock);
    --blk.dev.active_workers;
    if (blk.dev.active_workers == 0) pthread_cond_broadcast(&blk.dev.drain_cond);

    if (req->req_gen == blk.dev.reset_gen && !blk.dev.quarantined && vd_live(&blk.dev, 0)) {
        int ok = 1;
        if (req->type == 0 && st == 0) {
            uint64_t pos = 0;
            for (int k = 1; k < req->n - 1; ++k) {
                uint8_t *dst = vd_gpa(&blk.dev, req->addr[k], req->len[k]);
                if (!dst) { ok = 0; break; }
                memcpy(dst, req->buf + pos, req->len[k]);
                pos += req->len[k];
            }
        }
        uint8_t *status = ok ? vd_gpa(&blk.dev, req->addr[req->n - 1], 1) : NULL;
        if (ok && status) {
            *status = st;
            uint32_t ul = (uint32_t)((req->type == 0 ? req->total : 0) + 1);
            vd_push_used(&blk.dev, &blk.dev.q[0], (uint32_t)req->head, ul);
            ++blk.dev.requests;
            blk.dev.bytes += req->total;
            vd_interrupt(&blk.dev);
        } else {
            vd_fault(&blk.dev, "block completion out of DMA aperture");
        }
    }
    if (req->buf && req->buf != req->stack_buf && req->buf != blk.inline_read_buf) free(req->buf);
}

/* True when the next queued block request is a non-flush READ (<= 256 KiB) or small WRITE (<= 32 KiB)
 * safe to run inline without blocking a vCPU in fdatasync, and no async worker or handoff is pending. */
static int blk_peek_inline_ok(Blk *b, const Vq *q) {
    if (!blk_inline_enabled() || b->dev.active_workers != 0 || b->has_handoff || !vd_live(&b->dev, 0)) return 0;
    const uint8_t *avail = b->dev.ram + q->avail;
    uint16_t idx = __atomic_load_n((const uint16_t *)(avail + 2), __ATOMIC_ACQUIRE);
    if (idx == q->last_avail || (uint16_t)(idx - q->last_avail) > q->num) return 0;
    uint16_t head;
    memcpy(&head, avail + 4 + 2ull * (q->last_avail % q->num), 2);
    if (head >= q->num) return 0;
    uint64_t addr;
    uint32_t dlen[4];
    uint16_t fl, next;
    if (vd_desc(&b->dev, q, head, &addr, &dlen[0], &fl, &next) != 0 || dlen[0] < 16 || (fl & VD_DESC_WRITE) ||
        !(fl & VD_DESC_NEXT))
        return 0;
    uint8_t *hdr = vd_gpa(&b->dev, addr, 16);
    if (!hdr) return 0;
    uint32_t type;
    memcpy(&type, hdr, 4);
    if (type != 0 && type != 1) return 0;
    int n = 1;
    for (uint32_t i = next;; i = next) {
        if (n == 4 || vd_desc(&b->dev, q, i, &addr, &dlen[n], &fl, &next) != 0) return 0;
        ++n;
        if (!(fl & VD_DESC_NEXT)) break;
    }
    if (n < 3) return 0;
    uint64_t total = 0;
    for (int k = 1; k < n - 1; ++k) total += dlen[k];
    uint64_t max_inline = (type == 0) ? sizeof b->inline_read_buf : sizeof b->handoff.stack_buf;
    return total <= max_inline;
}

static void blk_notify(Vdev *v, unsigned q) {
    (void)q;
    Blk *b = (Blk *)v;
    while (blk_peek_inline_ok(b, &b->dev.q[0])) {
        int head = vd_pop(&b->dev, &b->dev.q[0]);
        if (head < 0) break;
        BlkReq req;
        if (blk_pop_req_locked(b, &b->dev.q[0], head, &req, 1) != 0) {
            vd_fault(&b->dev, "malformed block request");
            return;
        }
        /* Re-check after pop against guest TOCTOU mutation of header type or descriptor length. */
        uint64_t max_inline = (req.type == 0) ? sizeof b->inline_read_buf : sizeof req.stack_buf;
        if ((req.type != 0 && req.type != 1) || req.total > max_inline) {
            memcpy(&b->handoff, &req, offsetof(BlkReq, stack_buf));
            if (req.buf == req.stack_buf) {
                memcpy(b->handoff.stack_buf, req.stack_buf, (size_t)req.total);
                b->handoff.buf = b->handoff.stack_buf;
            }
            b->has_handoff = 1;
            b->kick = 1;
            pthread_cond_signal(&b->cond);
            break;
        }
        blk_exec_one_locked(&req);
    }
    if (vd_live(&b->dev, 0)) {
        const uint8_t *avail = b->dev.ram + b->dev.q[0].avail;
        uint16_t idx = __atomic_load_n((const uint16_t *)(avail + 2), __ATOMIC_ACQUIRE);
        if (idx != b->dev.q[0].last_avail) {
            b->kick = 1;
            pthread_cond_signal(&b->cond);
        }
    }
}
static void *blk_thread(void *arg) {
    (void)arg;
    pthread_mutex_lock(&blk.dev.lock);
    while (!atomic_load(&vm.stop)) {
        if (!blk.kick && !blk.has_handoff) {
            struct timespec ts;
            clock_gettime(CLOCK_REALTIME, &ts);
            ts.tv_nsec += 50000000;
            if (ts.tv_nsec >= 1000000000) ts.tv_sec += 1, ts.tv_nsec -= 1000000000;
            pthread_cond_timedwait(&blk.cond, &blk.dev.lock, &ts);
            continue;
        }
        blk.kick = 0;
        while (!atomic_load(&vm.stop)) {
            while (blk.dev.active_workers > 0 && !atomic_load(&vm.stop))
                pthread_cond_wait(&blk.dev.drain_cond, &blk.dev.lock);
            if (atomic_load(&vm.stop)) break;
            BlkReq req;
            if (blk.has_handoff) {
                memcpy(&req, &blk.handoff, offsetof(BlkReq, stack_buf));
                if (blk.handoff.buf == blk.handoff.stack_buf) {
                    memcpy(req.stack_buf, blk.handoff.stack_buf, (size_t)req.total);
                    req.buf = req.stack_buf;
                }
                blk.handoff.buf = NULL;
                blk.has_handoff = 0;
                blk_exec_one_locked(&req);
                continue;
            }
            if (!vd_live(&blk.dev, 0)) break;
            int head = vd_pop(&blk.dev, &blk.dev.q[0]);
            if (head < 0) break;
            if (blk_pop_req_locked(&blk, &blk.dev.q[0], head, &req, 0) != 0) {
                vd_fault(&blk.dev, "malformed block request");
                break;
            }
            blk_exec_one_locked(&req);
        }
    }
    if (blk.has_handoff) {
        if (blk.handoff.buf && blk.handoff.buf != blk.handoff.stack_buf) free(blk.handoff.buf);
        blk.handoff.buf = NULL;
        blk.has_handoff = 0;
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
        vd_fault(&n->dev, "bad receive buffer");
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
                vd_fault(&n->dev, "bad transmit descriptor");
                return;
            }
            memcpy(buf + total, src, l);
            total += l;
            if (!(fl & VD_DESC_NEXT)) break;
        }
        if (total < VIRTIO_NET_HDR_SIZE + 14) {
            vd_fault(&n->dev, "runt transmit frame");
            return;
        }
        if (opt.capstone && opt.inject_net_tx_hold && !n->tx_hold_pending &&
            !atomic_exchange(&net_tx_hold_injected, 1)) {
            n->tx_hold_pending = 1;
            n->tx_hold_head = (uint32_t)head;
            n->tx_hold_gen = n->dev.reset_gen;
            n->tx_hold_deadline_ns = now_ns() + 700000000ull;
            continue;
        }
        if (send(n->fd, buf + VIRTIO_NET_HDR_SIZE, total - VIRTIO_NET_HDR_SIZE, MSG_DONTWAIT) < 0) ++n->drops;
        vd_push_used(&n->dev, q, (uint32_t)head, 0);
        ++n->tx;
        ++sent;
    }
    if (sent) vd_interrupt(&n->dev);
}
static void net_notify(Vdev *v, unsigned q) {
    if (opt.capstone && !atomic_load(&net_gpa_checked)) {
        int gpa_ok = (v->q[0].desc == G_DMA_NETQ + 0x000ull && v->q[0].avail == G_DMA_NETQ + 0x080ull &&
                      v->q[0].used == G_DMA_NETQ + 0x100ull && v->q[1].desc == G_DMA_NETQ + 0x400ull &&
                      v->q[1].avail == G_DMA_NETQ + 0x480ull && v->q[1].used == G_DMA_NETQ + 0x500ull);
        if (!gpa_ok) {
            vd_fault(v, "capstone virtio-net 6-GPA layout mismatch");
            return;
        }
        atomic_store(&net_gpa_checked, 1);
    }
    Net *n = (Net *)v;
    if (q == 1) net_tx(n);
    else net_deliver(n);
}
static void net_reset(Vdev *v) {
    Net *n = (Net *)v;
    n->have = 0;
    n->tx_hold_pending = 0;
    uint8_t drain[2048];
    while (n->fd >= 0 && recv(n->fd, drain, sizeof drain, MSG_DONTWAIT) > 0) {}
}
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
        pthread_mutex_lock(&net.dev.lock);
        ssize_t r = recv(net.fd, f, sizeof f, MSG_DONTWAIT);
        if (r > 0 && (size_t)r <= VD_FRAME_MAX) {
            memcpy(net.pend, f, (size_t)r);
            net.pend_len = (size_t)r;
            net.have = 1;
            net_deliver(&net);
        }
        pthread_mutex_unlock(&net.dev.lock);
    }
    return NULL;
}
static uint16_t inet_csum_fold(uint32_t sum) {
    while (sum >> 16) sum = (sum & 0xffffu) + (sum >> 16);
    return (uint16_t)(~sum & 0xffffu);
}
static uint16_t ipv4_hdr_csum(const uint8_t *hdr) {
    uint32_t sum = 0;
    for (size_t i = 0; i < 20; i += 2) sum += ((uint32_t)hdr[i] << 8) | hdr[i + 1];
    return inet_csum_fold(sum);
}
static uint16_t udp_v4_csum(const uint8_t src_ip[4], const uint8_t dst_ip[4], const uint8_t *udp, size_t ulen) {
    uint32_t sum = 0;
    sum += ((uint32_t)src_ip[0] << 8) | src_ip[1];
    sum += ((uint32_t)src_ip[2] << 8) | src_ip[3];
    sum += ((uint32_t)dst_ip[0] << 8) | dst_ip[1];
    sum += ((uint32_t)dst_ip[2] << 8) | dst_ip[3];
    sum += 17u + (uint32_t)ulen;
    for (size_t i = 0; i + 1 < ulen; i += 2) sum += ((uint32_t)udp[i] << 8) | udp[i + 1];
    if (ulen & 1u) sum += (uint32_t)udp[ulen - 1] << 8;
    uint16_t c = inet_csum_fold(sum);
    return c == 0 ? 0xffffu : c;
}
static int udp_v4_csum_valid(const uint8_t src_ip[4], const uint8_t dst_ip[4], const uint8_t *udp, size_t ulen) {
    uint16_t rx_csum = (uint16_t)(((uint16_t)udp[6] << 8) | udp[7]);
    if (rx_csum == 0) return 1;
    uint32_t sum = 0;
    sum += ((uint32_t)src_ip[0] << 8) | src_ip[1];
    sum += ((uint32_t)src_ip[2] << 8) | src_ip[3];
    sum += ((uint32_t)dst_ip[0] << 8) | dst_ip[1];
    sum += ((uint32_t)dst_ip[2] << 8) | dst_ip[3];
    sum += 17u + (uint32_t)ulen;
    for (size_t i = 0; i + 1 < ulen; i += 2) sum += ((uint32_t)udp[i] << 8) | udp[i + 1];
    if (ulen & 1u) sum += (uint32_t)udp[ulen - 1] << 8;
    return inet_csum_fold(sum) == 0;
}
/* Deterministic static-MAC (02:41:4f:53:00:01) IPv4+UDP responder for CAPSTONE-KVM-V1 Deviation D3. */
static void handle_udp_peer_frame(int fd, const uint8_t *f, size_t len) {
    static const uint8_t peer_mac[6] = {0x02, 0x41, 0x4f, 0x53, 0x00, 0x01};
    if (len < 14 + 20 + 8 + 16 || len > 2048) return;
    if (memcmp(f, peer_mac, 6) != 0 || f[12] != 0x08 || f[13] != 0x00) return;
    const uint8_t *ip = f + 14;
    if (ip[0] != 0x45 || ip[9] != 17) return;
    if ((ip[6] & 0x3fu) | ip[7]) return;
    size_t ip_len = ((size_t)ip[2] << 8) | ip[3];
    if (ip_len < 20 + 8 + 16 || ip_len > 20 + 8 + 1400 || 14 + ip_len > len) return;
    if (ipv4_hdr_csum(ip) != 0 || memcmp(ip + 16, opt.udp_peer_ip, 4) != 0) return;
    const uint8_t *udp = ip + 20;
    uint16_t src_port = (uint16_t)(((uint16_t)udp[0] << 8) | udp[1]);
    uint16_t dst_port = (uint16_t)(((uint16_t)udp[2] << 8) | udp[3]);
    size_t udp_len = ((size_t)udp[4] << 8) | udp[5];
    if (dst_port != opt.udp_peer_port || udp_len < 8 + 16 || udp_len > 8 + 1400 || udp_len != ip_len - 20) return;
    if (!udp_v4_csum_valid(ip + 12, ip + 16, udp, udp_len)) return;
    const uint8_t *up = udp + 8;
    size_t ulen = udp_len - 8;
    if (memcmp(up, "AOSREQ1\0", 8) != 0) return;
    uint64_t seq = atomic_fetch_add(&udp_peer_rx, 1) + 1;
    if (opt.net_peer_silent) return;
    uint8_t digest[32];
    sha256_buf(up + 16, ulen - 16, digest);
    uint8_t rep[14 + 20 + 8 + 48];
    memset(rep, 0, sizeof rep);
    memcpy(rep, f + 6, 6);
    memcpy(rep + 6, peer_mac, 6);
    rep[12] = 0x08;
    rep[13] = 0x00;
    uint8_t *rip = rep + 14;
    rip[0] = 0x45;
    rip[2] = 0;
    rip[3] = 20 + 8 + 48;
    rip[4] = (uint8_t)((seq >> 8) & 0xffu);
    rip[5] = (uint8_t)(seq & 0xffu);
    rip[6] = 0x40;
    rip[8] = 64;
    rip[9] = 17;
    memcpy(rip + 12, opt.udp_peer_ip, 4);
    memcpy(rip + 16, ip + 12, 4);
    uint16_t ics = ipv4_hdr_csum(rip);
    rip[10] = (uint8_t)(ics >> 8);
    rip[11] = (uint8_t)(ics & 0xffu);
    uint8_t *rudp = rip + 20;
    rudp[0] = (uint8_t)(opt.udp_peer_port >> 8);
    rudp[1] = (uint8_t)(opt.udp_peer_port & 0xffu);
    rudp[2] = (uint8_t)(src_port >> 8);
    rudp[3] = (uint8_t)(src_port & 0xffu);
    rudp[4] = 0;
    rudp[5] = 8 + 48;
    uint8_t *rup = rudp + 8;
    memcpy(rup, "AOSRCPT1", 8);
    memcpy(rup + 8, up + 8, 8);
    memcpy(rup + 16, digest, 32);
    uint16_t ucs = udp_v4_csum(opt.udp_peer_ip, ip + 12, rudp, 8 + 48);
    rudp[6] = (uint8_t)(ucs >> 8);
    rudp[7] = (uint8_t)(ucs & 0xffu);
    if (send(fd, rep, sizeof rep, MSG_DONTWAIT) == (ssize_t)sizeof rep) atomic_fetch_add(&echoed, 1);
}
/* Host end of the wire: static-MAC UDP responder (--net-udp-peer) or L2 echo (--net-echo). */
static void *echo_thread(void *arg) {
    int fd = (int)(intptr_t)arg;
    while (!atomic_load(&vm.stop)) {
        struct pollfd p = {fd, POLLIN, 0};
        if (poll(&p, 1, 20) <= 0) continue;
        uint8_t f[2048], t[6];
        ssize_t r = recv(fd, f, sizeof f, MSG_DONTWAIT);
        if (r < 14) continue;
        if (opt.net_udp_peer) {
            handle_udp_peer_frame(fd, f, (size_t)r);
            continue;
        }
        if (!opt.net_echo) continue;
        memcpy(t, f, 6);
        memcpy(f, f + 6, 6);
        memcpy(f + 6, t, 6);
        if (send(fd, f, (size_t)r, MSG_DONTWAIT) == r) atomic_fetch_add(&echoed, 1);
    }
    return NULL;
}
static void inp_on_client_flush(void);
static void inp_on_overlay_flush(void);

static void gpu_write_ppm(const char *path, const uint32_t *px) {
    char tmp[PATH_MAX + 32];
    int tn = snprintf(tmp, sizeof tmp, "%s.tmp.%d", path, (int)getpid());
    if (tn < 0 || (size_t)tn >= sizeof tmp) return;
    (void)unlink(tmp);
    int fd = open(tmp, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0600);
    if (fd < 0) return;
    FILE *f = fdopen(fd, "wb");
    if (!f) {
        close(fd);
        (void)unlink(tmp);
        return;
    }
    int ok = fprintf(f, "P6\n%u %u\n255\n", VGPU_W, VGPU_H) > 0;
    for (uint32_t i = 0; ok && i < VGPU_W * VGPU_H; ++i) {
        uint8_t rgb[3] = {(uint8_t)(px[i] >> 16), (uint8_t)(px[i] >> 8), (uint8_t)(px[i])};
        if (fwrite(rgb, 1, 3, f) != 3) ok = 0;
    }
    if (ok && fflush(f) != 0) ok = 0;
    if (fclose(f) != 0) ok = 0;
    if (!ok || rename(tmp, path) != 0) (void)unlink(tmp);
}

static void gpu_notify(Vdev *v, unsigned qi) {
    Gpu *g = (Gpu *)v;
    if (qi != 0) return;
    Vq *q = &v->q[0];
    int head, done = 0, need_ppm = 0;
    while ((head = vd_pop(v, q)) >= 0) {
        uint64_t ca, ra;
        uint32_t cl, rl;
        uint16_t cf, cn, rf, rn;
        if (vd_desc(v, q, (uint32_t)head, &ca, &cl, &cf, &cn) != 0 || !(cf & VD_DESC_NEXT) || (cf & VD_DESC_WRITE) ||
            vd_desc(v, q, cn, &ra, &rl, &rf, &rn) != 0 || (rf & VD_DESC_NEXT) || !(rf & VD_DESC_WRITE) ||
            cl < 24 || rl < 24) {
            vd_fault(v, "bad virtio-gpu descriptor chain");
            return;
        }
        uint8_t *cmd = vd_gpa(v, ca, cl), *resp = vd_gpa(v, ra, rl);
        if (!cmd || !resp) {
            vd_fault(v, "virtio-gpu descriptor out of DMA aperture");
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
            uint32_t rid = 0;
            memcpy(&rid, cmd + 40, 4);
            ++g->flushes;
            if (opt.scanout_ppm) need_ppm = 1;
            if (opt.capstone && opt.inject_gpu_stall_ms > 0 && !g->stall_pending &&
                !atomic_exchange(&gpu_stall_injected, 1)) {
                g->stall_pending = 1;
                g->stall_head = (uint32_t)head;
                g->stall_used = used;
                g->stall_rtype = rtype;
                g->stall_resp_gpa = ra;
                g->stall_gen = v->reset_gen;
                g->stall_deadline_ns = now_ns() + (uint64_t)opt.inject_gpu_stall_ms * 1000000ull;
                ++v->requests;
                continue;
            }
            if (opt.capstone) {
                if (rid == VGPU_RES_CLIENT) {
                    g->seen_client_flush = 1;
                    inp_on_client_flush();
                } else if (rid == VGPU_RES_OVERLAY) {
                    if (g->seen_client_flush && !g->b1_logged) {
                        g->b1_logged = 1;
                        g->b1_wall_ns = now_ns() - vm_main_start_ns;
                    }
                    inp_on_overlay_flush();
                }
            }
        } else {
            rtype = VGPU_RESP_ERR_INVALID_PARAMETER;
        }
        memcpy(resp, &rtype, 4);
        vd_push_used(v, q, (uint32_t)head, used);
        ++v->requests;
        ++done;
    }
    uint32_t *ppm_snap = NULL;
    if (need_ppm && opt.scanout_ppm) {
        ppm_snap = malloc(sizeof g->scanout);
        if (ppm_snap) memcpy(ppm_snap, g->scanout, sizeof g->scanout);
    }
    if (done) vd_interrupt(v);
    if (ppm_snap) {
        pthread_mutex_unlock(&v->lock);
        gpu_write_ppm(opt.scanout_ppm, ppm_snap);
        free(ppm_snap);
        pthread_mutex_lock(&v->lock);
    }
}

static void gpu_reset(Vdev *v) {
    Gpu *g = (Gpu *)v;
    memset(g->res_pa, 0, sizeof g->res_pa);
    memset(g->res_len, 0, sizeof g->res_len);
    memset(g->res_w, 0, sizeof g->res_w);
    memset(g->res_h, 0, sizeof g->res_h);
    g->scanout_res = 0;
    g->seen_client_flush = 0;
    g->stall_pending = 0;
    memset(g->scanout, 0, sizeof g->scanout);
}

static void inp_build_groups(Inp *in) {
    in->ngroups = 0;
    int i = 0;
    while (i < opt.inp_ev_cnt && in->ngroups < MAX_INP_EVENTS) {
        if (i + 1 < opt.inp_ev_cnt && opt.inp_evs[i].type == 1 && opt.inp_evs[i + 1].type == 1 &&
            opt.inp_evs[i].code == opt.inp_evs[i + 1].code && opt.inp_evs[i].val == 1 &&
            opt.inp_evs[i + 1].val == 0) {
            i += 2;
        } else {
            i += 1;
        }
        in->group_end[in->ngroups++] = i;
    }
}

static void inp_reset_capstone_state(Inp *in) {
    in->pending = 0;
    in->delivered = 0;
    in->next_ev = 0;
    in->armed_end = 0;
    in->next_group = 0;
    in->client_flushed = 0;
    in->timer_active = 0;
    in->timer_deadline_ns = 0;
    in->overflow_armed = 0;
    in->overflow_burst_rem = 0;
    inp_build_groups(in);
}

static void inp_deliver(Inp *in) {
    if (!vd_live(&in->dev, 0)) return;
    if (!opt.capstone) {
        if (!in->pending) return;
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
            vd_fault(&in->dev, "bad virtio-input descriptor");
            return;
        }
        memcpy(dst, &in->ev_type, 2);
        memcpy(dst + 2, &in->ev_code, 2);
        memcpy(dst + 4, &in->ev_val, 4);
        in->pending = 0;
        ++in->delivered;
        vd_push_used(&in->dev, q, (uint32_t)head, 8);
        vd_interrupt(&in->dev);
        return;
    }
    Vq *q = &in->dev.q[0];
    int sent = 0;
    while (in->overflow_burst_rem > 0 || in->next_ev < in->armed_end) {
        int head = vd_pop(&in->dev, q);
        if (head < 0) break;
        uint64_t a;
        uint32_t l;
        uint16_t fl, nx;
        uint8_t *dst = NULL;
        if (vd_desc(&in->dev, q, (uint32_t)head, &a, &l, &fl, &nx) == 0 && fl == VD_DESC_WRITE && l >= 8)
            dst = vd_gpa(&in->dev, a, 8);
        if (!dst) {
            vd_fault(&in->dev, "bad virtio-input descriptor");
            return;
        }
        uint16_t ty, co;
        uint32_t va;
        if (in->overflow_burst_rem > 0) {
            ty = 1u;
            co = 30u; /* KEY_A synthetic burst for NEG-5E ring overflow */
            va = (uint32_t)(in->overflow_burst_rem & 1);
            --in->overflow_burst_rem;
        } else {
            InpEv ev = opt.inp_evs[in->next_ev++];
            ty = ev.type;
            co = ev.code;
            va = ev.val;
        }
        memcpy(dst, &ty, 2);
        memcpy(dst + 2, &co, 2);
        memcpy(dst + 4, &va, 4);
        ++in->delivered;
        vd_push_used(&in->dev, q, (uint32_t)head, 8);
        ++sent;
    }
    if (sent) vd_interrupt(&in->dev);
}

/* Called from gpu_notify with gpu.dev.lock held; follows strict lock order gpu.dev.lock -> inp.dev.lock. */
static void inp_on_client_flush(void) {
    pthread_mutex_lock(&inp.dev.lock);
    if (!inp.client_flushed) {
        inp.client_flushed = 1;
        if (opt.inject_inp_overflow && !inp.overflow_armed) {
            inp.overflow_armed = 1;
            inp.overflow_burst_rem = 48;
        }
        if (inp.next_group == 0 && inp.ngroups > 0) {
            inp.armed_end = inp.group_end[0];
            inp.next_group = 1;
        }
        inp_deliver(&inp);
    } else if (opt.input_delay_ms == 0 && !inp.timer_active && inp.next_group < inp.ngroups) {
        inp.armed_end = inp.group_end[inp.next_group++];
        inp_deliver(&inp);
    }
    pthread_mutex_unlock(&inp.dev.lock);
}

/* Called from gpu_notify with gpu.dev.lock held; cancels and restarts the delayed group timer on each overlay flush. */
static void inp_on_overlay_flush(void) {
    pthread_mutex_lock(&inp.dev.lock);
    if (opt.inject_inp_overflow && !inp.overflow_armed) {
        inp.overflow_armed = 1;
        inp.overflow_burst_rem = 48;
        inp_deliver(&inp);
    }
    if (inp.next_group < inp.ngroups) {
        int delay_ms = (inp.next_group == 1 && opt.tab_delay_ms >= 0) ? opt.tab_delay_ms : opt.input_delay_ms;
        if (delay_ms <= 0) {
            inp.timer_active = 0;
            inp.armed_end = inp.group_end[inp.next_group++];
            inp_deliver(&inp);
        } else {
            inp.timer_active = 1;
            inp.timer_deadline_ns = now_ns() + (uint64_t)delay_ms * 1000000ull;
        }
    }
    pthread_mutex_unlock(&inp.dev.lock);
}

static void *capstone_timer_thread(void *arg) {
    (void)arg;
    while (!atomic_load(&vm.stop)) {
        uint64_t now = now_ns();
        uint64_t next_dl = UINT64_MAX;
        pthread_mutex_lock(&gpu.dev.lock);
        if (!atomic_load(&vm.stop) && gpu.stall_pending) {
            if (now >= gpu.stall_deadline_ns) {
                gpu.stall_pending = 0;
                if (gpu.dev.reset_gen == gpu.stall_gen && vd_live(&gpu.dev, 0)) {
                    uint8_t *resp = vd_gpa(&gpu.dev, gpu.stall_resp_gpa, 4);
                    if (resp) memcpy(resp, &gpu.stall_rtype, 4);
                    vd_push_used(&gpu.dev, &gpu.dev.q[0], gpu.stall_head, gpu.stall_used);
                    vd_interrupt(&gpu.dev);
                }
            } else if (gpu.stall_deadline_ns < next_dl) {
                next_dl = gpu.stall_deadline_ns;
            }
        }
        pthread_mutex_unlock(&gpu.dev.lock);

        pthread_mutex_lock(&net.dev.lock);
        if (!atomic_load(&vm.stop) && net.tx_hold_pending) {
            if (now >= net.tx_hold_deadline_ns) {
                net.tx_hold_pending = 0;
                if (net.dev.reset_gen == net.tx_hold_gen && vd_live(&net.dev, 1)) {
                    vd_push_used(&net.dev, &net.dev.q[1], net.tx_hold_head, 0);
                    ++net.tx;
                    vd_interrupt(&net.dev);
                }
            } else if (net.tx_hold_deadline_ns < next_dl) {
                next_dl = net.tx_hold_deadline_ns;
            }
        }
        pthread_mutex_unlock(&net.dev.lock);

        pthread_mutex_lock(&inp.dev.lock);
        if (!atomic_load(&vm.stop) && inp.timer_active) {
            if (now >= inp.timer_deadline_ns) {
                inp.timer_active = 0;
                if (inp.next_group < inp.ngroups) {
                    inp.armed_end = inp.group_end[inp.next_group++];
                    inp_deliver(&inp);
                }
            } else if (inp.timer_deadline_ns < next_dl) {
                next_dl = inp.timer_deadline_ns;
            }
        }
        pthread_mutex_unlock(&inp.dev.lock);

        uint64_t sleep_ns = 2000000ull;
        if (next_dl != UINT64_MAX) {
            uint64_t cur = now_ns();
            if (next_dl <= cur) sleep_ns = 0;
            else if (next_dl - cur < sleep_ns) sleep_ns = next_dl - cur;
        }
        if (sleep_ns > 0) {
            struct timespec ts = {0, (long)sleep_ns};
            nanosleep(&ts, NULL);
        }
    }
    return NULL;
}

static void inp_notify(Vdev *v, unsigned qi) {
    if (qi == 0) inp_deliver((Inp *)v);
}
static void inp_reset(Vdev *v) {
    Inp *in = (Inp *)v;
    if (opt.capstone) inp_reset_capstone_state(in);
    else in->pending = 1;
}

static void vdev_setup(Vdev *v, const char *name, uint32_t id, uint32_t nq, int gsi,
                       uint64_t dma_lo, uint64_t dma_hi, uint64_t features) {
    pthread_mutex_init(&v->lock, NULL);
    pthread_cond_init(&v->drain_cond, NULL);
    v->name = name;
    v->device_id = id;
    v->nq = nq;
    v->dev_features = features;
    v->capstone_mode = opt.capstone;
    v->ram = vm.ram;
    v->dma_lo = dma_lo;
    v->dma_hi = dma_hi;
    v->vmfd = vm.vm;
    v->gsi = gsi;
}

/* ---- FloorPort host-file anti-rollback device (12-byte LE: magic="AOSF", u32 svn, u32 crc32c) ---- */
static int floor_prepare(void) {
    floor_dev.present = 0;
    floor_dev.lock_fd = -1;
    floor_dev.dir_fd = -1;
    floor_dev.status = FLOOR_STATUS_OK;
    pthread_mutex_init(&floor_dev.lock, NULL);
    if (!opt.floor_file) return 0;
    size_t plen = strlen(opt.floor_file);
    if (plen == 0 || plen + 32 >= sizeof floor_dev.path) {
        fprintf(stderr, "kvm_unified: invalid --floor-file path\n");
        return -1;
    }
    memcpy(floor_dev.path, opt.floor_file, plen + 1);
    char lock_path[PATH_MAX + 16];
    int ln = snprintf(lock_path, sizeof lock_path, "%s.lock", floor_dev.path);
    if (ln < 0 || (size_t)ln >= sizeof lock_path) return -1;
    floor_dev.lock_fd = open(lock_path, O_CREAT | O_RDWR | O_CLOEXEC | O_NOCTTY | O_NOFOLLOW, 0600);
    struct stat lst;
    if (floor_dev.lock_fd < 0 || fstat(floor_dev.lock_fd, &lst) != 0 || !S_ISREG(lst.st_mode)) {
        fprintf(stderr, "kvm_unified: cannot open floor lock %s\n", lock_path);
        if (floor_dev.lock_fd >= 0) close(floor_dev.lock_fd);
        floor_dev.lock_fd = -1;
        return -1;
    }
    if (flock(floor_dev.lock_fd, LOCK_EX | LOCK_NB) != 0) {
        fprintf(stderr, "kvm_unified: floor lock contention on %s\n", lock_path);
        close(floor_dev.lock_fd);
        floor_dev.lock_fd = -1;
        return -1;
    }
    int fd = open(floor_dev.path, O_RDONLY | O_CLOEXEC | O_NONBLOCK | O_NOCTTY);
    struct stat st;
    uint8_t buf[12];
    if (fd < 0 || fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size != 12) {
        fprintf(stderr, "kvm_unified: malformed or missing floor file %s\n", floor_dev.path);
        if (fd >= 0) close(fd);
        return -1;
    }
    ssize_t nr = read(fd, buf, sizeof buf);
    close(fd);
    if (nr != 12) {
        fprintf(stderr, "kvm_unified: short read on floor file %s\n", floor_dev.path);
        return -1;
    }
    uint32_t magic, svn, crc;
    memcpy(&magic, buf, 4);
    memcpy(&svn, buf + 4, 4);
    memcpy(&crc, buf + 8, 4);
    if (magic != FLOOR_MAGIC_LE || crc32c_buf(buf, 8) != crc) {
        fprintf(stderr, "kvm_unified: bad magic or CRC32C in floor file %s\n", floor_dev.path);
        return -1;
    }
    char dir_path[PATH_MAX];
    const char *slash = strrchr(floor_dev.path, '/');
    if (!slash) strcpy(dir_path, ".");
    else if (slash == floor_dev.path) strcpy(dir_path, "/");
    else {
        size_t dl = (size_t)(slash - floor_dev.path);
        memcpy(dir_path, floor_dev.path, dl);
        dir_path[dl] = 0;
    }
    floor_dev.dir_fd = open(dir_path, O_RDONLY | O_DIRECTORY | O_CLOEXEC);
    if (floor_dev.dir_fd < 0) {
        fprintf(stderr, "kvm_unified: cannot open floor directory %s\n", dir_path);
        return -1;
    }
    floor_dev.cur_svn = svn;
    floor_dev.status = FLOOR_STATUS_OK;
    floor_dev.present = 1;
    return 0;
}

static int floor_advance_locked(uint32_t new_svn) {
    if (new_svn <= floor_dev.cur_svn) {
        floor_dev.status = FLOOR_STATUS_ERR;
        return -1;
    }
    floor_dev.status = FLOOR_STATUS_BUSY;
    uint8_t buf[12];
    uint32_t magic = FLOOR_MAGIC_LE;
    memcpy(buf, &magic, 4);
    memcpy(buf + 4, &new_svn, 4);
    uint32_t crc = crc32c_buf(buf, 8);
    memcpy(buf + 8, &crc, 4);
    char tmp_path[PATH_MAX + 32];
    int tn = snprintf(tmp_path, sizeof tmp_path, "%s.tmp.%d", floor_dev.path, (int)getpid());
    if (tn < 0 || (size_t)tn >= sizeof tmp_path) {
        floor_dev.status = FLOOR_STATUS_ERR;
        return -1;
    }
    (void)unlink(tmp_path);
    int tfd = open(tmp_path, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC | O_NOCTTY, 0600);
    if (tfd < 0) {
        floor_dev.status = FLOOR_STATUS_ERR;
        return -1;
    }
    int ok = write(tfd, buf, sizeof buf) == 12 && fsync(tfd) == 0;
    if (close(tfd) != 0) ok = 0;
    if (!ok || rename(tmp_path, floor_dev.path) != 0) {
        unlink(tmp_path);
        floor_dev.status = FLOOR_STATUS_ERR;
        return -1;
    }
    /* Rename succeeded: new_svn is now live on disk even if directory fsync subsequently fails. */
    floor_dev.cur_svn = new_svn;
    if (fsync(floor_dev.dir_fd) != 0) {
        floor_dev.status = FLOOR_STATUS_ERR;
        return -1;
    }
    floor_dev.status = FLOOR_STATUS_OK;
    return 0;
}

static int floor_mmio(uint64_t off, int is_write, uint8_t *data, uint32_t len) {
    if (len != 4 || (off & 3) || off >= G_FLOOR_MMIO_SIZE) return -1;
    if (!floor_dev.present) {
        if (!is_write) {
            memset(data, 0, len);
            return 0;
        }
        return -1;
    }
    pthread_mutex_lock(&floor_dev.lock);
    int rc = 0;
    if (!is_write) {
        uint32_t val = 0;
        if (off == FLOOR_REG_MAGIC) val = FLOOR_MAGIC_LE;
        else if (off == FLOOR_REG_VERSION) val = 1u;
        else if (off == FLOOR_REG_CUR_SVN) val = floor_dev.cur_svn;
        else if (off == FLOOR_REG_STATUS) val = floor_dev.status;
        memcpy(data, &val, 4);
    } else if (off == FLOOR_REG_ADVANCE) {
        uint32_t val;
        memcpy(&val, data, 4);
        (void)floor_advance_locked(val);
    } else {
        rc = -1;
    }
    pthread_mutex_unlock(&floor_dev.lock);
    return rc;
}

/* ---- vCPUs ---- */
static void dump_vcpu(int i, const char *why) {
    struct kvm_regs r;
    struct kvm_sregs s;
    memset(&r, 0, sizeof r);
    memset(&s, 0, sizeof s);
    int gr = ioctl(vm.vcpu[i], KVM_GET_REGS, &r);
    int gs = ioctl(vm.vcpu[i], KVM_GET_SREGS, &s);
    if (gr < 0 || gs < 0) {
        fprintf(stderr, "kvm_unified: vcpu %d %s (KVM_GET_REGS/SREGS failed)\n", i, why);
        return;
    }
    fprintf(stderr, "kvm_unified: vcpu %d %s rip=%#llx rsp=%#llx cr2=%#llx cr3=%#llx cr4=%#llx\n", i, why,
            (unsigned long long)r.rip, (unsigned long long)r.rsp, (unsigned long long)s.cr2,
            (unsigned long long)s.cr3, (unsigned long long)s.cr4);
    uint64_t w[8];
    if (r.rsp >= 0x1000 && r.rsp <= G_RAM_SIZE - sizeof w) {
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
    if ((run->io.direction != KVM_EXIT_IO_IN && run->io.direction != KVM_EXIT_IO_OUT) ||
        (size != 1 && size != 2 && size != 4) || count == 0 || run->io.data_offset < sizeof *run ||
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
    if (opt.afs_sector_model && port == G_AFS_CUT_PORT && count == 1) {
        if (out && size == 2) {
            uint16_t v;
            memcpy(&v, data, 2);
            if (v & 0x100u) afs_cut_apply(blk.fd, v & 0xffu);
        } else if (!out && size == 4) {
            pthread_mutex_lock(&afs_cut_lock);
            uint32_t r = afs_cut_violations | (afs_cut_applied << 16);
            pthread_mutex_unlock(&afs_cut_lock);
            memcpy(data, &r, 4);
        }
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
    if (a >= G_TPM_CRB_MMIO && a < G_TPM_CRB_MMIO + G_TPM_CRB_SIZE) {
        if (vtpm_mmio(&g_vtpm, a - G_TPM_CRB_MMIO, run->mmio.is_write, run->mmio.data, run->mmio.len) == 0) return 0;
    }
    if (a >= G_FLOOR_MMIO && a < G_FLOOR_MMIO + G_FLOOR_MMIO_SIZE) {
        if (!g_vtpm.present &&
            floor_mmio(a - G_FLOOR_MMIO, run->mmio.is_write, run->mmio.data, run->mmio.len) == 0)
            return 0;
    }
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
static int set_cpuid_mt(int vcpu, int id);
static void *vcpu_main(void *arg) {
    int i = (int)(intptr_t)arg;
    pin_self(opt.pin[i]);
    if (i > 0 && set_cpuid_mt(vm.vcpu[i], i) != 0) {
        fprintf(stderr, "kvm_unified: vcpu %d KVM_SET_CPUID2: %s\n", i, strerror(errno));
        vm_finish(1, "KVM_SET_CPUID2 failed");
    }
    sigset_t kicks, cur;
    sigemptyset(&kicks);
    sigaddset(&kicks, SIGUSR1);
    pthread_sigmask(SIG_SETMASK, NULL, &cur);
    sigdelset(&cur, SIGUSR1);
    union {
        struct kvm_signal_mask sm;
        uint8_t raw[sizeof(struct kvm_signal_mask) + 8];
    } smbuf;
    memset(&smbuf, 0, sizeof smbuf);
    smbuf.sm.len = 8;
    memcpy(smbuf.sm.sigset, &cur, 8);
    if (ioctl(vm.vcpu[i], KVM_SET_SIGNAL_MASK, &smbuf.sm) != 0) pthread_sigmask(SIG_UNBLOCK, &kicks, NULL);
    pthread_barrier_wait(&vm.start);
    while (!atomic_load(&vm.stop)) {
        if (ioctl(vm.vcpu[i], KVM_RUN, 0) < 0) {
            if (errno == EINTR || errno == EAGAIN) {
                if (errno == EINTR && !atomic_load(&vm.stop)) {
                    struct timespec zero = {0, 0};
                    (void)sigtimedwait(&kicks, NULL, &zero);
                }
                continue;
            }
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
static struct kvm_cpuid2 *cached_cpuid = NULL;
static int fetch_supported_cpuid(void) {
    if (cached_cpuid) return 0;
    uint32_t nent = 128;
    for (int attempt = 0; attempt < 5; ++attempt, nent *= 2) {
        struct kvm_cpuid2 *c = calloc(1, sizeof *c + nent * sizeof(struct kvm_cpuid_entry2));
        if (!c) return -1;
        c->nent = nent;
        if (ioctl(vm.kvm, KVM_GET_SUPPORTED_CPUID, c) == 0) {
            for (uint32_t k = 0; k < c->nent; ++k) {
                struct kvm_cpuid_entry2 *e = &c->entries[k];
                if (e->function == 7 && e->index == 0) {
                    if (opt.mask_smap) e->ebx &= ~(1u << 20); /* CPUID.7.0:EBX.SMAP */
                    if (opt.mask_umip) e->ecx &= ~(1u << 2);  /* CPUID.7.0:ECX.UMIP */
                }
            }
            cached_cpuid = c;
            return 0;
        }
        int err = errno;
        free(c);
        if (err != E2BIG) {
            errno = err;
            return -1;
        }
    }
    errno = E2BIG;
    return -1;
}
static int set_cpuid(int vcpu, int id) {
    if (!cached_cpuid && fetch_supported_cpuid() != 0) return -1;
    for (uint32_t k = 0; k < cached_cpuid->nent; ++k) {
        struct kvm_cpuid_entry2 *e = &cached_cpuid->entries[k];
        if (e->function == 1) e->ebx = (e->ebx & 0x00ffffffu) | ((uint32_t)id << 24);
        if (e->function == 0xb || e->function == 0x1f) e->edx = (uint32_t)id;
    }
    return ioctl(vcpu, KVM_SET_CPUID2, cached_cpuid);
}
/* Thread-safe per-AP CPUID setup using a local copy of cached_cpuid so APs run KVM_SET_CPUID2 in parallel. */
static int set_cpuid_mt(int vcpu, int id) {
    if (!cached_cpuid) return -1;
    size_t bytes = sizeof(struct kvm_cpuid2) + cached_cpuid->nent * sizeof(struct kvm_cpuid_entry2);
    struct kvm_cpuid2 *c = malloc(bytes);
    if (!c) return -1;
    memcpy(c, cached_cpuid, bytes);
    for (uint32_t k = 0; k < c->nent; ++k) {
        struct kvm_cpuid_entry2 *e = &c->entries[k];
        if (e->function == 1) e->ebx = (e->ebx & 0x00ffffffu) | ((uint32_t)id << 24);
        if (e->function == 0xb || e->function == 0x1f) e->edx = (uint32_t)id;
    }
    int r = ioctl(vcpu, KVM_SET_CPUID2, c);
    int e = errno;
    free(c);
    errno = e;
    return r;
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
typedef struct {
    int rc;
    int err;
} VmPrepRes;

/* Overlaps guest RAM allocation (2 MiB THP-aligned), kernel SHA-256, ELF copy, and KVM_GET_SUPPORTED_CPUID
 * with KVM_CREATE_VM / IRQCHIP / vCPU creation; joined before main touches vm.ram, kimg_sha256, or cached_cpuid. */
static void *vm_prep_thread(void *arg) {
    VmPrepRes *res = (VmPrepRes *)arg;
    res->rc = 0;
    res->err = 0;
    size_t align = 2u << 20;
    uint8_t *raw = mmap(NULL, G_RAM_SIZE + align, PROT_READ | PROT_WRITE,
                        MAP_PRIVATE | MAP_ANONYMOUS | MAP_NORESERVE, -1, 0);
    if (raw == MAP_FAILED) {
        res->rc = -1;
        res->err = errno;
        return NULL;
    }
    uintptr_t base = ((uintptr_t)raw + align - 1) & ~(uintptr_t)(align - 1);
    size_t head = base - (uintptr_t)raw;
    if (head) munmap(raw, head);
    size_t tail = align - head;
    if (tail) munmap((uint8_t *)(base + G_RAM_SIZE), tail);
    vm.ram = (uint8_t *)base;
#ifdef MADV_HUGEPAGE
    (void)madvise(vm.ram, G_RAM_SIZE, MADV_HUGEPAGE);
#endif
    if (opt.capstone) sha256_buf(kimg.img, (size_t)kimg.size, kimg_sha256);
    elf_copy(&kimg, vm.ram); /* validated by elf_prepare before the KVM device opened */
    if (fetch_supported_cpuid() != 0) {
        res->rc = -2;
        res->err = errno;
    }
    return NULL;
}

static int vm_create(void) {
    vm.kvm = open(opt.kvm_dev, O_RDWR | O_CLOEXEC | O_NONBLOCK | O_NOCTTY);
    if (vm.kvm < 0) {
        int e = errno;
        if (e == ENOENT || e == ENODEV || e == EACCES || e == EPERM || e == EISDIR || e == ENXIO || e == ENOTDIR) {
            fprintf(stderr, "[SKIP] kvm_unified: %s unavailable: %s\n", opt.kvm_dev, strerror(e));
            return EXIT_NO_KVM;
        }
        fprintf(stderr, "kvm_unified: open %s: %s\n", opt.kvm_dev, strerror(e));
        return 1;
    }
    struct stat kst;
    if (fstat(vm.kvm, &kst) != 0 || !S_ISCHR(kst.st_mode)) {
        fprintf(stderr, "[SKIP] kvm_unified: %s is not a character device\n", opt.kvm_dev);
        close(vm.kvm);
        vm.kvm = -1;
        return EXIT_NO_KVM;
    }
    int api = ioctl(vm.kvm, KVM_GET_API_VERSION, 0);
    if (api < 0 && (errno == ENOTTY || errno == EINVAL)) {
        fprintf(stderr, "[SKIP] kvm_unified: %s is not a KVM device: %s\n", opt.kvm_dev, strerror(errno));
        close(vm.kvm);
        vm.kvm = -1;
        return EXIT_NO_KVM;
    }
    if (api != 12 || ioctl(vm.kvm, KVM_CHECK_EXTENSION, KVM_CAP_IRQCHIP) <= 0)
        return fprintf(stderr, "kvm_unified: KVM API 12 with KVM_CAP_IRQCHIP required\n"), 1;
    uint64_t entry = kimg.entry;
    kimg_size = kimg.size;
    VmPrepRes prep = {0, 0};
    pthread_t pt;
    int prep_async = pthread_create(&pt, NULL, vm_prep_thread, &prep) == 0;
    vm.vm = ioctl(vm.kvm, KVM_CREATE_VM, 0);
    if (vm.vm < 0 || ioctl(vm.vm, KVM_SET_TSS_ADDR, 0xfffbd000ul) != 0) {
        int e = errno;
        if (prep_async) pthread_join(pt, NULL);
        errno = e;
        return perror("KVM_CREATE_VM"), 1;
    }
    if (ioctl(vm.vm, KVM_CREATE_IRQCHIP, 0) != 0) {
        int e = errno;
        if (prep_async) pthread_join(pt, NULL);
        errno = e;
        return perror("KVM_CREATE_IRQCHIP"), 1;
    }
    int msz = ioctl(vm.kvm, KVM_GET_VCPU_MMAP_SIZE, 0);
    if (msz < (int)sizeof(struct kvm_run)) {
        if (prep_async) pthread_join(pt, NULL);
        return fprintf(stderr, "kvm_unified: bad vCPU mapping size\n"), 1;
    }
    vm.run_size = (size_t)msz;
    vm.ncpu = opt.cpus;
    for (int i = 0; i < vm.ncpu; ++i) {
        vm.vcpu[i] = ioctl(vm.vm, KVM_CREATE_VCPU, i);
        if (vm.vcpu[i] < 0) {
            int e = errno;
            if (prep_async) pthread_join(pt, NULL);
            errno = e;
            return perror("KVM_CREATE_VCPU"), 1;
        }
        vm.run[i] = mmap(NULL, vm.run_size, PROT_READ | PROT_WRITE, MAP_SHARED, vm.vcpu[i], 0);
        if (vm.run[i] == MAP_FAILED) {
            int e = errno;
            if (prep_async) pthread_join(pt, NULL);
            errno = e;
            return perror("vcpu setup"), 1;
        }
    }
    if (prep_async) pthread_join(pt, NULL);
    else vm_prep_thread(&prep);
    if (prep.rc != 0) {
        errno = prep.err;
        return perror(prep.rc == -1 ? "mmap guest RAM" : "KVM_GET_SUPPORTED_CPUID"), 1;
    }
    struct kvm_userspace_memory_region region = {0, 0, 0, G_RAM_SIZE, (uint64_t)(uintptr_t)vm.ram};
    if (ioctl(vm.vm, KVM_SET_USER_MEMORY_REGION, &region) != 0) return perror("KVM_SET_USER_MEMORY_REGION"), 1;
    /* Set CPUID on BSP here (APs 1..ncpu-1 set CPUID in parallel on their pinned threads before vm.start). */
    if (set_cpuid(vm.vcpu[0], 0) != 0) return perror("vcpu setup"), 1;
    long khz = ioctl(vm.vcpu[0], KVM_GET_TSC_KHZ, 0);
    if (khz <= 0) return fprintf(stderr, "kvm_unified: KVM_GET_TSC_KHZ failed\n"), 1;
    vm.tsc_khz = (uint64_t)khz;
    write_start_info(vm.ncpu);
    if (bsp_regs(entry) != 0) return perror("BSP registers"), 1;
    return 0;
}

static void usage(void);
/* Strict decimal integer in [lo, hi]: ASCII digits only (no sign, whitespace, or leading zero). */
static uint64_t opt_u64(const char *s, uint64_t lo, uint64_t hi) {
    uint64_t v = 0;
    if (s[0] < '0' || s[0] > '9' || (s[0] == '0' && s[1])) usage();
    for (const char *p = s; *p; ++p) {
        if (*p < '0' || *p > '9') usage();
        uint64_t d = (uint64_t)(*p - '0');
        if (d > hi || v > (hi - d) / 10ull) usage();
        v = v * 10ull + d;
    }
    if (v < lo || v > hi) usage();
    return v;
}
static int opt_int(const char *s, long lo, long hi) { return (int)opt_u64(s, (uint64_t)lo, (uint64_t)hi); }
static const char *opt_path(const char *s) {
    if (!s[0] || !strncmp(s, "--", 2)) usage();
    return s;
}
static void opt_flag(int *flag) {
    if (*flag) usage();
    *flag = 1;
}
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
static void parse_input_event(const char *s) {
    if (opt.inp_ev_cnt >= MAX_INP_EVENTS) usage();
    const char *c1 = strchr(s, ':');
    if (!c1) usage();
    const char *c2 = strchr(c1 + 1, ':');
    if (!c2 || strchr(c2 + 1, ':')) usage();
    char b0[16], b1[16];
    size_t l0 = (size_t)(c1 - s), l1 = (size_t)(c2 - (c1 + 1));
    if (l0 == 0 || l0 >= sizeof b0 || l1 == 0 || l1 >= sizeof b1) usage();
    memcpy(b0, s, l0);
    b0[l0] = 0;
    memcpy(b1, c1 + 1, l1);
    b1[l1] = 0;
    InpEv *ev = &opt.inp_evs[opt.inp_ev_cnt++];
    ev->type = (uint16_t)opt_u64(b0, 0, 65535ull);
    ev->code = (uint16_t)opt_u64(b1, 0, 65535ull);
    ev->val = (uint32_t)opt_u64(c2 + 1, 0, 4294967295ull);
}
/* Snapshots a bounded (16 MiB) regular script file completely; O_NONBLOCK avoids blocking on a FIFO. */
static char *read_text(const char *path, size_t *len) {
    int fd = open(path, O_RDONLY | O_CLOEXEC | O_NONBLOCK | O_NOCTTY);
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
    buf[want] = 0;
    *len = want;
    return buf;
}
static void parse_udp_peer(const char *s) {
    const char *p = s;
    for (int i = 0; i < 4; ++i) {
        if (*p < '0' || *p > '9') usage();
        if (*p == '0' && p[1] >= '0' && p[1] <= '9') usage();
        unsigned v = 0;
        while (*p >= '0' && *p <= '9') {
            v = v * 10u + (unsigned)(*p++ - '0');
            if (v > 255u) usage();
        }
        opt.udp_peer_ip[i] = (uint8_t)v;
        if (i < 3) {
            if (*p++ != '.') usage();
        } else {
            if (*p++ != ':') usage();
        }
    }
    if (*p < '0' || *p > '9' || (*p == '0' && p[1] >= '0' && p[1] <= '9')) usage();
    unsigned port = 0;
    while (*p >= '0' && *p <= '9') {
        port = port * 10u + (unsigned)(*p++ - '0');
        if (port > 65535u) usage();
    }
    if (*p != '\0' || port < 1u) usage();
    opt.udp_peer_port = (uint16_t)port;
    opt.net_udp_peer = 1;
}
static void usage(void) {
    fprintf(stderr,
            "Usage: kvm_unified --kernel ELF [--cpus 1..4] [--disk FILE] [--net-echo] [--pin C0,C1,..]\n"
            "       [--script FILE | --script-text TEXT] [--timeout SEC] [--blk-delay-ms MS]\n"
            "       [--scanout-ppm FILE] [--input-event T:C:V] [--input-delay-ms MS] [--tab-delay-ms MS] [--quiet] [--kvm-dev PATH]\n"
            "       [--nosmap] [--noumip] [--capstone] [--floor-file PATH] [--capstone-test NAME]\n"
            "       [--net-udp-peer IP:PORT] [--net-peer-silent] [--inject-net-tx-hold]\n"
            "       [--inject-blk-stall-ms MS] [--inject-stale-blk-worker]\n"
            "       [--inject-gpu-stall-ms MS] [--inject-inp-overflow]\n"
            "       [--tpm-file PATH] [--tpm-seed HEX64] [--inject-tpm-timeout] [--inject-tpm-tamper]\n"
            "       [--inject-tpm-dirsync-fail] [--inject-tpm-stall-ms MS] [--afs-sector-model]\n");
    exit(2);
}
static int parse_hex32(const char *s, uint8_t out[32]) {
    if (!s || strlen(s) != 64) return -1;
    for (int i = 0; i < 32; i++) {
        unsigned hi = 0, lo = 0;
        char c0 = s[i * 2], c1 = s[i * 2 + 1];
        if (c0 >= '0' && c0 <= '9') hi = (unsigned)(c0 - '0');
        else if (c0 >= 'a' && c0 <= 'f') hi = (unsigned)(c0 - 'a' + 10);
        else if (c0 >= 'A' && c0 <= 'F') hi = (unsigned)(c0 - 'A' + 10);
        else return -1;
        if (c1 >= '0' && c1 <= '9') lo = (unsigned)(c1 - '0');
        else if (c1 >= 'a' && c1 <= 'f') lo = (unsigned)(c1 - 'a' + 10);
        else if (c1 >= 'A' && c1 <= 'F') lo = (unsigned)(c1 - 'A' + 10);
        else return -1;
        out[i] = (uint8_t)((hi << 4) | lo);
    }
    return 0;
}
static void parse_args(int argc, char **argv) {
    enum {
        S_KERNEL, S_CPUS, S_DISK, S_SCRIPT, S_TEXT, S_TIMEOUT, S_DELAY, S_PPM, S_INP, S_INPDELAY, S_TABDELAY, S_PIN, S_KVM,
        S_FLOOR, S_CAPTEST, S_STALL, S_GPUSTALL, S_UDPPEER, S_TPMFILE, S_TPMSEED, S_TPMSTALL, S_N
    };
    int seen[S_N] = {0};
    opt.cpus = 1;
    opt.timeout = 120;
    opt.tab_delay_ms = -1;
    opt.kvm_dev = "/dev/kvm";
    for (int i = 0; i < MAX_CPUS; ++i) opt.pin[i] = -1;
    for (int i = 1; i < argc; ++i) {
        const char *a = argv[i], *v = i + 1 < argc ? argv[i + 1] : NULL;
        int slot = !strcmp(a, "--kernel") ? S_KERNEL : !strcmp(a, "--cpus") ? S_CPUS : !strcmp(a, "--disk") ? S_DISK
                   : !strcmp(a, "--script") ? S_SCRIPT : !strcmp(a, "--script-text") ? S_TEXT
                   : !strcmp(a, "--timeout") ? S_TIMEOUT : !strcmp(a, "--blk-delay-ms") ? S_DELAY
                   : !strcmp(a, "--scanout-ppm") ? S_PPM : !strcmp(a, "--input-event") ? S_INP
                   : !strcmp(a, "--input-delay-ms") ? S_INPDELAY
                   : !strcmp(a, "--tab-delay-ms") ? S_TABDELAY
                   : !strcmp(a, "--pin") ? S_PIN : !strcmp(a, "--kvm-dev") ? S_KVM
                   : !strcmp(a, "--floor-file") ? S_FLOOR : !strcmp(a, "--capstone-test") ? S_CAPTEST
                   : !strcmp(a, "--inject-blk-stall-ms") ? S_STALL
                   : !strcmp(a, "--inject-gpu-stall-ms") ? S_GPUSTALL
                   : !strcmp(a, "--net-udp-peer") ? S_UDPPEER
                   : !strcmp(a, "--tpm-file") ? S_TPMFILE
                   : !strcmp(a, "--tpm-seed") ? S_TPMSEED
                   : !strcmp(a, "--inject-tpm-stall-ms") ? S_TPMSTALL : -1;
        if (!strcmp(a, "--net-echo")) opt_flag(&opt.net_echo);
        else if (!strcmp(a, "--quiet")) opt_flag(&opt.quiet);
        else if (!strcmp(a, "--nosmap")) opt_flag(&opt.mask_smap);
        else if (!strcmp(a, "--noumip")) opt_flag(&opt.mask_umip);
        else if (!strcmp(a, "--capstone")) opt_flag(&opt.capstone);
        else if (!strcmp(a, "--inject-stale-blk-worker")) opt_flag(&opt.inject_stale_blk_worker);
        else if (!strcmp(a, "--inject-inp-overflow")) opt_flag(&opt.inject_inp_overflow);
        else if (!strcmp(a, "--net-peer-silent")) opt_flag(&opt.net_peer_silent);
        else if (!strcmp(a, "--inject-net-tx-hold")) opt_flag(&opt.inject_net_tx_hold);
        else if (!strcmp(a, "--inject-tpm-timeout")) opt_flag(&opt.inject_tpm_timeout);
        else if (!strcmp(a, "--inject-pq-reject")) opt.capstone_test = "v21_pq_reject";
        else if (!strcmp(a, "--inject-tpm-tamper")) opt_flag(&opt.inject_tpm_tamper);
        else if (!strcmp(a, "--inject-tpm-dirsync-fail")) opt_flag(&opt.inject_tpm_dirsync_fail);
        else if (!strcmp(a, "--afs-sector-model")) opt_flag(&opt.afs_sector_model);
        else if (slot < 0 || !v || (slot != S_INP && seen[slot]++)) usage();
        else {
            ++i;
            switch (slot) {
            case S_KERNEL: opt.kernel = opt_path(v); break;
            case S_CPUS: opt.cpus = opt_int(v, 1, MAX_CPUS); break;
            case S_DISK: opt.disk = opt_path(v); break;
            case S_SCRIPT: opt.script_path = opt_path(v); break;
            case S_TEXT: opt.script_text = v; break;
            case S_TIMEOUT: opt.timeout = opt_int(v, 1, 3600); break;
            case S_DELAY: opt.blk_delay_ms = opt_int(v, 0, 5000); break;
            case S_PPM: opt.scanout_ppm = opt_path(v); break;
            case S_INP: parse_input_event(v); break;
            case S_INPDELAY: opt.input_delay_ms = opt_int(v, 0, 5000); break;
            case S_TABDELAY: opt.tab_delay_ms = opt_int(v, 0, 5000); break;
            case S_PIN: parse_pins(v); break;
            case S_FLOOR: opt.floor_file = opt_path(v); break;
            case S_CAPTEST: opt.capstone_test = opt_path(v); break;
            case S_STALL: opt.inject_blk_stall_ms = opt_int(v, 0, 5000); break;
            case S_GPUSTALL: opt.inject_gpu_stall_ms = opt_int(v, 0, 5000); break;
            case S_UDPPEER: parse_udp_peer(v); break;
            case S_TPMFILE: opt.tpm_file = opt_path(v); break;
            case S_TPMSEED: opt.tpm_seed = v; break;
            case S_TPMSTALL: opt.inject_tpm_stall_ms = opt_int(v, 0, 5000); break;
            default: opt.kvm_dev = opt_path(v); break;
            }
        }
    }
    if (!opt.kernel || opt.cpus < 1 || opt.cpus > MAX_CPUS || opt.timeout < 1 || (seen[S_SCRIPT] && seen[S_TEXT]) ||
        (opt.net_echo && opt.net_udp_peer))
        usage();
    if (!opt.capstone &&
        (seen[S_STALL] || opt.inject_stale_blk_worker || opt.capstone_test || seen[S_INPDELAY] || seen[S_TABDELAY] ||
         seen[S_GPUSTALL] || opt.inject_inp_overflow || opt.inp_ev_cnt > 1 ||
         seen[S_UDPPEER] || opt.net_peer_silent || opt.inject_net_tx_hold ||
         seen[S_TPMFILE] || seen[S_TPMSEED] || opt.inject_tpm_timeout || opt.inject_tpm_tamper ||
         opt.inject_tpm_dirsync_fail || seen[S_TPMSTALL]))
        usage();
    if (opt.afs_sector_model && !opt.capstone_test) usage(); /* test-only cut model */
    if (opt.tpm_seed) {
        uint8_t tmp_seed[32];
        if (!opt.tpm_file || parse_hex32(opt.tpm_seed, tmp_seed) != 0) usage();
    }
    if (opt.capstone_test) {
        size_t n = strlen(opt.capstone_test);
        if (n == 0 || n >= 64) usage();
        for (size_t i = 0; i < n; ++i) {
            char c = opt.capstone_test[i];
            if (!((c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '_' || c == '-')) usage();
        }
        if (capstone_test_id(opt.capstone_test) == 0) usage();
    }
}
/* Opens and validates --disk as a regular file (>= 512 bytes) before /dev/kvm is opened; O_NONBLOCK avoids FIFO hang. */
static int disk_prepare(void) {
    blk.fd = -1;
    if (!opt.disk) return 0;
    blk.fd = open(opt.disk, O_RDWR | O_CLOEXEC | O_NONBLOCK | O_NOCTTY);
    struct stat st;
    if (blk.fd < 0 || fstat(blk.fd, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size < 512) {
        if (blk.fd >= 0) close(blk.fd);
        blk.fd = -1;
        return fprintf(stderr, "kvm_unified: cannot open disk %s\n", opt.disk), -1;
    }
    blk.sectors = (uint64_t)st.st_size / 512;
    return 0;
}
static int devices_create(int sv[2]) {
    if (opt.disk) {
        vdev_setup(&blk.dev, "virtio-blk", 2, 1, GSI_BLK, G_DMA_BLK_LO, G_DMA_BLK_HI,
                   VD_FEATURES | VIRTIO_BLK_F_FLUSH);
        memcpy(blk.dev.config, &blk.sectors, 8);
        blk.dev.notify = blk_notify;
        blk.dev.reset = blk_reset;
        pthread_cond_init(&blk.cond, NULL);
    }
    if (socketpair(AF_UNIX, SOCK_DGRAM | SOCK_CLOEXEC, 0, sv) != 0) return perror("socketpair"), -1;
    net.fd = sv[0];
    vdev_setup(&net.dev, "virtio-net", 1, 2, GSI_NET, G_DMA_NET_LO, G_DMA_NET_HI, VD_FEATURES);
    static const uint8_t mac[6] = {GUEST_MAC_BYTES};
    memcpy(net.dev.config, mac, 6);
    net.dev.notify = net_notify;
    net.dev.reset = net_reset;
    vdev_setup(&gpu.dev, "virtio-gpu", 16, 1, GSI_GPU, G_DMA_GPU_LO, G_DMA_GPU_HI, VD_FEATURES);
    gpu.dev.notify = gpu_notify;
    gpu.dev.reset = gpu_reset;
    vdev_setup(&inp.dev, "virtio-input", 18, 1, GSI_INP, G_DMA_INP_LO, G_DMA_INP_HI, VD_FEATURES);
    if (opt.capstone) {
        inp_reset_capstone_state(&inp);
    } else {
        inp.ev_type = opt.inp_ev_cnt > 0 ? opt.inp_evs[0].type : 1u;
        inp.ev_code = opt.inp_ev_cnt > 0 ? opt.inp_evs[0].code : 28u;
        inp.ev_val = opt.inp_ev_cnt > 0 ? opt.inp_evs[0].val : 1u;
        inp.pending = 1;
    }
    inp.dev.notify = inp_notify;
    inp.dev.reset = inp_reset;
    return 0;
}

int main(int argc, char **argv) {
    vm_main_start_ns = now_ns();
    parse_args(argc, argv);
    setvbuf(stdout, NULL, _IOLBF, 0);
    struct sigaction sa;
    memset(&sa, 0, sizeof sa);
    sa.sa_handler = on_kick;
    sigaction(SIGUSR1, &sa, NULL);
    signal(SIGPIPE, SIG_IGN);
    sigset_t kicks;
    sigemptyset(&kicks);
    sigaddset(&kicks, SIGUSR1);
    pthread_sigmask(SIG_BLOCK, &kicks, NULL);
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
    if (elf_prepare(opt.kernel, &kimg) != 0) return 1;
    if (disk_prepare() != 0) return 1;
    if (floor_prepare() != 0) return 1;
    if (opt.tpm_file) {
        /* M1: Configure seed and inject flags BEFORE vtpm_init spawns the worker thread. */
        memset(&g_vtpm, 0, sizeof g_vtpm);
        if (opt.tpm_seed) {
            parse_hex32(opt.tpm_seed, g_vtpm.seed);
            g_vtpm.has_seed = 1;
        }
        g_vtpm.inject_timeout = opt.inject_tpm_timeout;
        g_vtpm.inject_tamper = opt.inject_tpm_tamper;
        g_vtpm.inject_dirsync_fail = opt.inject_tpm_dirsync_fail;
        g_vtpm.inject_stall_ms = opt.inject_tpm_stall_ms;
        if (vtpm_init(&g_vtpm, opt.tpm_file) != 0) {
            fprintf(stderr, "kvm_unified: failed to init vTPM %s\n", opt.tpm_file);
            return 1;
        }
    }
    int rc = vm_create(), sv[2];
    if (rc) return rc;
    if (devices_create(sv) != 0) return 1;
    pthread_t bt = 0, rt, et, ct = 0;
    if ((opt.disk && pthread_create(&bt, NULL, blk_thread, NULL) != 0) ||
        pthread_create(&rt, NULL, net_rx_thread, NULL) != 0 ||
        pthread_create(&et, NULL, echo_thread, (void *)(intptr_t)sv[1]) != 0 ||
        (opt.capstone && pthread_create(&ct, NULL, capstone_timer_thread, NULL) != 0))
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
        pthread_cond_broadcast(&blk.dev.drain_cond);
        pthread_mutex_unlock(&blk.dev.lock);
        pthread_join(bt, NULL);
    }
    if (ct) pthread_join(ct, NULL);
    pthread_join(rt, NULL);
    pthread_join(et, NULL);
    pthread_mutex_lock(&com1.lock);
    com1_flush_locked(0);
    pthread_mutex_unlock(&com1.lock);
    int code = atomic_load(&vm.exit_code);
    if (opt.net_udp_peer)
        fprintf(stderr,
                "kvm_unified: %s (exit %d; blk_reqs=%" PRIu64 " blk_irqs=%" PRIu64 " net_tx=%" PRIu64
                " net_rx=%" PRIu64 " net_irqs=%" PRIu64 " echoed=%llu udp_rx=%llu vnet_gpa_ok=%d)\n",
                vm.why, code, blk.dev.requests, blk.dev.irqs, net.tx, net.rx, net.dev.irqs,
                (unsigned long long)atomic_load(&echoed), (unsigned long long)atomic_load(&udp_peer_rx),
                atomic_load(&net_gpa_checked));
    else
        fprintf(stderr,
                "kvm_unified: %s (exit %d; blk_reqs=%" PRIu64 " blk_irqs=%" PRIu64 " net_tx=%" PRIu64
                " net_rx=%" PRIu64 " net_irqs=%" PRIu64 " echoed=%llu)\n",
                vm.why, code, blk.dev.requests, blk.dev.irqs, net.tx, net.rx, net.dev.irqs,
                (unsigned long long)atomic_load(&echoed));
    if (opt.capstone && gpu.b1_logged)
        fprintf(stderr, "cap_b1_wall_us=%" PRIu64 "\n", (uint64_t)(gpu.b1_wall_ns / 1000u));
    vtpm_shutdown(&g_vtpm);
    return code;
}
