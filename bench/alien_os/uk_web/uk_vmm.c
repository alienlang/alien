/* bench/alien_os/uk_web/uk_vmm.c -- Thin /dev/kvm + vhost-net VMM for AlienOS web unikernels.
 *
 * Host boundary shim only: pure VMM logic (CLI parser, guest layout, vhost kick and halt planners, CPUID/SIMD masks,
 * sregs/regs, virtqueue and feature checks, VirtIO-MMIO routing and state machine with BCFG, page tables, ELF64
 * validation, boot-block and PAL_META writers, prefault planner and KVM_PRE_FAULT_MEMORY progress checks, TSC check,
 * eBPF steering programs and bpf_attr records, rtnetlink, TAP claim address, UK_* report formatting) lives in
 * freestanding Typed Alien-S (uk_vmm_leaves.aln, verified --strict-unpriv --target x86-64-none).
 */
#define _GNU_SOURCE
#include <cpuid.h>
#include <errno.h>
#include <fcntl.h>
#include <linux/bpf.h>
#include <linux/if.h>
#include <linux/if_link.h>
#include <linux/if_tun.h>
#include <linux/kvm.h>
#include <linux/rtnetlink.h>
#include <linux/vhost.h>
#include <poll.h>
#include <pthread.h>
#include <sched.h>
#include <signal.h>
#include <stdatomic.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/eventfd.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <sys/prctl.h>
#include <sys/random.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/syscall.h>
#include <sys/un.h>
#include <time.h>
#include <unistd.h>

/* Guest physical layouts (Wave 2 flat + Wave 3 ELF64 W^X). */
enum { MAX_CPUS = 8, CLI_BYTES = 608, EV_READY = 1 };
/* Byte offsets in a queue's K-QLEN region (uk_guest_layout.aln K-*): boot TSC stamps, TX used ring. */
enum { BP_TBOOT = 1344, Q_TXU = 24576 };
static const uint64_t PT_GPA = 0x1000ULL, PAL_META_GPA = 0x10000ULL, CODE_GPA_FLAT = 0x100000ULL;
static const uint64_t ELF_MAX_BYTES = 6ULL << 20, ELF_TEXT_BASE = 0x400000ULL, SHARED_GPA_FLAT = 0x200000ULL;
static const uint64_t Q_LEN = 0x800000ULL, MMIO_GPA = 0xd0000000ULL, MMIO_STRIDE = 0x1000;
static const uint64_t F_CSUM = 1, F_GUEST_CSUM = 2, F_MAC = 32, F_HOST_TSO4 = 2048, F_VERSION_1 = 1ULL << 32;

/* Typed Alien-S leaves linked from uk_vmm_leaves.o (prototypes generated via --emit-header). */
#include "uk_vmm_leaves.h"

typedef unsigned long long ull; /* printf %llu */

struct vq {
  uint32_t num, ready;
  uint64_t desc, drv, dev;
};

struct vdev_regs {
  uint32_t status, dfsel, gfsel, qsel, configured, pad;
  uint64_t gfeat;
  struct vq q[2];
};

struct rtnl_link_info {
  uint32_t ifidx, flags, is_tun, have_numq, numq, have_disq, disq;
  char canon[IFNAMSIZ];
  uint32_t pad;
};

_Static_assert(sizeof(struct vq) == 32 && sizeof(struct vdev_regs) == 96 && offsetof(struct vdev_regs, q) == 32,
               "vdev_regs ABI must match uk_vmm_leaves.aln");
_Static_assert(sizeof(struct rtnl_link_info) == 48 && offsetof(struct rtnl_link_info, canon) == 28,
               "rtnl_link_info ABI must match uk_vmm_leaves.aln");
_Static_assert(sizeof(struct kvm_cpuid_entry2) == 40 && offsetof(struct kvm_cpuid_entry2, eax) == 12 &&
               offsetof(struct kvm_cpuid_entry2, edx) == 24 && RTM_GETLINK == 18 && RTM_NEWLINK == 16 &&
               IFLA_ALT_IFNAME == 53 && IFF_UP == 1 && sizeof(struct kvm_sregs) == 312 &&
               sizeof(struct kvm_segment) == 24 && offsetof(struct kvm_sregs, efer) == 264 &&
               sizeof(struct kvm_regs) == 144 && offsetof(struct kvm_regs, rdi) == 40 &&
               offsetof(struct kvm_regs, r8) == 64 && offsetof(struct kvm_regs, rip) == 128 && EINTR == 4 &&
               EAGAIN == 11 && ENOSYS == 38 && EOPNOTSUPP == 95 && BPF_MAP_TYPE_ARRAY == 2 &&
               BPF_PROG_TYPE_SOCKET_FILTER == 1 && offsetof(union bpf_attr, max_entries) == 12 &&
               offsetof(union bpf_attr, insns) == 8 && offsetof(union bpf_attr, license) == 16 &&
               offsetof(union bpf_attr, log_buf) == 32 && sizeof(union bpf_attr) >= 40 && AF_UNIX == 1 &&
               sizeof(struct sockaddr_un) == 110 && offsetof(struct sockaddr_un, sun_path) == 2 &&
               sizeof(struct vhost_vring_addr) == 40 && offsetof(struct vhost_vring_addr, avail_user_addr) == 24 &&
               KVM_EXIT_IO_OUT == 1,
               "Linux UAPI ABI must match uk_vmm_leaves.aln");

struct vdev {
  struct vdev_regs r;
  int vhost, tap, kick[2], call[2], prepared;
  pthread_t prep;
  pthread_mutex_t lock;
};

enum { C_MMIO, C_HLT, C_IO, C_OTHER, C_WAKES, C_PF_REQ, C_PF_DONE, C_NUM };
struct vcpu {
  int fd, idx;
  struct kvm_run *run;
  pthread_t th;
  uint64_t ctr[C_NUM]; /* exits, wakes, lazy prefault req/done bytes (prefault_range) */
  uint64_t lazy[3];     /* idle backfill [cur, end) + chunk (vmm_lazy_bounds) */
  int64_t created_ns;
};

static struct {
  /* CLI configuration block (CLI_BYTES, i64 slots in this order): written only by vmm_cli_opt / vmm_cli_finish. */
  int64_t seen, entry_off, have_entry, ncpu, nqueues, ip_le, mode, port, busyloop_us, calibrate, idle_ms, mac_last;
  int64_t offload, spin_us, steer_rr, app_mode, simd_mode, prefault, npin, nvpin, pin[MAX_CPUS], vpin[MAX_CPUS];
  int64_t dev_lo[MAX_CPUS], dev_hi[MAX_CPUS], dev_owner[MAX_CPUS], kick[MAX_CPUS], busyloop[MAX_CPUS];
  int kvm, vm, is_elf;
  int tap_off, devices_live, tap_ifidx, rtnl_sock, claim_fd, can_prefault; /* can_prefault: __atomic_* only */
  char tap_canon[IFNAMSIZ];
  atomic_int link_held, stop;
  atomic_uint rtnl_seq;
  pthread_mutex_t tap_lock, rtnl_lock;
  pthread_barrier_t bar_pf, bar_setup, bar_run;
  uint8_t *mem, elf_perms[3072];
  uint64_t elf_meta[80]; /* vmm_validate_elf64: entry, pal_ctx, fatal_ret, nload, code bytes, ..., PT_LOADs @8 */
  uint64_t mem_size, q_gpa, code_len, want_xcr0, cpu_feat, wall_boot_ns;
  uint64_t pf_boot[2], lay[7]; /* boot prefault req/done bytes (fixed before vCPUs run); guest layout record */
  int64_t tsc[MAX_CPUS][4]; /* per vCPU: KVM_GET_TSC_KHZ, TSC, MONOTONIC_RAW midpoint, half-width (vmm_tsc_check) */
  long run_size;
  const char *kernel, *tap;
  struct kvm_cpuid2 *cpuid_base;
  size_t cpuid_bytes;
  struct vdev dev[MAX_CPUS];
  struct vcpu cpu[MAX_CPUS];
  int64_t t0_ns, t_kvm_ns, prefault_ns, t_vhost_ns[MAX_CPUS];
} g = {.tap_off = -1, .rtnl_sock = -1, .claim_fd = -1, .tap_lock = PTHREAD_MUTEX_INITIALIZER,
       .rtnl_lock = PTHREAD_MUTEX_INITIALIZER,
       .dev = {[0 ... MAX_CPUS - 1] = {.vhost = -1, .tap = -1, .lock = PTHREAD_MUTEX_INITIALIZER}}};
_Static_assert(offsetof(__typeof__(g), busyloop) + sizeof(g.busyloop) == CLI_BYTES, "CLI block: see uk_vmm_leaves.aln");

static atomic_int dying;

__attribute__((noreturn)) static void exit_once(int code) {
  if (atomic_exchange(&dying, 1)) for (;;) pause();
  exit(code);
}

__attribute__((noreturn)) static void die(const char *what) {
  fprintf(stderr, "uk_vmm: %s: %s\n", what, strerror(errno));
  exit_once(1);
}

__attribute__((noreturn)) static void fail(const char *msg) {
  fprintf(stderr, "uk_vmm: %s\n", msg);
  exit_once(1);
}

static int64_t clk_ns(clockid_t clk) {
  struct timespec t;
  if (clock_gettime(clk, &t) < 0) die("clock_gettime");
  return (int64_t)t.tv_sec * 1000000000LL + (int64_t)t.tv_nsec;
}

static int64_t now_ns(void) { return clk_ns(CLOCK_MONOTONIC) - g.t0_ns; }

__attribute__((noreturn)) static void usage(void) {
  uint8_t text[1024];
  int64_t n = vmm_cli_usage(text, sizeof(text));
  fwrite(text, 1, n > 0 ? (size_t)n : 0, stderr);
  exit(2);
}

/* vmm_cli_opt applies each `--key value` pair; vmm_cli_finish validates, partitions and plans. */
static void parse_args(int argc, char **argv) {
  for (int i = 1; i < argc; i += 2) {
    const char *k = argv[i], *v = argv[i + 1];
    int64_t r = v ? vmm_cli_opt((const uint8_t *)k, (int64_t)strlen(k), (const uint8_t *)v, (int64_t)strlen(v),
                                (uint8_t *)&g, CLI_BYTES) : -1;
    if (r < 0) usage();
    if (r == 1) g.kernel = v;
    if (r == 2) g.tap = v;
  }
  if (vmm_cli_finish((uint8_t *)&g, CLI_BYTES) != 0) usage();
}

static void pread_exact(int fd, uint8_t *dst, size_t len, off_t off) {
  for (size_t done = 0; done < len;) {
    ssize_t n = pread(fd, dst + done, len - done, off + (off_t)done);
    if (n < 0 && errno == EINTR) continue;
    if (n <= 0) die("read kernel");
    done += (size_t)n;
  }
}

/* Copies each validated PT_LOAD's bytes (ELF meta words 8 + 4 i: offset, gpa, filesz) to guest RAM from the file, or
 * from img, the validated full image (the fallback never re-reads a file that may have changed). */
static void load_segments(int fd, const uint8_t *img) {
  for (const uint64_t *ph = g.elf_meta + 8, *end = ph + 4 * g.elf_meta[3]; ph < end; ph += 4)
    if (img) memcpy(g.mem + ph[1], img + ph[0], (size_t)ph[2]);
    else if (ph[2] > 0) pread_exact(fd, g.mem + ph[1], (size_t)ph[2], (off_t)ph[0]);
}

static void load_and_validate_kernel(void) {
  int fd = open(g.kernel, O_RDONLY | O_NONBLOCK | O_CLOEXEC);
  if (fd < 0) die("open kernel");
  struct stat st;
  if (fstat(fd, &st) || !S_ISREG(st.st_mode) || st.st_size <= 0 || (uint64_t)st.st_size > ELF_MAX_BYTES)
    fail("kernel must be a regular file of 1..6291456 bytes");
  size_t sz = (size_t)st.st_size, hlen = sz < 4096 ? sz : 4096;
  uint8_t hdr[4096], extra = 0;
  pread_exact(fd, hdr, hlen, 0);
  g.is_elf = (hlen >= 4 && memcmp(hdr, "\x7f" "ELF", 4) == 0);
  int64_t msz = vmm_guest_layout((uint8_t *)g.lay, sizeof(g.lay), (const uint8_t *)&g, CLI_BYTES, g.is_elf,
                                 (int64_t)sz); /* also checks a flat kernel's size and --entry-off */
  if (msz < 0) fail("flat kernel requires valid --entry-off and <= 1 MiB");
  g.q_gpa = g.lay[3];
  g.mem_size = (uint64_t)msz;
  (void)prctl(PR_SET_THP_DISABLE, 0, 0, 0, 0);
  int mflags = MAP_PRIVATE | MAP_ANONYMOUS | MAP_NORESERVE;
  uint8_t *raw = mmap(NULL, g.mem_size + 0x200000, PROT_READ | PROT_WRITE, mflags, -1, 0);
  if (raw == MAP_FAILED) die("mmap guest RAM");
  g.mem = (uint8_t *)(((uintptr_t)raw + 0x1fffff) & ~(uintptr_t)0x1fffff);
  madvise(g.mem, g.mem_size, MADV_NOHUGEPAGE);
  if (!g.is_elf) (void)madvise(g.mem + SHARED_GPA_FLAT, 0x200000, MADV_HUGEPAGE);
  if (g.is_elf) {
    uint8_t *meta = (uint8_t *)g.elf_meta;
    int64_t rc = vmm_validate_elf64_hdr(hdr, (int64_t)hlen, (int64_t)sz, g.elf_perms, sizeof(g.elf_perms), meta,
                                        sizeof(g.elf_meta));
    const uint64_t *m = g.elf_meta;
    if (rc == 0 && m[6] >= m[5] && m[5] <= sz) { /* section headers in the tail file[m[5]..sz) after PT_LOAD data */
      load_segments(fd, NULL);
      size_t tlen = sz - (size_t)m[5];
      uint8_t tstack[16384], *tbuf = tlen <= sizeof(tstack) ? tstack : malloc(tlen ? tlen : 1);
      if (!tbuf) fail("oom");
      pread_exact(fd, tbuf, tlen, (off_t)m[5]);
      rc = vmm_validate_elf64_tail(tbuf, (int64_t)tlen, (int64_t)m[5], (int64_t)sz, meta, sizeof(g.elf_meta));
      if (tbuf != tstack) free(tbuf);
    } else if (rc == 0) rc = 1;
    if (rc == 1) {
      uint8_t *kbuf = malloc(sz);
      if (!kbuf) fail("oom");
      memcpy(kbuf, hdr, hlen);
      if (sz > hlen) pread_exact(fd, kbuf + hlen, sz - hlen, (off_t)hlen);
      rc = vmm_validate_elf64(kbuf, (int64_t)sz, g.elf_perms, sizeof(g.elf_perms), meta, sizeof(g.elf_meta));
      if (rc == 0) load_segments(fd, kbuf);
      free(kbuf);
    }
    if (rc != 0) {
      close(fd);
      fprintf(stderr, "uk_vmm: malformed ELF64 kernel (code %lld)\n", (long long)rc);
      exit_once(1);
    }
    g.code_len = m[4];
  } else {
    g.code_len = (uint64_t)sz;
    memcpy(g.mem + CODE_GPA_FLAT, hdr, hlen);
    if (sz > hlen) pread_exact(fd, g.mem + CODE_GPA_FLAT + hlen, sz - hlen, (off_t)hlen);
  }
  ssize_t tail;
  do { tail = pread(fd, &extra, 1, (off_t)sz); } while (tail < 0 && errno == EINTR);
  close(fd);
  if (tail != 0) fail("kernel file grew concurrently during read");
  g.lay[4] = g.code_len;
  g.lay[5] = g.elf_meta[3];
}

static void build_guest_pt(void) {
  if (vmm_build_pt(g.mem + PT_GPA, 0xA000, g.elf_perms, sizeof(g.elf_perms), (const uint8_t *)g.lay, sizeof(g.lay),
                   (int64_t)g.mem_size) != 0)
    fail(g.is_elf ? "ELF64 W^X page-table build/self-verify failed" : "flat page-table build failed");
}

static void init_cpuid_template(void) {
  struct kvm_cpuid2 *c = NULL;
  size_t bytes = 0;
  for (unsigned n = 128; n <= 4096; n *= 2) {
    bytes = sizeof(*c) + (size_t)n * sizeof(struct kvm_cpuid_entry2);
    if (!(c = calloc(1, bytes))) fail("oom");
    c->nent = n;
    if (ioctl(g.kvm, KVM_GET_SUPPORTED_CPUID, c) == 0) break;
    int err = errno;
    free(c);
    c = NULL;
    if (err != E2BIG) { errno = err; die("KVM_GET_SUPPORTED_CPUID"); }
  }
  if (!c) fail("KVM_GET_SUPPORTED_CPUID exceeded 4096 entries");
  int cap_xcrs = ioctl(g.kvm, KVM_CHECK_EXTENSION, KVM_CAP_XCRS) > 0 ? 1 : 0;
  int64_t eb = (int64_t)c->nent * (int64_t)sizeof(struct kvm_cpuid_entry2);
  int64_t res = vmm_cpuid_scan((const uint8_t *)c->entries, eb, c->nent, (g.simd_mode & 3) | (cap_xcrs << 2));
  if (res < 0) fail("KVM guest CPUID lacks required FXSR/SSE/SSE2");
  g.want_xcr0 = (uint64_t)(res & 0xffff);
  g.cpu_feat = (uint64_t)res >> 16; /* bit 0 RDRAND, 1 RDSEED, 2 invariant TSC */
  vmm_cpuid_strip((uint8_t *)c->entries, eb, c->nent, (int64_t)g.want_xcr0);
  g.cpuid_base = c;
  g.cpuid_bytes = bytes;
}

static void setup_vcpu_sregs_and_simd(struct vcpu *v) {
  if (ioctl(v->fd, KVM_SET_CPUID2, g.cpuid_base) < 0) die("KVM_SET_CPUID2");
  struct kvm_sregs sr;
  if (ioctl(v->fd, KVM_GET_SREGS, &sr) < 0) die("KVM_GET_SREGS");
  vmm_fill_sregs((uint8_t *)&sr, sizeof(sr), (int64_t)PT_GPA, g.want_xcr0 >= 3);
  if (ioctl(v->fd, KVM_SET_SREGS, &sr) < 0) die("KVM_SET_SREGS");
  if (g.want_xcr0 >= 0x3ULL) {
    struct kvm_xcrs xcrs = {.nr_xcrs = 1, .xcrs = {{.xcr = 0, .value = g.want_xcr0}}}, rb = {0};
    if (ioctl(v->fd, KVM_SET_XCRS, &xcrs) != 0 || ioctl(v->fd, KVM_GET_XCRS, &rb) != 0 ||
        rb.nr_xcrs < 1 || rb.xcrs[0].xcr != 0 || rb.xcrs[0].value != g.want_xcr0) {
      struct kvm_cpuid2 *fb = malloc(g.cpuid_bytes);
      if (!fb) fail("oom");
      memcpy(fb, g.cpuid_base, g.cpuid_bytes);
      vmm_cpuid_strip((uint8_t *)fb->entries, (int64_t)(fb->nent * sizeof(struct kvm_cpuid_entry2)), fb->nent, 0);
      if (ioctl(v->fd, KVM_SET_CPUID2, fb) < 0) die("KVM_SET_CPUID2 fallback");
      free(fb);
      vmm_fill_sregs((uint8_t *)&sr, sizeof(sr), (int64_t)PT_GPA, 0);
      if (ioctl(v->fd, KVM_SET_SREGS, &sr) < 0) die("KVM_SET_SREGS fallback");
    }
  }
  struct kvm_fpu fpu = {.fcw = 0x037f, .mxcsr = 0x1f80};
  if (ioctl(v->fd, KVM_SET_FPU, &fpu) < 0) die("KVM_SET_FPU");
}

static void setup_vcpu_regs(struct vcpu *v) {
  struct kvm_regs r;
  if (vmm_fill_regs((uint8_t *)&r, sizeof(r), (const uint8_t *)&g, CLI_BYTES, (const uint8_t *)g.lay, sizeof(g.lay),
                    (const uint8_t *)g.elf_meta, sizeof(g.elf_meta), v->idx) != 0)
    fail("vmm_fill_regs");
  if (g.is_elf) *(uint64_t *)(g.mem + r.rsp) = g.elf_meta[2]; /* ELF: fatal-return address at the stack top */
  if (ioctl(v->fd, KVM_SET_REGS, &r) < 0) die("KVM_SET_REGS");
}

static void fill_random(void *buf, size_t n) {
  for (size_t off = 0; off < n;) {
    ssize_t r = getrandom((uint8_t *)buf + off, n - off, 0);
    if (r < 0 && errno == EINTR) continue;
    if (r <= 0) die("getrandom");
    off += (size_t)r;
  }
}

static uint64_t dev_features(void) {
  return F_VERSION_1 | F_MAC | (g.offload ? (F_CSUM | F_GUEST_CSUM | F_HOST_TSO4) : 0);
}

/* Host address of byte `off` in queue k's region (uk_guest_layout.aln offsets, see the BP_* / Q_* enum). */
static uint64_t *qw(int64_t k, int off) { return (uint64_t *)(g.mem + g.q_gpa + (uint64_t)k * Q_LEN + (uint64_t)off); }

static void write_boot_params(int k, int tsc_khz) {
  uint64_t seed = 0;
  fill_random(&seed, sizeof(seed));
  if (vmm_write_boot_params((uint8_t *)qw(k, 0), Q_LEN, (const uint8_t *)&g, CLI_BYTES, k, (int64_t)seed, tsc_khz,
                            (int64_t)g.q_gpa, (int64_t)dev_features()) != 0)
    fail("vmm_write_boot_params");
}

static void sample_vcpu_tsc(struct vcpu *v) {
  struct { struct kvm_msrs hdr; struct kvm_msr_entry e; } msr = {.hdr.nmsrs = 1, .e.index = 0x10}; /* IA32_TSC */
  int64_t s[5]; /* MONOTONIC_RAW and (vCPU 0) REALTIME brackets around the TSC read (vmm_tsc_bracket) */
  for (int tries = 0; tries < 64; tries++) {
    s[2] = v->idx == 0 ? clk_ns(CLOCK_REALTIME) : 0;
    s[0] = clk_ns(CLOCK_MONOTONIC_RAW);
    if (ioctl(v->fd, KVM_GET_MSRS, &msr.hdr) != 1) die("KVM_GET_MSRS(IA32_TSC)");
    s[1] = clk_ns(CLOCK_MONOTONIC_RAW);
    s[3] = v->idx == 0 ? clk_ns(CLOCK_REALTIME) : 0;
    s[4] = (int64_t)msr.e.data;
    if (vmm_tsc_bracket((uint8_t *)g.tsc[v->idx], 32, (uint8_t *)&g.wall_boot_ns, 8, (const uint8_t *)s, sizeof(s),
                        v->idx == 0))
      break;
  }
  if (!g.tsc[v->idx][2]) fail("TSC monotonic bracket exceeded 200 us");
}

static void finalize_elf_pal_meta(void) {
  unsigned a = 0, b = 0, c = 0, d = 0, hv = 0, host_inv = 0;
  if (__get_cpuid(1u, &a, &b, &c, &d)) hv = (c >> 31) & 1u;
  if (__get_cpuid(0x80000007u, &a, &b, &c, &d)) host_inv = (d >> 8) & 1u;
  if (ioctl(g.kvm, KVM_CHECK_EXTENSION, KVM_CAP_GET_TSC_KHZ) <= 0) fail("KVM lacks KVM_CAP_GET_TSC_KHZ");
  /* Bare metal requires CPUID(0x80000007).EDX bit 8 (INVTSC); nested KVM (HV=1) relies on KVM_GET_TSC_KHZ > 0. */
  if (!(g.cpu_feat & 4) && !host_inv && !hv) fail("host CPU lacks invariant TSC (CPUID 0x80000007.EDX bit 8)");
  uint64_t cfg[3] = {g.wall_boot_ns, (uint64_t)g.nqueues, g.cpu_feat & 3}; /* see vmm_fill_pal_meta */
  uint8_t seeds[256];
  fill_random(seeds, sizeof(seeds));
  int64_t rc = vmm_fill_pal_meta(g.mem + PAL_META_GPA, 0x10000, (const uint8_t *)g.tsc, 32 * g.ncpu,
                                 (const uint8_t *)cfg, sizeof(cfg), seeds, 256);
  explicit_bzero(seeds, sizeof(seeds));
  if (rc == -2) fail("KVM_GET_TSC_KHZ mismatch across vCPUs");
  if (rc != 0)
    fail(rc == -3 ? "cross-vCPU TSC skew >= 100 us" : rc == -4 ? "TSC skew not bounded" : "vmm_fill_pal_meta failed");
  *(uint64_t *)(g.mem + g.elf_meta[1]) = PAL_META_GPA; /* the guest's alienos_pal_ctx */
}

/* Index-addressed rtnetlink TAP resolution, queue precondition & link control.
 * Once rtnl_lock is acquired, nonblocking send and poll/recvmsg retries share one CLOCK_MONOTONIC deadline (2000 ms).
 * Exit-time link restoration uses trylock and is intentionally best-effort. */
static int rtnl_poll_until(int fd, short ev, int64_t deadline) {
  for (;;) {
    int64_t rem = deadline - clk_ns(CLOCK_MONOTONIC);
    if (rem <= 0) return -ETIMEDOUT;
    struct pollfd pfd = {.fd = fd, .events = ev};
    int pr = poll(&pfd, 1, (int)((rem + 999999LL) / 1000000LL));
    if (pr != -1 || errno != EINTR) return pr > 0 ? 0 : (pr == 0 ? -ETIMEDOUT : -errno);
  }
}

static int rtnl_transact(const uint8_t *req, size_t rlen, uint32_t seq, int is_link, struct rtnl_link_info *out,
                         int trylock) {
  if (g.rtnl_sock < 0) return -EBADF;
  if (trylock ? (pthread_mutex_trylock(&g.rtnl_lock) != 0) : (pthread_mutex_lock(&g.rtnl_lock) != 0)) return -EBUSY;
  static uint8_t buf[16384];
  int ret = -EIO;
  int64_t deadline = clk_ns(CLOCK_MONOTONIC) + 2000000000LL;
  for (;;) {
    ssize_t s = send(g.rtnl_sock, req, rlen, MSG_DONTWAIT);
    if (s == (ssize_t)rlen) break;
    if (s >= 0 || (errno != EINTR && errno != EAGAIN && errno != EWOULDBLOCK)) {
      ret = s < 0 ? -errno : -EIO;
      goto out;
    }
    if ((ret = rtnl_poll_until(g.rtnl_sock, POLLOUT, deadline)) < 0) goto out;
  }
  while ((ret = rtnl_poll_until(g.rtnl_sock, POLLIN, deadline)) == 0) {
    struct sockaddr_nl sa;
    struct iovec iov = {.iov_base = buf, .iov_len = sizeof(buf)};
    struct msghdr msg = {.msg_name = &sa, .msg_namelen = sizeof(sa), .msg_iov = &iov, .msg_iovlen = 1};
    ssize_t r = recvmsg(g.rtnl_sock, &msg, MSG_DONTWAIT);
    if (r < 0 && (errno == EINTR || errno == EAGAIN || errno == EWOULDBLOCK)) continue;
    if (r < 0) { ret = -errno; break; }
    if (msg.msg_namelen < sizeof(sa) || sa.nl_family != AF_NETLINK || sa.nl_pid != 0) continue;
    if (msg.msg_flags & MSG_TRUNC) { ret = -EMSGSIZE; break; }
    int64_t rr = is_link ? vmm_rtnl_parse_link(buf, (int64_t)r, seq, (uint8_t *)out, sizeof(*out))
                         : vmm_rtnl_parse_ack(buf, (int64_t)r, seq);
    if (rr != 0) { ret = rr == 1 ? 0 : (int)rr; break; }
  }
out:
  pthread_mutex_unlock(&g.rtnl_lock);
  return ret;
}

static int rtnl_getlink_once(int by_idx, const char *name, int use_alt, struct rtnl_link_info *out) {
  uint8_t req[288];
  uint32_t seq = atomic_fetch_add(&g.rtnl_seq, 1) + 1;
  int64_t rlen = vmm_build_rtnl_getlink(req, sizeof(req), seq, by_idx > 0 ? by_idx : (use_alt ? -1 : 0),
                                        (const uint8_t *)(name ? name : ""), name ? (int64_t)strlen(name) : 0);
  return rlen < 0 ? -EINVAL : rtnl_transact(req, (size_t)rlen, seq, 1, out, 0);
}

static int rtnl_resolve_tap(const char *name, struct rtnl_link_info *out) {
  if (strlen(name) < IFNAMSIZ) {
    int rc = rtnl_getlink_once(0, name, 0, out);
    if (rc != -ENODEV) return rc;
  }
  return rtnl_getlink_once(0, name, 1, out);
}

static int tap_link_try(int up, int trylock) {
  if (g.tap_ifidx <= 0) return -1;
  uint8_t req[32];
  uint32_t seq = atomic_fetch_add(&g.rtnl_seq, 1) + 1;
  if (vmm_build_rtnl_setlink(req, sizeof(req), seq, g.tap_ifidx, up) != 32) return -1;
  return rtnl_transact(req, sizeof(req), seq, 0, NULL, trylock) == 0 ? 0 : -1;
}

static void tap_link(int up) { if (tap_link_try(up, 0) < 0) fail("RTM_NEWLINK (TAP link)"); }
/* atexit: brings the TAP up if the last queue's bring-up (vhost_start) did not complete. */
static void restore_link(void) { if (atomic_load(&g.link_held)) (void)tap_link_try(1, 1); }

static void drain_queue(int fd) {
  int fl = fcntl(fd, F_GETFL);
  if (fl < 0 || fcntl(fd, F_SETFL, fl | O_NONBLOCK) < 0) die("fcntl (TAP queue)");
  static char buf[65536 + 64];
  while (read(fd, buf, sizeof(buf)) >= 0) {}
  if (errno != EAGAIN && errno != EWOULDBLOCK) die("read (draining TAP queue)");
  if (fcntl(fd, F_SETFL, fl) < 0) die("fcntl (TAP queue)");
}

static void close_partial_taps(int upto) {
  for (int i = 0; i < upto; i++)
    if (g.dev[i].tap >= 0) { close(g.dev[i].tap); g.dev[i].tap = -1; }
}

static void setup_tap_queues(void) {
  g.rtnl_sock = socket(AF_NETLINK, SOCK_RAW | SOCK_CLOEXEC, NETLINK_ROUTE);
  if (g.rtnl_sock < 0) die("socket NETLINK_ROUTE");
  struct rtnl_link_info li;
  int rc = rtnl_resolve_tap(g.tap, &li);
  if (rc < 0) { errno = -rc; die("RTM_GETLINK (--tap)"); }
  if (!li.is_tun) fail("--tap is not a tun/tap interface");
  g.tap_ifidx = (int)li.ifidx;
  g.claim_fd = socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0);
  if (g.claim_fd < 0) die("socket (TAP claim)");
  struct sockaddr_un a;
  int64_t alen = vmm_claim_addr((uint8_t *)&a, sizeof(a), g.tap_ifidx); /* abstract "\0uk_vmm.if<ifindex>" */
  if (alen < 0) fail("vmm_claim_addr");
  if (bind(g.claim_fd, (struct sockaddr *)&a, (socklen_t)alen) < 0) {
    if (errno == EADDRINUSE) fail("another uk_vmm is using this TAP");
    die("bind (TAP claim)");
  }
  int64_t qc = rtnl_getlink_once(g.tap_ifidx, NULL, 0, &li) ? 1 : vmm_tap_queues((const uint8_t *)&li, sizeof(li), 0);
  if (qc == 1) fail("TAP disappeared after claim");
  if (qc == 2) fail("TAP lacks multi_queue queue-count attributes");
  if (qc == 3) {
    fprintf(stderr, "uk_vmm: TAP already has attached queues (active=%u disabled=%u)\n", li.numq, li.disq);
    exit_once(1);
  }
  memcpy(g.tap_canon, li.canon, IFNAMSIZ);
  for (int k = 0; k < g.nqueues; k++) {
    struct ifreq ifr = {.ifr_flags = IFF_TAP | IFF_NO_PI | IFF_VNET_HDR | IFF_MULTI_QUEUE};
    memcpy(ifr.ifr_name, g.tap_canon, IFNAMSIZ - 1);
    int fd = g.dev[k].tap = open("/dev/net/tun", O_RDWR | O_CLOEXEC);
    if (fd < 0 || ioctl(fd, TUNSETIFF, &ifr) < 0) {
      close_partial_taps(k + 1);
      die("attach TAP queue (open /dev/net/tun, TUNSETIFF)");
    }
    /* Each queue must sit on the claimed ifindex (a delete-and-recreate under the same name gets a new one). */
    memset(&ifr, 0, sizeof(ifr));
    if (ioctl(fd, TUNGETIFF, &ifr) || ioctl(g.rtnl_sock, SIOCGIFINDEX, &ifr) || ifr.ifr_ifindex != g.tap_ifidx) {
      close_partial_taps(k + 1);
      fail("TAP ifindex changed during queue attach");
    }
  }
  if (rtnl_getlink_once(g.tap_ifidx, NULL, 0, &li) || vmm_tap_queues((const uint8_t *)&li, sizeof(li), g.nqueues)) {
    close_partial_taps(g.nqueues);
    fail("TAP queue count mismatch after attach");
  }
  /* Link held down during multi-queue attach, or found down: the last vhost_start brings it up (see restore_link). */
  if (g.nqueues > 1 || !(li.flags & IFF_UP)) {
    if (atexit(restore_link)) { close_partial_taps(g.nqueues); fail("atexit"); }
    atomic_store(&g.link_held, 1);
    if (g.nqueues > 1 && (li.flags & IFF_UP)) tap_link(0);
    for (int k = 0; k < g.nqueues && g.nqueues > 1; k++) drain_queue(g.dev[k].tap);
  }
  for (int k = 0; k < g.nqueues; k++) {
    int hdr = 12;
    if (ioctl(g.dev[k].tap, TUNSETVNETHDRSZ, &hdr) < 0) die("TUNSETVNETHDRSZ");
    if (ioctl(g.dev[k].tap, TUNSETOFFLOAD, 0) < 0) die("TUNSETOFFLOAD");
  }
}

/* ---- eBPF TAP steering ---- */
/* Array map with 4-byte keys and 8-byte values. */
static int bpf_map(uint32_t max) {
  union bpf_attr a;
  if (vmm_bpf_map_attr((uint8_t *)&a, sizeof(a), max) != 0) fail("vmm_bpf_map_attr");
  int fd = (int)syscall(SYS_bpf, BPF_MAP_CREATE, &a, sizeof(a));
  if (fd < 0) die("BPF_MAP_CREATE");
  return fd;
}

static void set_steering(int tapfd) {
  static char log[16384];
  int slots = g.steer_rr ? bpf_map(65536) : -1, ctr = g.steer_rr ? bpf_map(1) : -1;
  uint8_t prog[544];
  int64_t cnt = g.steer_rr ? vmm_build_bpf_rr(prog, sizeof(prog), g.nqueues, slots, ctr)
                           : vmm_build_bpf_hash(prog, sizeof(prog), g.nqueues);
  union bpf_attr a;
  if (cnt <= 0 || vmm_bpf_prog_attr((uint8_t *)&a, sizeof(a), (int64_t)(uintptr_t)prog, cnt, (int64_t)(uintptr_t)"GPL",
                                    (int64_t)(uintptr_t)log, sizeof(log)) != 0)
    fail("vmm_build_bpf failed");
  int fd = (int)syscall(SYS_bpf, BPF_PROG_LOAD, &a, sizeof(a));
  if (fd < 0) { fprintf(stderr, "uk_vmm: BPF verifier log:\n%s\n", log); die("BPF_PROG_LOAD"); }
  if (ioctl(tapfd, TUNSETSTEERINGEBPF, &fd) < 0) die("TUNSETSTEERINGEBPF");
  close(fd);
  if (slots >= 0) close(slots);
  if (ctr >= 0) close(ctr);
}

/* ---- Prefault (zero-preserving host touch + checked KVM_PRE_FAULT_MEMORY retry loop) ----
 * ctr = requested / prefaulted bytes, bumped atomically: g.pf_boot (boot set, immutable once vCPUs run) or a
 * vCPU's lazy idle-backfill ctr[C_PF_REQ..] (read by print_stats); can_prefault is shared too (__atomic_* only). */
static void prefault_range(int vcpu_fd, uint64_t gpa_flags, uint64_t size, uint64_t *ctr) {
  if (!size) return;
  int skip_madv = (int)(gpa_flags & 1ULL);
  uint64_t gpa = gpa_flags & ~1ULL;
  if ((gpa & 4095) || (size & 4095) || gpa > g.mem_size || size > g.mem_size - gpa) fail("invalid prefault range");
  if (!skip_madv) {
    int backed = 0;
#ifdef MADV_POPULATE_WRITE
    int rc;
    do { rc = madvise(g.mem + gpa, size, MADV_POPULATE_WRITE); } while (rc < 0 && errno == EINTR);
    if (rc == 0) backed = 1;
#endif
    if (!backed)
      for (uint64_t off = 0; off < size; off += 4096)
        __atomic_fetch_or((uint8_t *)g.mem + gpa + off, 0, __ATOMIC_RELAXED);
  }
  __atomic_fetch_add(&ctr[0], size, __ATOMIC_RELAXED);
#if defined(KVM_CAP_PRE_FAULT_MEMORY) && defined(KVM_PRE_FAULT_MEMORY)
  if (!__atomic_load_n(&g.can_prefault, __ATOMIC_RELAXED)) return;
  struct kvm_pre_fault_memory pf = {.gpa = gpa, .size = size, .flags = 0};
  uint64_t st[7] = {gpa, size, 0, 0, 0, size / 4096}; /* vmm_prefault_step state */
  for (int64_t act = 0; act == 0 && pf.size > 0;) {
    errno = 0;
    int r = ioctl(vcpu_fd, KVM_PRE_FAULT_MEMORY, &pf), err = errno;
    act = vmm_prefault_step((const uint8_t *)&pf, sizeof(pf), (uint8_t *)st, sizeof(st), r, err);
    if (act == -1) fail("KVM_PRE_FAULT_MEMORY: malformed progress");
    __atomic_fetch_add(&ctr[1], st[6], __ATOMIC_RELAXED);
    if (act == -2) fail("KVM_PRE_FAULT_MEMORY: invalid progress");
    if (act == 2) __atomic_store_n(&g.can_prefault, 0, __ATOMIC_RELAXED);
    if (act == 3) { errno = err; die("KVM_PRE_FAULT_MEMORY"); }
  }
#else
  (void)vcpu_fd;
#endif
}

static void prefault_boot_working_set(int vcpu_fd) {
  if (!g.prefault) return;
  int64_t t0 = now_ns();
#if defined(KVM_CAP_PRE_FAULT_MEMORY) && defined(KVM_PRE_FAULT_MEMORY)
  int ext_fd = g.kvm;
#ifdef KVM_CAP_CHECK_EXTENSION_VM
  if (ioctl(g.kvm, KVM_CHECK_EXTENSION, KVM_CAP_CHECK_EXTENSION_VM) > 0) ext_fd = g.vm;
#endif
  if (ioctl(ext_fd, KVM_CHECK_EXTENSION, KVM_CAP_PRE_FAULT_MEMORY) > 0)
    __atomic_store_n(&g.can_prefault, 1, __ATOMIC_RELAXED);
#endif
  uint64_t ranges[256];
  int64_t nr = vmm_build_prefault_list((const uint8_t *)g.elf_meta, sizeof(g.elf_meta), (const uint8_t *)g.lay,
                                       sizeof(g.lay), (uint8_t *)ranges, sizeof(ranges));
  for (int64_t i = 0; i < nr; i++) prefault_range(vcpu_fd, ranges[i * 2], ranges[i * 2 + 1], g.pf_boot);
  g.prefault_ns = now_ns() - t0;
}

/* ---- VirtIO-MMIO v2 & vhost-net ---- */

/* Pins the calling thread to cpu unless it already is; returns 1 after repinning (the old mask saved in orig). */
static int pin_self_cpu(int cpu, cpu_set_t *orig) {
  cpu_set_t cs;
  if ((errno = pthread_getaffinity_np(pthread_self(), sizeof(*orig), orig))) die("pthread_getaffinity_np");
  if (CPU_COUNT(orig) == 1 && CPU_ISSET(cpu, orig)) return 0;
  CPU_ZERO(&cs);
  CPU_SET(cpu, &cs);
  if ((errno = pthread_setaffinity_np(pthread_self(), sizeof(cs), &cs))) die("pthread_setaffinity_np");
  return 1;
}

/* Signals fd on guest writes of value to the QueueNotify register at gpa (KVM ioeventfd, no exit to userspace). */
static void notify_eventfd(unsigned value, uint64_t gpa, int fd) {
  struct kvm_ioeventfd io = {value, gpa, 4, fd, KVM_IOEVENTFD_FLAG_DATAMATCH, {0}};
  if (fd < 0 || ioctl(g.vm, KVM_IOEVENTFD, &io) < 0) die("KVM_IOEVENTFD");
}

static void vhost_prepare(int k) {
  struct vdev *d = &g.dev[k];
  uint64_t want = F_VERSION_1, f = 0, notify = MMIO_GPA + (uint64_t)k * MMIO_STRIDE + 0x50; /* QueueNotify */
  if ((d->vhost = open("/dev/vhost-net", O_RDWR | O_CLOEXEC)) < 0) die("open /dev/vhost-net");
  cpu_set_t orig;
  int repin = g.nvpin && pin_self_cpu(g.vpin[k], &orig); /* the vhost worker inherits this thread's affinity */
  if (ioctl(d->vhost, VHOST_SET_OWNER) < 0) die("VHOST_SET_OWNER");
  if (repin && (errno = pthread_setaffinity_np(pthread_self(), sizeof(orig), &orig))) die("pthread_setaffinity_np");
  if (ioctl(d->vhost, VHOST_GET_FEATURES, &f) < 0) die("VHOST_GET_FEATURES");
  if (!(f & want)) fail("vhost-net lacks VIRTIO_F_VERSION_1");
  if (ioctl(d->vhost, VHOST_SET_FEATURES, &want) < 0) die("VHOST_SET_FEATURES");
  struct { struct vhost_memory h; struct vhost_memory_region r; } m = {
    .h = {.nregions = 1},
    .r = {g.q_gpa + (uint64_t)k * Q_LEN, Q_LEN, (uint64_t)(uintptr_t)(g.mem + g.q_gpa + (uint64_t)k * Q_LEN), 0},
  };
  if (ioctl(d->vhost, VHOST_SET_MEM_TABLE, &m.h) < 0) die("VHOST_SET_MEM_TABLE");
  if (k == 0) {
    if (g.nqueues > 1) set_steering(d->tap);
    else { int none = -1; if (ioctl(d->tap, TUNSETSTEERINGEBPF, &none) < 0) die("TUNSETSTEERINGEBPF detach"); }
  }
  for (unsigned i = 0; i < 2; i++) {
    d->kick[i] = eventfd(0, EFD_NONBLOCK | EFD_CLOEXEC);
    d->call[i] = eventfd(0, EFD_NONBLOCK | EFD_CLOEXEC);
    if (d->kick[i] < 0 || d->call[i] < 0) die("eventfd");
    notify_eventfd(i, notify, d->kick[i]);
    struct vhost_vring_file kick = {i, d->kick[i]}, call = {i, d->call[i]};
    if (ioctl(d->vhost, VHOST_SET_VRING_KICK, &kick) < 0) die("VHOST_SET_VRING_KICK");
    if (ioctl(d->vhost, VHOST_SET_VRING_CALL, &call) < 0) die("VHOST_SET_VRING_CALL");
    struct vhost_vring_state bl = {i, (unsigned)g.busyloop[k]}; /* vmm_plan_vhost: same plan as K-H-KICKMODE */
    if (bl.num && ioctl(d->vhost, VHOST_SET_VRING_BUSYLOOP_TIMEOUT, &bl) < 0) die("VHOST_SET_VRING_BUSYLOOP_TIMEOUT");
  }
  if (g.calibrate) { /* the guest's calibration notifies (value 127) exit to the kernel only */
    int cal = eventfd(0, EFD_NONBLOCK | EFD_CLOEXEC);
    notify_eventfd(127, notify, cal);
    close(cal);
  }
}

static void *prepare_main(void *arg) { vhost_prepare((int)(intptr_t)arg); return NULL; }
static void *tap_and_prepare0(void *arg) {
  setup_tap_queues();
  vhost_prepare(0);
  return arg;
}

/* Joins every queue's vhost_prepare thread (callers hold tap_lock). */
static void join_prepared(void) {
  for (int k = 0; k < g.nqueues; k++) {
    if (!g.dev[k].prepared && pthread_join(g.dev[k].prep, NULL)) fail("pthread_join prepare");
    g.dev[k].prepared = 1;
  }
}

static int vhost_start(int k) {
  struct vdev *d = &g.dev[k];
  int64_t lo = (int64_t)(g.q_gpa + (uint64_t)k * Q_LEN);
  if (!vmm_dev_ready((const uint8_t *)&d->r, sizeof(d->r), lo, lo + (int64_t)Q_LEN, (int64_t)dev_features())) return -1;
  unsigned off = (d->r.gfeat & F_GUEST_CSUM) ? TUN_F_CSUM : 0;
  pthread_mutex_lock(&g.tap_lock);
  join_prepared();
  int agree = g.tap_off < 0 || g.tap_off == (int)off;
  if (agree && g.tap_off < 0) {
    if (ioctl(d->tap, TUNSETOFFLOAD, off) < 0) die("TUNSETOFFLOAD");
    g.tap_off = (int)off;
  }
  pthread_mutex_unlock(&g.tap_lock);
  if (!agree) return -1;
  for (unsigned i = 0; i < 2; i++) {
    struct vhost_vring_state num = {i, d->r.q[i].num}, base = {i, 0};
    struct vhost_vring_addr a;
    vmm_vring_addr((uint8_t *)&a, sizeof(a), (const uint8_t *)&d->r, sizeof(d->r), i, (int64_t)(uintptr_t)g.mem);
    struct vhost_vring_file be = {i, d->tap};
    if (ioctl(d->vhost, VHOST_SET_VRING_NUM, &num) < 0) die("VHOST_SET_VRING_NUM");
    if (ioctl(d->vhost, VHOST_SET_VRING_BASE, &base) < 0) die("VHOST_SET_VRING_BASE");
    if (ioctl(d->vhost, VHOST_SET_VRING_ADDR, &a) < 0) die("VHOST_SET_VRING_ADDR");
    if (ioctl(d->vhost, VHOST_NET_SET_BACKEND, &be) < 0) die("VHOST_NET_SET_BACKEND");
  }
  __atomic_store_n(&d->r.configured, 1, __ATOMIC_RELEASE);
  g.t_vhost_ns[k] = now_ns();
  pthread_mutex_lock(&g.tap_lock);
  if (++g.devices_live == g.nqueues && atomic_load(&g.link_held)) {
    tap_link(1); /* fails closed; restore_link retries at exit while link_held is still set */
    atomic_store(&g.link_held, 0);
  }
  pthread_mutex_unlock(&g.tap_lock);
  return 0;
}

static void handle_mmio(struct vcpu *v) {
  struct kvm_run *r = v->run;
  uint64_t a = r->mmio.phys_addr, off = a & (MMIO_STRIDE - 1);
  int64_t k = vmm_mmio_route((int64_t)a, r->mmio.len, g.nqueues, g.dev_lo[v->idx], g.dev_hi[v->idx]);
  if (k < 0) {
    fprintf(stderr, "uk_vmm: vcpu %d: bad or unowned MMIO gpa=0x%llx len=%u\n", v->idx, (ull)a, r->mmio.len);
    exit_once(1);
  }
  struct vdev *d = &g.dev[k];
  uint8_t *vr = (uint8_t *)&d->r, *bp = (uint8_t *)qw(k, 0);
  int64_t df = (int64_t)dev_features();
  pthread_mutex_lock(&d->lock);
  int64_t act = vmm_mmio_exit(vr, sizeof(d->r), bp, 4096, r->mmio.data, 8, (int64_t)off, r->mmio.is_write, df,
                              g.mac_last, -1);
  if (act < 0) fail("guest reset a live device (unsupported)");
  if (act == 1) /* DRIVER_OK: start the device, then complete (or fail) the status write */
    vmm_mmio_exit(vr, sizeof(d->r), bp, 4096, r->mmio.data, 8, (int64_t)off, 1, df, g.mac_last, vhost_start(k) == 0);
  pthread_mutex_unlock(&d->lock);
}

static void handle_io(struct vcpu *v) {
  struct kvm_run *r = v->run;
  uint8_t *p = (uint8_t *)r + r->io.data_offset;
  int64_t kind = vmm_io_kind(r->io.direction, r->io.port, r->io.size, r->io.count); /* 1 debug byte, 2 event word */
  if (kind == 1) {
    fputc(p[0], stderr);
    return;
  }
  if (kind == 2) {
    uint32_t ev;
    memcpy(&ev, p, 4);
    if ((ev >> 8) == EV_READY) {
      int64_t k0 = g.dev_lo[v->idx], n;
      int64_t in[11] = {v->idx, now_ns(), g.t_kvm_ns, v->created_ns, 0, 0, 0, 0, g.pf_boot[0], g.pf_boot[1],
                        g.prefault_ns}; /* vhost time and boot phases: filled in by vmm_fmt_ready */
      uint8_t line[512];
      if ((n = vmm_fmt_ready(line, sizeof(line), (uint8_t *)in, sizeof(in), (const uint8_t *)(g.t_vhost_ns + k0),
                             8 * (g.dev_hi[v->idx] - k0), (const uint8_t *)qw(k0, BP_TBOOT), 32, g.tsc[v->idx][0])) < 0)
        fail("vmm_fmt_ready");
      fwrite(line, 1, (size_t)n, stdout);
      fflush(stdout);
      if (g.ncpu == 1 && g.nqueues == 1) sched_yield();
      return;
    }
    fprintf(stderr, "uk_vmm: vcpu %d: guest fatal event 0x%x\n", v->idx, ev);
    exit_once(3);
  }
  fprintf(stderr, "uk_vmm: vcpu %d: disallowed port I/O port=0x%x dir=%u size=%u\n", v->idx, r->io.port,
          r->io.direction, r->io.size);
  exit_once(1);
}

__attribute__((noreturn)) static void dump_and_die(struct vcpu *v, const char *why) {
  struct kvm_regs r;
  if (ioctl(v->fd, KVM_GET_REGS, &r) == 0)
    fprintf(stderr, "uk_vmm: vcpu %d: %s rip=0x%llx rsp=0x%llx rax=0x%llx (rip-0x%llx)\n", v->idx, why,
            (ull)r.rip, (ull)r.rsp, (ull)r.rax, (ull)(r.rip - (g.is_elf ? ELF_TEXT_BASE : CODE_GPA_FLAT)));
  else
    fprintf(stderr, "uk_vmm: vcpu %d: %s\n", v->idx, why);
  exit_once(4);
}

static void halt_wait(struct vcpu *v) {
  struct pollfd p[2 * MAX_CPUS];
  uint64_t one = 1;
  int nfds = 0;
  for (int64_t k = g.dev_lo[v->idx]; k < g.dev_hi[v->idx]; k++) {
    struct vdev *d = &g.dev[k];
    if (!__atomic_load_n(&d->r.configured, __ATOMIC_ACQUIRE)) continue;
    int64_t plan = vmm_halt_queue((uint8_t *)qw(k, 0), Q_TXU + 2); /* kicks deferred to this exit (K-H-KICKMODE 1) */
    if (plan & 1) (void)!write(d->kick[1], &one, 8);
    if (plan & 2) (void)!write(d->kick[0], &one, 8);
    p[nfds++] = (struct pollfd){d->call[0], POLLIN, 0};
    if (plan & 4) p[nfds++] = (struct pollfd){d->call[1], POLLIN, 0}; /* TX completions awaited */
  }
  if (nfds == 0) return;
  if (v->lazy[0] < v->lazy[1] && v->ctr[C_WAKES] >= 3 && poll(p, (nfds_t)nfds, 0) == 0) {
    uint64_t step = v->lazy[1] - v->lazy[0] < v->lazy[2] ? v->lazy[1] - v->lazy[0] : v->lazy[2];
    prefault_range(v->fd, v->lazy[0], step, &v->ctr[C_PF_REQ]);
    v->lazy[0] += step;
  }
  if (poll(p, (nfds_t)nfds, 2) > 0) {
    uint64_t x;
    for (int i = 0; i < nfds; i++)
      if (p[i].revents & POLLIN) (void)!read(p[i].fd, &x, sizeof(x));
    v->ctr[C_WAKES]++;
  }
}

static void on_sigusr1(int s) { (void)s; }
static void on_stop_sig(int s) {
  (void)s;
  atomic_store(&g.stop, 1);
  if (g.cpu[0].run) g.cpu[0].run->immediate_exit = 1;
}

static void vcpu_init(struct vcpu *v) {
  cpu_set_t orig;
  if (g.npin) pin_self_cpu(g.pin[v->idx], &orig);
  v->fd = ioctl(g.vm, KVM_CREATE_VCPU, v->idx);
  if (v->fd < 0) die("KVM_CREATE_VCPU");
  v->run = mmap(NULL, (size_t)g.run_size, PROT_READ | PROT_WRITE, MAP_SHARED, v->fd, 0);
  if (v->run == MAP_FAILED) die("mmap kvm_run");
  setup_vcpu_sregs_and_simd(v);
  int khz = ioctl(v->fd, KVM_GET_TSC_KHZ, 0);
  if (khz <= 0) die("KVM_GET_TSC_KHZ");
  g.tsc[v->idx][0] = khz;
  v->created_ns = now_ns();
  setup_vcpu_regs(v);
  for (int k = g.dev_lo[v->idx]; k < g.dev_hi[v->idx]; k++) write_boot_params(k, khz);
  if (g.prefault) vmm_lazy_bounds((const uint8_t *)g.lay, sizeof(g.lay), v->idx, (uint8_t *)v->lazy, 24);
}

static void vcpu_run_loop(struct vcpu *v) {
  while (!atomic_load(&g.stop)) {
    if (ioctl(v->fd, KVM_RUN, 0) < 0) {
      if (errno == EINTR) continue;
      die("KVM_RUN");
    }
    switch (v->run->exit_reason) {
    case KVM_EXIT_MMIO: v->ctr[C_MMIO]++; handle_mmio(v); break;
    case KVM_EXIT_HLT: v->ctr[C_HLT]++; halt_wait(v); break;
    case KVM_EXIT_IO: v->ctr[C_IO]++; handle_io(v); break;
    case KVM_EXIT_INTR: v->ctr[C_OTHER]++; break;
    case KVM_EXIT_SHUTDOWN: dump_and_die(v, "triple fault (guest trap or bounds check)");
    case KVM_EXIT_FAIL_ENTRY: dump_and_die(v, "entry failure");
    case KVM_EXIT_INTERNAL_ERROR: dump_and_die(v, "KVM internal error");
    default: v->ctr[C_OTHER]++; dump_and_die(v, "unexpected exit");
    }
  }
}

static void *vcpu_main(void *arg) {
  struct vcpu *v = arg;
  vcpu_init(v);
  pthread_barrier_wait(&g.bar_pf);
  if (v->idx == 0) prefault_boot_working_set(v->fd);
  pthread_barrier_wait(&g.bar_pf);
  if (g.is_elf) sample_vcpu_tsc(v);
  pthread_barrier_wait(&g.bar_setup);
  pthread_barrier_wait(&g.bar_run);
  sigset_t un;
  sigemptyset(&un);
  sigaddset(&un, SIGUSR1);
  pthread_sigmask(SIG_UNBLOCK, &un, NULL);
  vcpu_run_loop(v);
  return NULL;
}

static uint64_t proc_kib(const char *path, const char *key) {
  FILE *f = fopen(path, "r");
  char line[256];
  uint64_t kb = 0;
  size_t n = strlen(key);
  while (f && fgets(line, sizeof(line), f))
    if (!strncmp(line, key, n)) { kb = strtoull(line + n, NULL, 10); break; }
  if (f) fclose(f);
  return kb;
}

/* Exit report (UK_STATS / UK_CAL / UK_MEM / UK_HEAP lines, formatted by vmm_fmt_stats). */
static void print_stats(void) {
  static uint8_t out[32768];
  size_t pages = g.mem_size / 4096;
  uint8_t *res = malloc(pages); /* guest RAM residency (mincore) */
  if (res && mincore(g.mem, g.mem_size, res)) pages = 0;
  uint64_t sc[49], host[7 + C_NUM * MAX_CPUS] = {g.is_elf, g.q_gpa, g.mem_size / 1024, 0,
                                                proc_kib("/proc/self/status", "VmHWM:"),
                                                proc_kib("/proc/self/smaps_rollup", "AnonHugePages:"), g.code_len};
  for (int vi = 0; vi < g.ncpu; vi++) memcpy(host + 7 + C_NUM * vi, g.cpu[vi].ctr, sizeof(g.cpu[vi].ctr));
  int64_t n = vmm_fmt_stats(out, sizeof(out), (uint8_t *)sc, sizeof(sc), (const uint8_t *)&g, CLI_BYTES, g.mem,
                            (int64_t)g.mem_size, res, res ? (int64_t)pages : 0, (const uint8_t *)host, sizeof(host));
  free(res);
  if (n < 0) fail("vmm_fmt_stats");
  fwrite(out, 1, (size_t)n, stdout);
  fflush(stdout);
}

static void host_syscall_ns(void) {
  int64_t a = clk_ns(CLOCK_MONOTONIC);
  for (int i = 0; i < 200000; i++) (void)syscall(SYS_getppid);
  printf("UK_HOST syscall_ns=%.1f\n", (double)(clk_ns(CLOCK_MONOTONIC) - a) / 200000.0);
}

int main(int argc, char **argv) {
  g.t0_ns = clk_ns(CLOCK_MONOTONIC);
  parse_args(argc, argv);
  if (g.calibrate) host_syscall_ns();
  load_and_validate_kernel();
  sigset_t block;
  sigemptyset(&block);
  sigaddset(&block, SIGTERM);
  sigaddset(&block, SIGINT);
  sigaddset(&block, SIGUSR1);
  pthread_sigmask(SIG_BLOCK, &block, NULL);

  g.kvm = open("/dev/kvm", O_RDWR | O_CLOEXEC);
  if (g.kvm < 0) { perror("uk_vmm: open /dev/kvm"); return 77; }
  if (ioctl(g.kvm, KVM_GET_API_VERSION, 0) != KVM_API_VERSION) fail("KVM API version mismatch");
  g.vm = ioctl(g.kvm, KVM_CREATE_VM, 0);
  if (g.vm < 0) die("KVM_CREATE_VM");
  struct kvm_userspace_memory_region mr = {0, 0, 0, g.mem_size, (uint64_t)(uintptr_t)g.mem};
  if (ioctl(g.vm, KVM_SET_USER_MEMORY_REGION, &mr) < 0) die("KVM_SET_USER_MEMORY_REGION");
  g.t_kvm_ns = now_ns();
  g.run_size = ioctl(g.kvm, KVM_GET_VCPU_MMAP_SIZE, 0);
  if (g.run_size <= 0) die("KVM_GET_VCPU_MMAP_SIZE");
  struct sigaction sa = {0};
  int single = g.ncpu == 1 && g.nqueues == 1; /* TAP setup overlaps the single vCPU's boot */
  if (single && pthread_create(&g.dev[0].prep, NULL, tap_and_prepare0, NULL)) fail("pthread_create prepare");
  init_cpuid_template();
  build_guest_pt();
  if (single) {
    sa.sa_handler = on_stop_sig;
    sigaction(SIGTERM, &sa, NULL);
    sigaction(SIGINT, &sa, NULL);
    g.cpu[0].idx = 0;
    vcpu_init(&g.cpu[0]);
    prefault_boot_working_set(g.cpu[0].fd);
    if (g.is_elf) { sample_vcpu_tsc(&g.cpu[0]); finalize_elf_pal_meta(); }
    pthread_sigmask(SIG_UNBLOCK, &block, NULL);
    vcpu_run_loop(&g.cpu[0]);
  } else {
    sa.sa_handler = on_sigusr1;
    sigaction(SIGUSR1, &sa, NULL);
    pthread_barrier_init(&g.bar_pf, NULL, (unsigned)g.ncpu);
    pthread_barrier_init(&g.bar_setup, NULL, (unsigned)g.ncpu + 1);
    pthread_barrier_init(&g.bar_run, NULL, (unsigned)g.ncpu + 1);
    for (int v = 0; v < g.ncpu; v++) {
      g.cpu[v].idx = v;
      if (pthread_create(&g.cpu[v].th, NULL, vcpu_main, &g.cpu[v])) fail("pthread_create vcpu");
    }
    setup_tap_queues();
    for (int k = 0; k < g.nqueues; k++)
      if (pthread_create(&g.dev[k].prep, NULL, prepare_main, (void *)(intptr_t)k)) fail("pthread_create prepare");
    pthread_barrier_wait(&g.bar_setup);
    if (g.is_elf) finalize_elf_pal_meta();
    pthread_barrier_wait(&g.bar_run);
    int sig = 0;
    sigdelset(&block, SIGUSR1); /* SIGTERM / SIGINT */
    sigwait(&block, &sig);
    atomic_store(&g.stop, 1);
    for (int v = 0; v < g.ncpu; v++) { g.cpu[v].run->immediate_exit = 1; pthread_kill(g.cpu[v].th, SIGUSR1); }
    for (int v = 0; v < g.ncpu; v++) pthread_join(g.cpu[v].th, NULL);
  }
  pthread_mutex_lock(&g.tap_lock);
  join_prepared();
  pthread_mutex_unlock(&g.tap_lock);
  print_stats();
  for (int k = 0; k < g.nqueues; k++) {
    struct vdev *d = &g.dev[k];
    if (d->vhost >= 0 && d->r.configured)
      for (unsigned i = 0; i < 2; i++) (void)ioctl(d->vhost, VHOST_NET_SET_BACKEND, &(struct vhost_vring_file){i, -1});
    if (d->vhost >= 0) close(d->vhost);
    if (d->tap >= 0) close(d->tap);
  }
  return 0;
}
